import 'package:flutter_test/flutter_test.dart';
import 'package:patotas_app/features/matches/domain/entities/match_models.dart';

void main() {
  test('guest invitation is read independently from inclusion in the match',
      () {
    final guest = MatchPlayerInfo.fromJson({
      'playerId': 'guest',
      'isGuest': true,
      'hasMatchInvite': false,
    });
    expect(guest.isGuest, isTrue);
    expect(guest.hasMatchInvite, isFalse);

    final invited = MatchPlayerInfo.fromJson({
      'playerId': 'guest',
      'isGuest': true,
      'hasMatchInvite': true,
    });
    expect(invited.hasMatchInvite, isTrue);
  });
}
