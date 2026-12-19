import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/providers/app_info_provider.dart';
import '../../../auth/presentation/providers/auth_controller.dart';
import '../../data/attendance_context_cache.dart';
import '../../data/attendance_local_db.dart';
import '../../data/attendance_repository.dart';
import '../../data/selfie_storage.dart';
import '../../domain/attendance_capture_draft.dart';
import '../../domain/attendance_geo.dart';
import '../../domain/attendance_record.dart';
import '../../domain/attendance_window.dart';
import '../../domain/open_attempt.dart';
import '../../domain/pending_attendance_record.dart';
import '../../domain/today_attendance_item.dart';
import 'attendance_capture_recovery.dart';
import 'attendance_queue_controller.dart';
import 'attendance_sync_service.dart';

class AttendanceControllerState {
  const AttendanceControllerState({
    this.isBootstrapping = true,
    this.isCapturing = false,
    this.remoteTodayRecords = const [],
    this.captureError,
    this.captureSuccess,
    this.attemptRefusal,
    this.justifiableAttemptId,
    this.openAttempt,
    this.attendanceContext = AttendanceContext.legacy,
  });

  /// Whether we're still fetching the user's last known record from the
  /// server (used to seed status on a fresh install / new device).
  final bool isBootstrapping;

  /// Whether a check-in/out capture (location + selfie) is in progress.
  final bool isCapturing;

  /// Today's records the server already knows about, from any device —
  /// combined with the local queue's entries to drive
  /// [attendanceStatusProvider] and [todayAttendanceProvider].
  final List<AttendanceRecord> remoteTodayRecords;

  /// Human-readable failure from the most recent capture attempt
  /// (permission denied, no GPS, camera cancelled, …).
  final String? captureError;

  /// What to tell the employee after a capture succeeded. A live check-in is
  /// already recorded; a queued one is still on its way.
  final String? captureSuccess;

  /// The server's explanation for refusing a live attempt (outside the work
  /// location, location unverified, an attendance rule) — shown prominently,
  /// because unlike [captureError] retrying on the spot usually won't help.
  final String? attemptRefusal;

  /// With [attemptRefusal]: the refused attempt's id when the server says it
  /// can still be justified — the refusal dialog then offers «إرسال تبرير».
  final int? justifiableAttemptId;

  /// With [attemptRefusal]: the day's open attempt that blocked this one —
  /// the employee is offered to justify or withdraw it instead.
  final OpenAttempt? openAttempt;

  /// The geographic attendance policy last read from the server.
  final AttendanceContext attendanceContext;

  AttendanceControllerState copyWith({
    bool? isBootstrapping,
    bool? isCapturing,
    List<AttendanceRecord>? remoteTodayRecords,
    String? captureError,
    String? captureSuccess,
    String? attemptRefusal,
    int? justifiableAttemptId,
    OpenAttempt? openAttempt,
    AttendanceContext? attendanceContext,
    bool clearCaptureError = false,
  }) =>
      AttendanceControllerState(
        isBootstrapping: isBootstrapping ?? this.isBootstrapping,
        isCapturing: isCapturing ?? this.isCapturing,
        remoteTodayRecords: remoteTodayRecords ?? this.remoteTodayRecords,
        // One capture's feedback is cleared together.
        captureError:
            clearCaptureError ? null : (captureError ?? this.captureError),
        captureSuccess:
            clearCaptureError ? null : (captureSuccess ?? this.captureSuccess),
        attemptRefusal:
            clearCaptureError ? null : (attemptRefusal ?? this.attemptRefusal),
        justifiableAttemptId: clearCaptureError
            ? null
            : (justifiableAttemptId ?? this.justifiableAttemptId),
        openAttempt:
            clearCaptureError ? null : (openAttempt ?? this.openAttempt),
        attendanceContext: attendanceContext ?? this.attendanceContext,
      );
}

/// Drives the check-in/out screen: seeds the user's last known status from
/// the server, then runs the capture flow (GPS → front-camera selfie →
/// local queue → background sync) whenever the user taps the action button.
class AttendanceController extends StateNotifier<AttendanceControllerState> {
  AttendanceController(
    this._repo,
    this._queue,
    this._syncService,
    this._db,
    this._recovery,
    this._userId, {
    AttendanceContextCache? contextCache,
    String? Function()? appVersion,
  })  : _contextCache = contextCache ?? AttendanceContextCache(),
        _appVersion = appVersion ?? (() => null),
        super(const AttendanceControllerState()) {
    _bootstrap();
  }

