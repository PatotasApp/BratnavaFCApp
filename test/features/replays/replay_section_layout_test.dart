import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patotas_app/core/constants/app_constants.dart';
import 'package:patotas_app/features/history/presentation/widgets/match_replays_section.dart';
import 'package:patotas_app/features/replays/domain/entities/replay_clip.dart';
import 'package:patotas_app/features/replays/domain/utils/replay_clip_time.dart';
import 'package:patotas_app/features/replays/presentation/pages/replay_video_player_page.dart';

ReplayClip clip(
        {String? objectKey, String? videoUrl, String type = 'GolTimeA'}) =>
    ReplayClip(
      clipId: 'clip-$type',
      matchId: 'match',
      matchDate: '',
      matchPlace: '',
      objectKey: objectKey,
      videoUrl: videoUrl,
      eventType: type,
      createdAt: '2026-01-01T17:32:08Z',
      isLiked: false,
      isFavorited: false,
      likeCount: 12345678,
    );

void main() {
  test('ignora endereço fictício de armazenamento e exige autenticação', () {
    final c =
        clip(videoUrl: 'https://storage-disabled.local/goal-replays/a.mp4');
    expect(resolveClipUrl(c, 'group', null), isNull);
    final url = resolveClipUrl(c, 'group', 'token de teste')!;
    // Mesma API do ambiente (API_URL do config/*.json).
    expect(url, startsWith('${AppConstants.apiUrl}/'));
    expect(Uri.parse(url).queryParameters['t'], 'token de teste');
  });
  test('lê horário válido do arquivo sem confundir com o horário de upload',
      () {
    expect(
        replayClipFilenameTime(
            clip(objectKey: 'replays/182443_GolTimeA_FULL.mp4')),
        '18:24:43');
    expect(
        replayClipFilenameTime(clip(
            videoUrl: 'https://cdn.test/a/235959_GolTimeB_FULL.mp4?token=x')),
        '23:59:59');
    expect(
        replayClipFilenameTime(clip(objectKey: 'replays%2F123456-Jogada.mp4')),
        '12:34:56');
    expect(
        replayClipFilenameTime(clip(objectKey: '246000_Jogada.mp4')), isNull);
    expect(replayClipFilenameTime(clip(objectKey: 'video-antigo.mp4')), isNull);
  });

  testWidgets('filtros e ações cabem em tela estreita', (tester) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(
        child: MaterialApp(
            home: Scaffold(
      body: SingleChildScrollView(
          child: MatchReplaysSection(
        replays: [
          clip(objectKey: 'replays/182443_GolTimeA_FULL.mp4'),
          clip(objectKey: 'replays/182501_GolTimeB_FULL.mp4', type: 'GolTimeB')
        ],
        groupId: 'group',
        accessToken: null,
        isDark: false,
      )),
    ))));
    await tester.pump();
    for (final label in [
      'Todos',
      'Gols',
      'Gol time A',
      'Gol time B',
      'Jogadas'
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    // Filtros compactos devem compartilhar linhas, inclusive em tela estreita.
    expect(tester.getTopLeft(find.text('Todos')).dy,
        tester.getTopLeft(find.text('Gols')).dy);
    expect(
        tester.getTopLeft(find.text('Jogadas')).dy -
            tester.getTopLeft(find.text('Todos')).dy,
        lessThan(150));
    expect(find.text('18:24:43'), findsOneWidget);
    expect(find.text('17:32:08'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Gol time B'));
    await tester.pump();
    expect(find.text('18:24:43'), findsNothing);
    expect(find.text('18:25:01'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('filtros identificam os uniformes e a seleção', (tester) async {
    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(
          home: Scaffold(
              body: SingleChildScrollView(
        child: MatchReplaysSection(
          replays: [clip(type: 'GolTimeA'), clip(type: 'GolTimeB')],
          groupId: 'group',
          accessToken: null,
          isDark: true,
          teamAName: 'Roma',
          teamBName: 'Lazio',
          teamAColor: Colors.red,
          teamBColor: Colors.lightBlue,
        ),
      ))),
    ));
    expect(find.text('Gol Roma'), findsOneWidget);
    expect(find.text('Gol Lazio'), findsOneWidget);
    await tester.tap(find.text('Gol Lazio'));
    await tester.pump();
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
