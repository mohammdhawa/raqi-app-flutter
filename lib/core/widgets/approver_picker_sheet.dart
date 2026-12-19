import 'package:flutter/material.dart';

import '../errors/api_failure.dart';
import '../theme/app_colors.dart';

/// Modal bottom sheet for choosing a submission's approvers: search, tick,
/// confirm.
///
/// Generic over the type each form holds its approvers in — the document forms
/// select `User`s and the leave form selects `LeaveManager`s. Only the display
/// accessors and the candidate loader differ, so those are parameters and
/// everything else (the search, the selection model, the loading and error
/// states, the confirm bar) is shared.
///
/// **Eligibility is the caller's business, not this sheet's.** [loadCandidates]
/// returns exactly who may be picked, already filtered: the document forms drop
/// the chief because their workflow appends them itself, while the leave form
/// must keep the chief, who commonly closes an approval chain. Folding either
/// rule in here would silently impose it on the other feature.
///
/// Selection order is tap order, and it is preserved on the way out — the leave
/// chain is submitted in that order, and the form lets it be rearranged
/// afterwards.
class ApproverPickerSheet<T> extends StatefulWidget {
  const ApproverPickerSheet({
    super.key,
    required this.initialSelection,
    required this.loadCandidates,
    required this.idOf,
    required this.nameOf,
    this.departmentOf,
    this.sectionOf,
    this.maxSelection,
  });

  /// Who is already on the chain. Re-opening the sheet edits that selection
  /// rather than starting a new one, so nothing is lost by opening it to look.
  final List<T> initialSelection;

  /// Fetches the pickable candidates. Called on open and again on retry, so a
  /// roster that changed since the form loaded is picked up by re-opening the
  /// sheet — which is how a stale approver gets replaced after a 422.
  final Future<List<T>> Function() loadCandidates;

  final int Function(T approver) idOf;
  final String Function(T approver) nameOf;
  final String? Function(T approver)? departmentOf;
  final String? Function(T approver)? sectionOf;

  /// Ceiling the server also enforces, or null where there is none. At the
  /// limit the unpicked rows stop responding instead of letting the user build
  /// a selection that can only come back as a 422.
  final int? maxSelection;

  /// Present the picker. Returns the selection on confirm, or null when the
  /// sheet is dismissed — which callers must treat as "leave it alone", not as
  /// an empty selection.
  static Future<List<T>?> show<T>(
    BuildContext context, {
    required List<T> initial,
    required Future<List<T>> Function() loadCandidates,
    required int Function(T approver) idOf,
    required String Function(T approver) nameOf,
    String? Function(T approver)? departmentOf,
    String? Function(T approver)? sectionOf,
    int? maxSelection,
  }) {
    return showModalBottomSheet<List<T>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: AppColors.barrier,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.88,
      ),
      builder: (_) => Container(
        decoration: BoxDecoration(
          color: AppColors.bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(25)),
        ),
        clipBehavior: Clip.antiAlias,
        child: ApproverPickerSheet<T>(
          initialSelection: initial,
          loadCandidates: loadCandidates,
          idOf: idOf,
          nameOf: nameOf,
          departmentOf: departmentOf,
          sectionOf: sectionOf,
          maxSelection: maxSelection,
        ),
      ),
    );
  }

  @override
  State<ApproverPickerSheet<T>> createState() => _ApproverPickerSheetState<T>();
}

class _ApproverPickerSheetState<T> extends State<ApproverPickerSheet<T>> {
  final _searchController = TextEditingController();
  late List<T> _selected;

  List<T> _allResults = [];
  List<T> _filteredResults = [];

  bool _isLoading = true;
  ApiFailure? _error;