  /// The last policy seen per user, for taps made without a connection.
  final AttendanceContextCache _contextCache;

  /// Sent with live attempts so HR can tell which build made them.
  final String? Function() _appVersion;

  /// When [AttendanceControllerState.attendanceContext] was last read from
  /// the server; a tap within [_contextFreshFor] of it reuses it.
  DateTime? _contextFetchedAt;
  static const _contextFreshFor = Duration(minutes: 1);
  static const _contextTimeout = Duration(seconds: 6);

  final AttendanceRepository _repo;
  final AttendanceQueueController _queue;
  final AttendanceSyncService _syncService;

  /// Holds the capture draft that survives an OS kill during the camera.
  final AttendanceLocalDb _db;

  /// Reads and clears that same draft at startup — awaited before a capture
  /// writes a new one.
  final AttendanceCaptureRecovery _recovery;
  final int? _userId;

  /// Local calendar day of the last successful fetch, so [refreshToday] can
  /// skip redundant refetches on resumes within the same day.
  DateTime? _lastLoadedDay;

  /// Guards against overlapping fetches — two rapid resumes could otherwise
  /// race, and the response that arrives last (not the one sent last) would
  /// win, briefly reverting [AttendanceControllerState.remoteTodayRecords].
  bool _isLoading = false;

  /// Set when a FORCED reload arrives while a fetch is already in flight, so
  /// it is re-run afterwards instead of being dropped.
  ///
  /// Coalescing an ordinary refresh into the in-flight one is right — they
  /// would fetch the same thing. A forced reload is different in kind: it
  /// exists because the SERVER state changed underneath us (HR refused a
  /// record), and the response already on the wire was requested before that
  /// happened, so it cannot contain the change. Dropping it leaves a refused
  /// check-in driving the button, and the employee cannot do the one thing
  /// their notification asked of them until they cold-start the app.
  ///
  /// One flag, not a counter: any number of forced reloads that arrive during
  /// a fetch are satisfied by a single re-run afterwards.
  bool _reloadRequested = false;

  Future<void> _bootstrap({bool force = false}) async {
    if (_isLoading) {
      if (force) _reloadRequested = true;
      return;
    }
    _isLoading = true;
    try {
      unawaited(_refreshContext());
      final page = await _repo.myRecords(page: 1);
      if (!mounted) return;
      _lastLoadedDay = _dayOf(DateTime.now());
      state = state.copyWith(
        isBootstrapping: false,
        remoteTodayRecords:
            page.records.where((r) => _isToday(r.recordedAt)).toList(),
      );
    } on Exception {
      // Offline on first launch — fine, the local queue (if any) still
      // drives the status; an empty queue just defaults to "checked out".
      if (!mounted) return;
      state = state.copyWith(isBootstrapping: false);
    } finally {
      _isLoading = false;
      // Runs even when the body returned early on `!mounted`; the re-entry
      // then does nothing, because it checks mounted too.
      if (_reloadRequested && mounted) {
        _reloadRequested = false;
        unawaited(_bootstrap(force: true));
      } else {
        _reloadRequested = false;
      }
    }
  }

  /// Re-fetches today's records from the server on app resume so a night spent
  /// in the background doesn't leave yesterday's records driving this morning's
  /// status. Resume fires on every task switch, so by default this refetches
  /// only when the calendar day has actually changed since the last successful
  /// load.
  ///
  /// Pass [force] when something the app did not initiate has changed what the
  /// server will accept — an HR refusal is the case that matters: it happens
  /// on today's date, so the same-day guard would skip it, and the employee
  /// would keep seeing the refused check-in drive their status until a cold
  /// start. Everything they were asked to do depends on this refetch.
  Future<void> refreshToday({bool force = false}) {
    if (!force &&
        _lastLoadedDay != null &&
        _lastLoadedDay == _dayOf(DateTime.now())) {
      return Future.value();
    }
    return _bootstrap(force: force);
  }

  /// Unconditional refetch of today's records. Shorthand for
  /// `refreshToday(force: true)`, for callers that only ever mean "now".
  Future<void> reload() => refreshToday(force: true);

