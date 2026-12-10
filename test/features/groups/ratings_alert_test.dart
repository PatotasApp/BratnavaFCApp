import 'package:flutter_test/flutter_test.dart';
import 'package:patotas_app/features/groups/presentation/providers/ratings_alert_provider.dart';

void main() {
  test('alerta considera notas específicas da função e ignora inativos', () {
    expect(
        playerHasIncompleteRatings({
          'status': 1,
          'attackRating': 0,
          'defenseRating': 3,
          'overallRating': 5
        }),
        isFalse);
    expect(
        playerHasIncompleteRatings(
            {'status': 1, 'attackRating': 3, 'defenseRating': 3}),
        isTrue);
    expect(
        playerHasIncompleteRatings({
          'status': 1,
          'isGoalkeeper': true,
          'footworkRating': 3,
          'reflexRating': 2
        }),
        isTrue);
    expect(
        playerHasIncompleteRatings(
            {'status': 1, 'isGuest': true, 'guestStarRating': 4}),
        isFalse);
    expect(playerHasIncompleteRatings({'status': 1, 'isGuest': true}), isFalse);
    expect(playerHasIncompleteRatings({'status': 0}), isFalse);
  });
}