  @override
  void initState() {
    super.initState();
    _selected = [...widget.initialSelection];
    _searchController.addListener(_applyFilter);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  @override
  void dispose() {
    _searchController.removeListener(_applyFilter);
    _searchController.dispose();
    super.dispose();
  }

  bool get _atLimit =>
      widget.maxSelection != null && _selected.length >= widget.maxSelection!;

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final results = await widget.loadCandidates();
      if (!mounted) return;
      setState(() {
        _allResults = results;
        _isLoading = false;
      });
      _applyFilter();
    } on ApiFailure catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _isLoading = false;
      });
    } catch (e, stackTrace) {
      debugPrint('Approver picker failed to load: $e\n$stackTrace');
      if (!mounted) return;
      setState(() {
        _error = ApiFailure(
          code: ApiErrorCode.unknown,
          message: arabicMessageFor(ApiErrorCode.unknown),
        );
        _isLoading = false;
      });
    }
  }

  /// Filters over the loaded page, on every field the row displays, so a search
  /// never hides something the user can see.
  void _applyFilter() {
    final query = _searchController.text.trim().toLowerCase();
    setState(() {
      if (query.isEmpty) {
        _filteredResults = List.of(_allResults);
        return;
      }
      _filteredResults = _allResults.where((approver) {
        final haystack = [
          widget.nameOf(approver),
          widget.departmentOf?.call(approver) ?? '',
          widget.sectionOf?.call(approver) ?? '',
        ].join(' ').toLowerCase();
        return haystack.contains(query);
      }).toList();
    });
  }

  void _toggle(T approver) {
    final id = widget.idOf(approver);
    final index = _selected.indexWhere((s) => widget.idOf(s) == id);
    // Deselecting always works; only adding is capped.
    if (index < 0 && _atLimit) return;
    setState(() {
      if (index >= 0) {
        _selected.removeAt(index);
      } else {
        _selected.add(approver);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final bottomPad = MediaQuery.of(context).padding.bottom;
    final keyboard = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 10),
          Center(
            child: Container(
              width: 32,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.pick(const Color(0xFFC9D2C7), const Color(0xFF55635B)),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(19, 16, 19, 0),
            child: Text(
              'اختيار المعتمدين',
              style: TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.w800,
                color: AppColors.text,
                height: 1.25,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(19, 4, 19, 12),
            child: Text(
              'حدّد الأشخاص المشاركين في مسار الاعتماد.',
              style: TextStyle(fontSize: 12, color: AppColors.text2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 19),
            child: TextField(
              key: const ValueKey('approver-search'),
              controller: _searchController,
              textInputAction: TextInputAction.search,
              style: TextStyle(fontSize: 13, color: AppColors.text),
              decoration: InputDecoration(
                hintText: 'ابحث بالاسم أو القسم',
                prefixIcon: const Icon(Icons.search_rounded, size: 21),
                filled: true,
                fillColor: AppColors.surface,
                contentPadding: const EdgeInsets.symmetric(vertical: 13),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: AppColors.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide:
                      BorderSide(color: AppColors.primary, width: 1.5),
                ),
              ),
            ),
          ),
          if (_selected.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(19, 10, 19, 0),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final s in _selected)
                    InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: () => _toggle(s),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 11, vertical: 5),
                        decoration: BoxDecoration(
                          color: AppColors.pick(const Color(0xFFE5EFE4), const Color(0xFF2A4033)),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: AppColors.pick(const Color(0xFFADC6AD), const Color(0xFF4F7A5C))),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              widget.nameOf(s),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Icon(Icons.close_rounded,
                                size: 13, color: AppColors.primary),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          Flexible(child: _buildBody()),
          Padding(
            padding: EdgeInsets.fromLTRB(19, 12, 19, 14 + bottomPad),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_atLimit)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      'بلغت الحد الأقصى (${widget.maxSelection} معتمدين). '
                      'ألغِ اختيار أحدهم لإضافة غيره.',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.pendingText,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                SizedBox(
                  height: 47,
                  child: ElevatedButton(
                    key: const Key('confirm-approver-selection'),
                    onPressed: _selected.isEmpty
                        ? null
                        : () => Navigator.pop(context, _selected),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      disabledBackgroundColor:
                          AppColors.primary.withValues(alpha: 0.4),
                      foregroundColor: AppColors.onPrimary,
                      disabledForegroundColor:
                          AppColors.onPrimary.withValues(alpha: 0.75),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                      elevation: 0,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text(
                          'تأكيد الاختيار',
                          style: TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w700),
                        ),
                        if (_selected.isNotEmpty)
                          Text(
                            ' · ${_selected.length}',
                            style: const TextStyle(
                                fontSize: 15, fontWeight: FontWeight.w700),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return Padding(
        padding: const EdgeInsets.all(32),
        child: Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      );
    }

    if (_error != null) {
      if (_error!.code == ApiErrorCode.forbidden) {
        return Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'لا تملك صلاحية عرض قائمة المستخدمين.\n'
            'تواصل مع المسؤول لإضافة نقطة وصول لقائمة المعتمدين.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.text2, fontSize: 13),
          ),
        );
      }
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              arabicMessageFor(_error!.code, fallback: _error!.message),
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.text2, fontSize: 13),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _load,
              icon: const Icon(Icons.refresh),
              label: const Text('إعادة المحاولة'),
            ),
          ],
        ),
      );
    }

    if (_filteredResults.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          _allResults.isEmpty
              ? 'لا يوجد معتمدون متاحون.'
              : 'لا توجد نتائج مطابقة للبحث.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.text2, fontSize: 13),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 19),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: ListView.separated(
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          itemCount: _filteredResults.length,
          separatorBuilder: (_, __) =>
              Divider(height: 1, color: AppColors.border),
          itemBuilder: (_, i) {
            final approver = _filteredResults[i];
            final id = widget.idOf(approver);
            final isSelected = _selected.any((s) => widget.idOf(s) == id);
            return _buildRow(approver, isSelected);
          },
        ),
      ),
    );
  }

  static List<(Color, Color)> get _tints => [
        (AppColors.sage, AppColors.pick(AppColors.primary, AppColors.sageText)),
        (AppColors.skyBg, AppColors.skyText),
        (AppColors.lavBg, AppColors.lavText),
        (AppColors.accentSoft, AppColors.accentText),
      ];

  Widget _buildRow(T approver, bool isSelected) {
    final department = widget.departmentOf?.call(approver);
    final section = widget.sectionOf?.call(approver);
    final placement = [
      if (section != null && section.isNotEmpty) section,
      if (department != null && department.isNotEmpty) department,
    ].join(' · ');
    // Nothing more can be added at the limit, so an unpicked row says so by
    // dimming rather than by accepting a tap that does nothing.
    final blocked = !isSelected && _atLimit;
    final name = widget.nameOf(approver);
    final tint =
        _tints[name.runes.fold<int>(0, (a, r) => a + r) % _tints.length];

    return Opacity(
      opacity: blocked ? 0.45 : 1,
      child: InkWell(
        key: ValueKey('approver-option-${widget.idOf(approver)}'),
        onTap: blocked ? null : () => _toggle(approver),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 37,
                  height: 37,
                  decoration:
                      BoxDecoration(color: tint.$1, shape: BoxShape.circle),
                  alignment: Alignment.center,
                  child: Text(
                    _initials(name),
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      color: tint.$2,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.text,
                        ),
                      ),
                      if (placement.isNotEmpty)
                        Text(
                          placement,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 11, color: AppColors.text2),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                isSelected
                    ? Icon(Icons.check_rounded,
                        size: 20, color: AppColors.primary)
                    : Container(
                        width: 18,
                        height: 18,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                              color: AppColors.pick(const Color(0xFF34443B), const Color(0xFFB1BFB5)), width: 1.5),
                        ),
                      ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// First letter of the first name plus first letter of the last. Guards the
  /// empty string a payload without a name would otherwise turn into a crash.
  String _initials(String name) {
    final parts =
        name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '؟';
    if (parts.length == 1) return parts.first.characters.first;
    return '${parts.first.characters.first} ${parts.last.characters.first}';
  }
}