  /// Runs the full capture flow for [type] (the action the user tapped —
  /// "تسجيل حضور" or "تسجيل انصراف"): GPS fix, a durable capture draft,
  /// front-camera selfie, then persists to the local queue immediately so it
  /// survives app kills, and kicks off a background sync attempt.
  ///
  /// The draft is what lets `AttendanceCaptureRecovery` finish the record if
  /// the OS kills this process while the external camera is open.
  ///
  /// Returns true once the record is safely queued locally — the caller
  /// doesn't need to wait for the network round-trip.
  Future<bool> checkInOrOut(AttendanceType type) async {
    if (state.isCapturing) return false;
    state = state.copyWith(isCapturing: true, clearCaptureError: true);

    try {
      final userId = _userId;
      if (userId == null) {
        throw StateError('Cannot record attendance while signed out.');
      }

      // Startup recovery may still be resolving a draft left by a killed
      // process; let it finish before this capture writes its own, or it
      // could read and clear ours while the camera is open.
      await _recovery.recoverOnce();

      // Geographic attendance: a live, server-judged attempt instead of the
      // offline queue. The policy is the server's and can change at any time,
      // so it is re-read here (unless just read).
      final policy = await _policyForCapture(userId);
      if (policy.context.onlineOnly) {
        if (!policy.live) {
          state = state.copyWith(
            isCapturing: false,
            captureError:
                'يتطلب تسجيل الحضور اتصالاً بالإنترنت. تحقق من اتصالك وحاول مجدداً.',
          );
          return false;
        }
        return await _checkInOrOutLive(type, userId, policy.context);
      }

      final position = await _capturePosition();
      if (position == null) {
        state = state.copyWith(
          isCapturing: false,
          captureError:
              'تعذّر تحديد موقعك. تأكد من تفعيل خدمة الموقع ومنح إذن الوصول إليه.',
        );
        return false;
      }

      final queued = await captureWithDraft(
        db: _db,
        draft: AttendanceCaptureDraft(
          operationId: newAttendanceOperationId(),
          userId: userId,
          type: type,
          latitude: position.latitude,
          longitude: position.longitude,
          cameraOpenedAt: DateTime.now(),
        ),
        captureSelfie: _captureSelfie,
        enqueue: _queue.addOwningSelfie,
      );
      if (queued == null) {
        state = state.copyWith(
          isCapturing: false,
          captureError: 'لم يتم التقاط صورة شخصية.',
        );
        return false;
      }

      if (!mounted) return true;
      state = state.copyWith(
        isCapturing: false,
        captureSuccess: type == AttendanceType.checkIn
            ? 'تم تسجيل الحضور — جارٍ المزامنة في الخلفية.'
            : 'تم تسجيل الانصراف — جارٍ المزامنة في الخلفية.',
      );
      // Fire-and-forget — UI reflects progress via the queue's sync status,
      // not this future. Failure (e.g. offline) just leaves it queued.
      unawaited(_syncService.syncPending());
      return true;
    } catch (e) {
      // Catch Object, not just Exception: AttendanceQueueController.add throws
      // a StateError (an Error) when signed out, which would otherwise escape
      // and leave isCapturing stuck true, dead-locking the button.
      if (!mounted) return false;
      state = state.copyWith(
        isCapturing: false,
        captureError: 'حدث خطأ غير متوقع: $e',
      );
      return false;
    }
  }

  void clearCaptureError() => state = state.copyWith(clearCaptureError: true);

  /// Re-reads the policy in the background (startup, resume), so the screen
  /// can show the work location and the tap rarely has to wait for it.
  Future<void> _refreshContext() async {
    final userId = _userId;
    if (userId == null) return;
    try {
      final context = await _repo.context().timeout(_contextTimeout);
      _rememberContext(userId, context);
    } catch (_) {
      // Offline or an older server: the tap decides with what it has.
    }
  }

  void _rememberContext(int userId, AttendanceContext context) {
    _contextFetchedAt = DateTime.now();
    unawaited(_contextCache.write(userId, context));
    if (mounted) state = state.copyWith(attendanceContext: context);
  }

