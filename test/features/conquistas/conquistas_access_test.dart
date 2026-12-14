import 'package:flutter_test/flutter_test.dart';
import 'package:patotas_app/features/shell/domain/shell_navigation_policy.dart';

void main() {
  test('conquistas aparecem a mensalistas, convidados e administradores', () {
    for (final admin in [true, false]) {
      for (final guest in [true, false]) {
        expect(
            isShellMenuItemVisible(
                path: '/app/conquistas',
                isAdmin: admin,
                isGroupGuest: guest,
                canSeeStats: false),
            isTrue);
      }
    }
    expect(guestOnlyRedirect(location: '/app/conquistas', isGuestOnly: true),
        isNull);
  });
}
