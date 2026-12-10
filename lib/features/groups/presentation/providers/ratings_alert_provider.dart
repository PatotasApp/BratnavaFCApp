import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/api/api_constants.dart';
import '../../../auth/presentation/providers/auth_provider.dart';

bool playerHasIncompleteRatings(Map<String, dynamic> player) {
  if ((player['status'] as int? ?? 1) != 1) return false;
  if (player['isGuest'] == true) return player['guestStarRating'] == null;
  final fields = player['isGoalkeeper'] == true
      ? ['footworkRating', 'reflexRating', 'positioningRating']
      : ['overallRating', 'attackRating', 'defenseRating'];
  return fields.any((field) => player[field] == null);
}

final incompleteRatingsCountProvider =
    FutureProvider.autoDispose.family<int, String>((ref, groupId) async {
  final response =
      await ref.watch(dioProvider).get(ApiConstants.groupById(groupId));
  final payload = response.data;
  final raw = payload is Map &&
          (payload.containsKey('data') || payload.containsKey('Data'))
      ? (payload['data'] ?? payload['Data'])
      : payload;
  if (raw is! Map || raw['players'] is! List) {
    throw const FormatException('Dados da patota indisponíveis.');
  }
  return (raw['players'] as List)
      .whereType<Map<String, dynamic>>()
      .where(playerHasIncompleteRatings)
      .length;
});