  /// The policy this tap runs under, and whether it came from the server just
  /// now ([live]) or from the last one remembered. With neither — a first
  /// launch offline, or a server that predates the feature — the classic
  /// offline flow applies, which every server mode still accepts or refuses
  /// on its own terms.
  Future<({AttendanceContext context, bool live})> _policyForCapture(
      int userId) async {
    final fetchedAt = _contextFetchedAt;
    if (fetchedAt != null &&
        DateTime.now().difference(fetchedAt).abs() < _contextFreshFor) {
      return (context: state.attendanceContext, live: true);
    }
    try {
      final context = await _repo.context().timeout(_contextTimeout);
      _rememberContext(userId, context);
      return (context: context, live: true);
    } catch (_) {
      final cached = await _contextCache.read(userId);
      return (context: cached ?? AttendanceContext.legacy, live: false);
    }
  }

  /// A live check-in/out: location reading, selfie, then one synchronous
  /// `POST /attendance/attempts` that the server judges and stamps with its
  /// own clock. Nothing is queued — the answer is shown at once.
  Future<bool> _checkInOrOutLive(
    AttendanceType type,
    int userId,
    AttendanceContext policy,
  ) async {
    final first = await _readLocation(policy.maxAccuracyMeters);
    // Outside enforcement an attempt without a reading cannot be recorded, so
    // it is not worth a selfie: say what is wrong right away. Under
    // enforcement it is sent, so the failure is on record and can be
    // justified.
    if (first.error != null && !policy.isEnforced) {
      state = state.copyWith(
          isCapturing: false, captureError: first.error!.message);
      return false;
    }

    final draft = AttendanceCaptureDraft(
      operationId: newAttendanceOperationId(),
      userId: userId,
      type: type,
      latitude: first.reading?.latitude ?? 0,
      longitude: first.reading?.longitude ?? 0,
      cameraOpenedAt: DateTime.now(),
      online: true,
    );

    final outcome = await captureLiveWithDraft<AttendanceAttemptOutcome>(
      db: _db,
      draft: draft,
      captureSelfie: _takeSelfieForUpload,
      submit: (selfiePath) async {
        try {
          var reading = first.reading;
          // The camera can take a while; a reading too old to judge is
          // re-read once (quickly, no refinement) before sending.
          if (reading != null &&
              needsFreshReading(
                  reading, policy.maxFixAgeSeconds, DateTime.now())) {
            final again =
                await _readLocation(policy.maxAccuracyMeters, refine: false);
            if (again.reading != null) reading = again.reading;
          }
          return await _submitWithRetry(
            type: type,
            clientRequestId: attemptRequestId(draft.operationId),
            selfie: File(selfiePath),
            reading: reading,
            readingError: reading == null ? first.error : null,
          );
        } finally {
          // The photo was for this request only — the server keeps its copy.
          deleteSelfieQuietly(selfiePath);
        }
      },
    );

    if (!mounted) return outcome is AttemptAccepted;
    switch (outcome) {
      case null:
        state = state.copyWith(
            isCapturing: false, captureError: 'لم يتم التقاط صورة شخصية.');
        return false;
      case AttemptAccepted(:final message):
        state = state.copyWith(isCapturing: false, captureSuccess: message);
        unawaited(reload());
        return true;
      case AttemptRefused(
          :final message,
          :final justifiableAttemptId,
          :final openAttempt,
        ):
        state = state.copyWith(
          isCapturing: false,
          attemptRefusal: message,
          justifiableAttemptId: justifiableAttemptId,
          openAttempt: openAttempt,
        );
        // A rule refusal (e.g. already checked in from another device) can
        // mean today's records here are out of date.
        unawaited(reload());
        return false;
      case AttemptUndelivered(:final message):
        state = state.copyWith(isCapturing: false, captureError: message);
        unawaited(reload());
        return false;
    }
  }

  /// Sends the attempt, re-sending with the same request id while no answer
  /// comes back — the server records it at most once.
  Future<AttendanceAttemptOutcome> _submitWithRetry({
    required AttendanceType type,
    required String clientRequestId,
    required File selfie,
    GeoReading? reading,
    GeoReadingError? readingError,
  }) async {
    const backoff = [Duration(seconds: 2), Duration(seconds: 4)];
    var attempt = 0;
    while (true) {
      final outcome = await _repo.submitAttempt(
        type: type,
        clientRequestId: clientRequestId,
        selfie: selfie,
        reading: reading,
        readingError: readingError,
        appVersion: _appVersion(),
      );
      if (outcome is! AttemptUndelivered || attempt >= backoff.length) {
        return outcome;
      }
      await Future<void>.delayed(backoff[attempt++]);
    }
  }

