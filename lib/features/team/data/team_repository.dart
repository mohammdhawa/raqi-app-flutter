import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/api_failure.dart';
import '../../../core/network/api_client.dart';
import '../domain/team.dart';

class TeamRepository {
  TeamRepository(this._api);

  final ApiClient _api;

  /// `GET /me/team`. Throws [ApiFailure] on errors.
  Future<Team> myTeam() async {
    try {
      final response = await _api.dio.get<Map<String, dynamic>>('/me/team');
      return Team.fromJson(response.data ?? const {});
    } on DioException catch (e) {
      if (e.error is ApiFailure) throw e.error as ApiFailure;
      rethrow;
    }
  }
}

final teamRepositoryProvider = Provider<TeamRepository>((ref) {
  return TeamRepository(ref.watch(apiClientProvider));
});

final myTeamProvider = FutureProvider.autoDispose<Team>((ref) {
  return ref.watch(teamRepositoryProvider).myTeam();
});
