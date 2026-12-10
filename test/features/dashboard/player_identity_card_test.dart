import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patotas_app/core/theme/app_theme.dart';
import 'package:patotas_app/features/dashboard/presentation/pages/dashboard_page.dart';
import 'package:patotas_app/features/group_settings/domain/entities/group_settings.dart';
import 'package:patotas_app/features/group_settings/presentation/providers/group_settings_provider.dart';
import 'package:patotas_app/features/player_history/domain/entities/player_history_models.dart';
import 'package:patotas_app/features/seasons/domain/season_models.dart';
import 'package:patotas_app/features/seasons/presentation/providers/seasons_provider.dart';

void main() {
  testWidgets('estatísticas em carregamento não aparecem como zero',
      (tester) async {
    await tester.pumpWidget(ProviderScope(
        overrides: [
          groupSettingsProvider
              .overrideWith((ref, id) async => GroupSettings.defaults()),
          seasonsProvider.overrideWith((ref, id) async => const SeasonsOverview(
              seasons: [], manualMode: false, canUndoClose: false)),
        ],
        child: MaterialApp(
            home: Scaffold(
                body: PlayerIdentityCard(
          userId: null,
          groupId: 'group',
          groupName: 'Patota',
          groupLogoUrl: null,
          playerName: 'Jogador',
          username: 'usuario',
          photoUrl: null,
          isGoalkeeper: false,
          isGuest: false,
          summary: null,
          careerFirstPlayedAt: null,
          loading: true,
          onOpen: () {},
        )))));
    await tester.pump();
    expect(find.text('—'), findsNWidgets(3));
    expect(find.text('0'), findsNothing);
    expect(find.text('Jogador'), findsWidgets);
  });

  for (final brightness in [Brightness.light, Brightness.dark]) {
    for (final guest in [false, true]) {
      testWidgets(
          'cartão $brightness convidado=$guest mantém dados e cabe em tela pequena',
          (tester) async {
        tester.view.physicalSize = const Size(270, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        var opened = false;
        final season = Season(
            id: 's',
            year: 2026,
            number: 1,
            displayName: 'Temporada',
            startsAt: DateTime(2026),
            isPreSeason: true,
            isOpen: true,
            isCurrent: true,
            matches: 0,
            championships: 0);
        await tester.pumpWidget(ProviderScope(
            overrides: [
              groupSettingsProvider
                  .overrideWith((ref, id) async => GroupSettings.defaults()),
              seasonsProvider.overrideWith((ref, id) async => SeasonsOverview(
                  seasons: [season],
                  currentSeasonId: 's',
                  manualMode: false,
                  canUndoClose: false)),
            ],
            child: MaterialApp(
              theme: brightness == Brightness.light
                  ? AppTheme.light
                  : AppTheme.dark,
              home: Scaffold(
                  body: SingleChildScrollView(
                      child: PlayerIdentityCard(
                userId: null,
                groupId: 'group',
                groupName: 'Nome da patota muito comprido ' * 5,
                groupLogoUrl: null,
                playerName: 'Nome do jogador muito comprido ' * 5,
                username: 'usuario_com_nome_muito_longo_' * 6,
                photoUrl: null,
                isGoalkeeper: true,
                isGuest: guest,
                summary: const PlayerHistorySummary(
                    totalMatches: 4,
                    wins: 2,
                    losses: 1,
                    draws: 1,
                    totalGoals: 123,
                    totalAssists: 7,
                    totalMvps: 2),
                careerFirstPlayedAt: null,
                loading: false,
                onOpen: () => opened = true,
              ))),
            )));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('MINHA PATOTA'), findsOneWidget);
        expect(find.text('Goleiro'), findsOneWidget);
        expect(find.text(guest ? 'Convidado' : '1ª temporada'), findsOneWidget);
        expect(
            find.text('Pré-temporada'), guest ? findsNothing : findsOneWidget);
        expect(find.text('gols'), guest ? findsNothing : findsOneWidget);
        expect(find.text('123'), guest ? findsNothing : findsOneWidget);
        await tester.ensureVisible(find.text('Ver meu histórico'));
        await tester.tap(find.text('Ver meu histórico'));
        expect(opened, isTrue);
      });
    }
  }
}