  /// One location reading for a live attempt. Asks for a high-accuracy fix
  /// (15 s at most); when it is coarser than the work location's accuracy
  /// tolerance, keeps listening a little longer for a better one. Taken only
  /// because the employee tapped — nothing is tracked in the background.
  Future<({GeoReading? reading, GeoReadingError? error})> _readLocation(
    double? maxAccuracyMeters, {
    bool refine = true,
  }) async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return (reading: null, error: GeoReadingError.gpsDisabled);
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return (reading: null, error: GeoReadingError.permissionDenied);
    }

    GeoReading? best;
    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: LocationSettings(
          accuracy: LocationAccuracy.best,
          timeLimit:
              refine ? const Duration(seconds: 15) : const Duration(seconds: 8),
        ),
      );
      best = _toReading(position);
    } on TimeoutException {
      return (reading: null, error: GeoReadingError.timeout);
    } catch (_) {
      return (reading: null, error: GeoReadingError.unavailable);
    }

    final tolerance = maxAccuracyMeters;
    if (refine && tolerance != null && best.accuracyMeters > tolerance) {
      try {
        await for (final position in Geolocator.getPositionStream(
          locationSettings:
              const LocationSettings(accuracy: LocationAccuracy.best),
        ).timeout(const Duration(seconds: 12))) {
          best = moreAccurate(best!, _toReading(position));
          if (best.accuracyMeters <= tolerance) break;
        }
      } catch (_) {
        // Out of time or the stream failed: send the best fix there is and
        // let the server judge it.
      }
    }
    return (reading: best, error: null);
  }

  GeoReading _toReading(Position p) => GeoReading(
        latitude: p.latitude,
        longitude: p.longitude,
        accuracyMeters: p.accuracy,
        // Geolocator stamps fixes in UTC by the device clock; ages are taken
        // on the same clock.
        takenAt: p.timestamp.toLocal(),
        isMocked: p.isMocked,
      );

  /// A front-camera selfie for a live attempt, left where the picker put it:
  /// it is uploaded at once and deleted, never queued.
  Future<String?> _takeSelfieForUpload() async {
    final shot = await ImagePicker().pickImage(
      source: ImageSource.camera,
      preferredCameraDevice: CameraDevice.front,
      maxWidth: attendanceSelfieMaxDimension,
      maxHeight: attendanceSelfieMaxDimension,
      imageQuality: attendanceSelfieJpegQuality,
    );
    return shot?.path;
  }

  Future<Position?> _capturePosition() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return null;

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return null;
    }

    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
    );
  }

  /// Captures a front-camera selfie and persists it out of the OS cache into
  /// durable app-support storage. Returns the stored path (relative to
  /// app-support), or null if the user cancelled the camera. A copy failure
  /// (e.g. disk full) throws and aborts the capture — never queue the fragile
  /// cache path, which is exactly what MIUI cleaners wipe.
  Future<String?> _captureSelfie() async {
    final shot = await ImagePicker().pickImage(
      source: ImageSource.camera,
      preferredCameraDevice: CameraDevice.front,
      // Compress before persistence/upload. Bounding both dimensions handles
      // portrait and landscape camera output while retaining clear facial
      // detail for the employee reviewing attendance.
      maxWidth: attendanceSelfieMaxDimension,
      maxHeight: attendanceSelfieMaxDimension,
      imageQuality: attendanceSelfieJpegQuality,
    );
    if (shot == null) return null;
    return persistSelfieForUpload(File(shot.path));
  }
}

final attendanceControllerProvider =
    StateNotifierProvider<AttendanceController, AttendanceControllerState>(
        (ref) {
  return AttendanceController(
    ref.watch(attendanceRepositoryProvider),
    ref.watch(attendanceQueueProvider.notifier),
    ref.watch(attendanceSyncServiceProvider),
    ref.watch(attendanceLocalDbProvider),
    ref.watch(attendanceCaptureRecoveryProvider),
    ref.watch(currentUserProvider.select((u) => u?.id)),
    contextCache: ref.watch(attendanceContextCacheProvider),
    appVersion: () {
      try {
        return ref.read(appVersionProvider);
      } catch (_) {
        return null; // not overridden (tests)
      }
    },
  );
});

