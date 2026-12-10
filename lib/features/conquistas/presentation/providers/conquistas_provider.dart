import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/datasources/conquistas_remote_datasource.dart';
import '../../domain/entities/conquista_models.dart';

final _conquistasDataSourceProvider = Provider<ConquistasRemoteDataSource>(
  (ref) => ConquistasRemoteDataSource(ref.watch(dioProvider)),
);

typedef GroupConquistasArgs = ({String groupId, String? seasonId});

typedef ConquistasGroup = ({String id, String name, String playerId});
final conquistasGroupsProvider =
    FutureProvider.autoDispose<List<ConquistasGroup>>((ref) async {
  final response =
      await ref.watch(dioProvider).get('/api/Conquistas/available-groups');
  if (response.data is! List)
    throw const FormatException('Lista de patotas indisponível.');
  return (response.data as List)
      .whereType<Map<String, dynamic>>()
      .map((g) => (
            id: g['id'].toString(),
            name: (g['name'] as String? ?? 'Patota'),
            playerId: g['playerId'].toString(),
          ))
      .toList();
});

final groupConquistasProvider =
    FutureProvider.autoDispose.family<GroupConquistas, GroupConquistasArgs>(
  (ref, args) => ref
      .watch(_conquistasDataSourceProvider)
      .fetchGroup(args.groupId, seasonId: args.seasonId),
);

final publicProfileProvider =
    FutureProvider.autoDispose.family<UserPublicProfile, String>(
  (ref, userId) =>
      ref.watch(_conquistasDataSourceProvider).fetchProfile(userId),
);

final profilePrivacyProvider = FutureProvider.autoDispose<ProfilePrivacy>(
  (ref) => ref.watch(_conquistasDataSourceProvider).fetchPrivacy(),
);

Future<ProfilePrivacy> saveProfilePrivacy(
  WidgetRef ref,
  ProfilePrivacy privacy,
) async {
  final result =
      await ref.read(_conquistasDataSourceProvider).updatePrivacy(privacy);
  ref.invalidate(profilePrivacyProvider);
  return result;
}
