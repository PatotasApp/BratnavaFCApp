import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/datasources/retrospective_remote_datasource.dart';
import '../../domain/entities/player_retrospective.dart';

final _retrospectiveDsProvider = Provider<RetrospectiveRemoteDataSource>(
  (ref) => RetrospectiveRemoteDataSource(ref.watch(dioProvider)),
);

typedef RetrospectiveGroup = ({String id, String name});
final retrospectiveAccessProvider =
    FutureProvider.autoDispose.family<bool, String>((ref, groupId) async {
  final result = await ref
      .watch(dioProvider)
      .get('/api/Retrospective/group/$groupId/access');
  return result.data is Map && result.data['enabled'] == true;
});
final retrospectiveGroupsProvider =
    FutureProvider.autoDispose<List<RetrospectiveGroup>>((ref) async {
  final result =
      await ref.watch(dioProvider).get('/api/Retrospective/available-groups');
  if (result.data is! List)
    throw const FormatException('Lista de patotas indisponível');
  return (result.data as List)
      .whereType<Map<String, dynamic>>()
      .map((g) =>
          (id: g['id'].toString(), name: (g['name'] as String? ?? 'Patota')))
      .toList();
});

typedef RetrospectiveQuery = ({String groupId, String? playerId, int? year});

final retrospectiveProvider =
    FutureProvider.autoDispose.family<PlayerRetrospective, RetrospectiveQuery>(
  (ref, q) => ref
      .watch(_retrospectiveDsProvider)
      .fetch(q.groupId, playerId: q.playerId, year: q.year),
);