/// The current local calendar day (midnight-truncated), recomputed shortly
/// after each midnight.
///
/// Day-scoped providers must watch this instead of calling `DateTime.now()`
/// directly: Riverpod only recomputes when a dependency changes, so an app
/// kept alive across midnight would otherwise keep serving yesterday's
/// status (e.g. still offering "تسجيل انصراف" the next morning).
final currentLocalDayProvider = Provider<DateTime>((ref) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  // Small buffer past midnight so a timer that fires marginally early
  // can't recompute to the same (old) day and never roll over.
  final untilNextDay = today.add(const Duration(days: 1)).difference(now) +
      const Duration(seconds: 1);
  final timer = Timer(untilNextDay, ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  return today;
});

/// The user's current status for this calendar day only.
///
/// Server-rejected local entries and backend-closed missing-checkout records
/// are not valid attendance state. Excluding them also lets the employee retry
/// the correct action after a deterministic sync rejection.
final attendanceStatusProvider = Provider<AttendanceType?>((ref) {
  return resolveAttendanceStatus(
    remoteRecords: ref.watch(attendanceControllerProvider).remoteTodayRecords,
    localRecords: ref.watch(attendanceQueueProvider),
    now: ref.watch(currentLocalDayProvider),
  );
});

/// Arabic reason the checkout button is pre-disabled because the backend's
/// minimum check-in→checkout gap hasn't elapsed yet, or `null` when checkout
/// is allowed (the gap has passed, or the user isn't currently checked in).
///
/// Mirrors `attendance.min_checkout_gap_minutes` (default 60) so an obviously
/// too-early checkout never even leaves the device; the backend stays
/// authoritative and still rejects one with a 422 message if it's configured
/// to a longer gap. autoDispose so the per-minute countdown timer is torn down
/// as soon as the screen stops watching this.
final checkOutBlockedReasonProvider = Provider.autoDispose<String?>((ref) {
  final latest = resolveLatestAttendance(
    remoteRecords: ref.watch(attendanceControllerProvider).remoteTodayRecords,
    localRecords: ref.watch(attendanceQueueProvider),
    now: ref.watch(currentLocalDayProvider),
  );
  if (latest == null || latest.type != AttendanceType.checkIn) return null;

  final now = DateTime.now();
  final remaining = checkoutGapRemaining(latest.recordedAt, now);
  if (remaining == null) return null;

  // Re-evaluate right after the displayed minute count next changes — i.e. at
  // the next whole-minute boundary of the remaining time, or exactly when the
  // gap lifts, whichever is sooner — so the countdown never lags by up to a
  // minute, while still rebuilding at most once per minute. (The small buffer
  // lands us just past the boundary, so the recomputed value is the new one.)
  final msIntoMinute =
      remaining.inMilliseconds % Duration.millisecondsPerMinute;
  final untilNextTick = Duration(
    milliseconds:
        (msIntoMinute == 0 ? Duration.millisecondsPerMinute : msIntoMinute) +
            250,
  );
  final timer = Timer(untilNextTick, ref.invalidateSelf);
  ref.onDispose(timer.cancel);

  return checkOutBlockedReason(latest.recordedAt, now);
});

/// Resolves the latest valid attendance action for [now]'s local calendar day.
/// Exposed separately from the provider so day-boundary behavior can be tested
/// without camera, location, database, or network dependencies.
AttendanceType? resolveAttendanceStatus({
  required Iterable<AttendanceRecord> remoteRecords,
  required Iterable<PendingAttendanceRecord> localRecords,
  DateTime? now,
}) =>
    resolveLatestAttendance(
      remoteRecords: remoteRecords,
      localRecords: localRecords,
      now: now,
    )?.type;

