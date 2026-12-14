import 'package:patotas_app/features/shell/domain/shell_navigation_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('shellNavigationIndexForPath', () {
    test('seleciona as quatro áreas principais', () {
      expect(shellNavigationIndexForPath('/app'), 0);
      expect(shellNavigationIndexForPath('/app/matches'), 1);
      expect(shellNavigationIndexForPath('/app/search'), 2);
      expect(shellNavigationIndexForPath('/app/history'), 3);
    });

    test('mantém a área pai selecionada em uma rota interna', () {
      expect(shellNavigationIndexForPath('/app/matches/partida-1'), 1);
      expect(shellNavigationIndexForPath('/app/search/patota-1'), 2);
      expect(shellNavigationIndexForPath('/app/history/g-1/m-1'), 3);
    });

    test('seleciona Mais nas demais telas autenticadas', () {
      expect(shellNavigationIndexForPath('/app/polls/votes'), 4);
      expect(shellNavigationIndexForPath('/app/conquistas'), 4);
      expect(shellNavigationIndexForPath('/app/account'), 4);
    });
  });

  group('isShellMenuItemVisible', () {
    test(
        'convidado com patota acessa histórico, eventos e uniformes sem menus restritos',
        () {
      bool visible(String path) => isShellMenuItemVisible(
          path: path, isAdmin: false, canSeeStats: true, isGroupGuest: true);
      for (final path in [
        '/app/player-history',
        '/app/polls/events',
        '/app/team-colors',
        '/app/groups',
        '/app/championships'
      ]) {
        expect(visible(path), isTrue, reason: path);
      }
      for (final path in [
        '/app/visual-stats',
        '/app/conquistas',
        '/app/calendar',
        '/app/absences',
        '/app/polls/votes',
        '/app/payments'
      ]) {
        expect(visible(path), isFalse, reason: path);
      }
    });
    test('oculta todos os menus administrativos de usuários comuns', () {
      for (final path in shellAdminOnlyMenuPaths) {
        expect(
          isShellMenuItemVisible(
            path: path,
            isAdmin: false,
            canSeeStats: false,
          ),
          isFalse,
          reason: '$path não pode aparecer para usuário comum',
        );
      }
    });

    test('inclui Conquistas entre os menus exclusivos do administrador', () {
      expect(shellAdminOnlyMenuPaths, contains('/app/conquistas'));
      expect(
        isShellMenuItemVisible(
          path: '/app/conquistas',
          isAdmin: true,
          canSeeStats: false,
        ),
        isTrue,
      );
    });

    test('mantém menus comuns visíveis para qualquer membro', () {
      expect(
        isShellMenuItemVisible(
          path: '/app/calendar',
          isAdmin: false,
          canSeeStats: false,
        ),
        isTrue,
      );
    });

    test('respeita separadamente a permissão para estatísticas', () {
      expect(
        isShellMenuItemVisible(
          path: '/app/visual-stats',
          isAdmin: false,
          canSeeStats: false,
          requiresStatsPermission: true,
        ),
        isFalse,
      );
      expect(
        isShellMenuItemVisible(
          path: '/app/visual-stats',
          isAdmin: false,
          canSeeStats: true,
          requiresStatsPermission: true,
        ),
        isTrue,
      );
    });
  });

  group('guestOnlyRedirect', () {
    test('mantém usuário novo sem patota no fluxo normal', () {
      expect(
        guestOnlyRedirect(location: '/app/search', isGuestOnly: false),
        isNull,
      );
    });

    test('leva convidado sem patota para seus convites', () {
      expect(
        guestOnlyRedirect(location: '/app', isGuestOnly: true),
        '/app/match-invitations',
      );
      expect(
        guestOnlyRedirect(location: '/app/search', isGuestOnly: true),
        '/app/match-invitations',
      );
    });

    test('permite convites, partida e conta para convidado', () {
      for (final path in [
        '/app/match-invitations',
        '/app/guest-match/partida-1',
        '/app/account',
        '/app/groups',
        '/app/join-group',
        '/entrar/ABCD2345',
        '/app/theme',
      ]) {
        expect(
          guestOnlyRedirect(location: path, isGuestOnly: true),
          isNull,
          reason: path,
        );
      }
    });
  });
}
