import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/api_failure.dart';
import '../../../core/network/api_client.dart';
import '../domain/my_team.dart';

class MyTeamRepository {
  MyTeamRepository(this._api);

  final ApiClient _api;

  /// `GET /me/team`. Throws [ApiFailure] on errors.
  Future<MyTeam> myTeam() async {
    try {
      final response = await _api.dio.get<Map<String, dynamic>>('/me/team');
      return MyTeam.fromJson(response.data ?? const {});
    } on DioException catch (e) {
      if (e.error is ApiFailure) throw e.error as ApiFailure;
      rethrow;
    }
  }
}

final myTeamRepositoryProvider = Provider<MyTeamRepository>((ref) {
  return MyTeamRepository(ref.watch(apiClientProvider));
});

final myTeamProvider = FutureProvider.autoDispose<MyTeam>((ref) {
  return ref.watch(myTeamRepositoryProvider).myTeam();
});