/// The latest valid attendance action governing [now]'s local calendar day —
/// both its type and the moment it was recorded — or `null` when there's no
/// valid record for today. [resolveAttendanceStatus] (which action to offer
/// next) and [checkOutBlockedReasonProvider] (how long since check-in) both
/// derive from this single selection, so they can never disagree about which
/// record is the latest one.
({AttendanceType type, DateTime recordedAt})? resolveLatestAttendance({
  required Iterable<AttendanceRecord> remoteRecords,
  required Iterable<PendingAttendanceRecord> localRecords,
  DateTime? now,
}) {
  final today = (now ?? DateTime.now()).toLocal();

  AttendanceRecord? latestRemote;
  for (final r in remoteRecords) {
    // A refused record is excluded for the same reason a missing_checkout one
    // is: the server no longer treats it as attendance. Letting a refused
    // check-in govern status would leave the app offering "check out" against
    // a check-in the backend cannot see, so every attempt would 422 — and the
    // employee, who was told to record the day again, would have no way to.
    if (r.isRejected ||
        r.isMissingCheckout ||
        !_isSameLocalDay(r.recordedAt, today)) {
      continue;
    }
    if (latestRemote == null || r.recordedAt.isAfter(latestRemote.recordedAt)) {
      latestRemote = r;
    }
  }

  PendingAttendanceRecord? latestLocal;
  for (final r in localRecords) {
    if (r.isFailed || !_isSameLocalDay(r.recordedAt, today)) continue;
    // Skip a local record the server already knows about: the remote copy is
    // authoritative and was already considered above — including being
    // excluded when the backend auto-closed it as missing_checkout, or when HR
    // refused it. Without this, a synced local check-in (the queue keeps synced
    // rows) keeps driving status even after the server closed or refused the
    // day, so the UI wrongly keeps the user "checked in" and offers a checkout
    // the server rejects.
    if (_hasRemoteTwin(r, remoteRecords)) continue;
    if (latestLocal == null || r.recordedAt.isAfter(latestLocal.recordedAt)) {
      latestLocal = r;
    }
  }

  if (latestLocal == null) {
    return latestRemote == null
        ? null
        : (type: latestRemote.type, recordedAt: latestRemote.recordedAt);
  }
  if (latestRemote == null) {
    return (type: latestLocal.type, recordedAt: latestLocal.recordedAt);
  }
  return latestLocal.recordedAt.isAfter(latestRemote.recordedAt)
      ? (type: latestLocal.type, recordedAt: latestLocal.recordedAt)
      : (type: latestRemote.type, recordedAt: latestRemote.recordedAt);
}

/// Whether [local] is the same logical check-in/out as a record the server
/// already returned — matched by type and near-identical time. Used both to
/// let the authoritative remote copy govern status and to avoid showing a
/// duplicate tile in "today's records".
bool _hasRemoteTwin(
  PendingAttendanceRecord local,
  Iterable<AttendanceRecord> remoteRecords,
) {
  return remoteRecords.any(
    (rt) =>
        rt.type == local.type &&
        rt.recordedAt.difference(local.recordedAt).abs() <
            const Duration(minutes: 2),
  );
}

DateTime _dayOf(DateTime d) {
  final local = d.toLocal();
  return DateTime(local.year, local.month, local.day);
}

bool _isToday(DateTime d) {
  return _isSameLocalDay(d, DateTime.now());
}

bool _isSameLocalDay(DateTime a, DateTime b) {
  final localA = a.toLocal();
  final localB = b.toLocal();
  return localA.year == localB.year &&
      localA.month == localB.month &&
      localA.day == localB.day;
}

/// "Today's records" (سجلات اليوم): the server's confirmed records for
/// today — from any device — plus this device's local-queue entries for
/// today, so a fresh check-in appears immediately instead of waiting for
/// the next bootstrap. A local entry already represented in
/// [AttendanceControllerState.remoteTodayRecords] (matched by type and
/// recorded time) isn't duplicated.
final todayAttendanceProvider = Provider<List<TodayAttendanceItem>>((ref) {
  final today = ref.watch(currentLocalDayProvider);
  // Re-filter both sources against the reactive day — remoteTodayRecords
  // was filtered at fetch time, so after midnight it holds yesterday's
  // records until the next bootstrap/refresh.
  final remoteToday = ref
      .watch(attendanceControllerProvider)
      .remoteTodayRecords
      .where((r) => _isSameLocalDay(r.recordedAt, today))
      .toList();
  final queue = ref.watch(attendanceQueueProvider);

  final localToday = queue
      .where((r) => _isSameLocalDay(r.recordedAt, today))
      .where((r) => !_hasRemoteTwin(r, remoteToday));

  final items = [
    ...remoteToday.map(TodayAttendanceItem.remote),
    ...localToday.map(TodayAttendanceItem.local),
  ];
  items.sort((a, b) => b.recordedAt.compareTo(a.recordedAt));
  return items;
});
