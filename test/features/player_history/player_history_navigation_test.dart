import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:patotas_app/features/player_history/domain/entities/player_history_models.dart';
import 'package:patotas_app/features/player_history/presentation/pages/player_history_page.dart';
import 'package:patotas_app/shared/presentation/widgets/group_icon_renderer.dart';

void main() {
  Future<void> openHistory(WidgetTester tester, MatchHistoryItem item) async {
    final router = GoRouter(initialLocation: '/', routes: [
      GoRoute(
          path: '/',
          builder: (_, __) => Scaffold(
                  body: PlayerHistoryMatchRow(
                item: item,
                isDark: false,
                icons: GroupIcons.defaults,
                groupId: 'patota',
              ))),
      GoRoute(
          path: '/app/history/:groupId/:matchId',
          builder: (_, state) => Scaffold(
              body: Text(
                  'Jogo ${state.pathParameters['groupId']} ${state.pathParameters['matchId']}'))),
      GoRoute(
          path: '/app/championships/:id',
          builder: (_, state) =>
              Scaffold(body: Text('Campeonato ${state.pathParameters['id']}'))),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
  }

  testWidgets('abre os detalhes da partida comum', (tester) async {
    await openHistory(
        tester,
        const MatchHistoryItem(
          matchId: 'jogo',
          date: '2026-12-01',
          result: 'win',
          teamAScore: 2,
          teamBScore: 1,
          goals: 1,
          assists: 0,
          isMvp: false,
          isOwnGoal: false,
          team: 1,
        ));
    await tester.tap(find.byType(PlayerHistoryMatchRow));
    await tester.pumpAndSettle();
    expect(find.text('Jogo patota jogo'), findsOneWidget);
  });

  testWidgets('abre o campeonato associado', (tester) async {
    await openHistory(
        tester,
        const MatchHistoryItem(
          matchId: 'jogo',
          date: '2026-12-01',
          result: 'win',
          teamAScore: 2,
          teamBScore: 1,
          goals: 1,
          assists: 0,
          isMvp: false,
          isOwnGoal: false,
          team: 1,
          kind: 'championshipGame',
          championshipId: 'campeonato',
        ));
    await tester.tap(find.byType(PlayerHistoryMatchRow));
    await tester.pumpAndSettle();
    expect(find.text('Campeonato campeonato'), findsOneWidget);
  });
}
