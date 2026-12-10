import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patotas_app/features/polls/domain/entities/poll_detail.dart';
import 'package:patotas_app/features/polls/presentation/widgets/admin_multi_vote_picker.dart';
import 'package:patotas_app/features/polls/presentation/widgets/admin_response_row.dart';
import 'package:patotas_app/features/polls/presentation/widgets/poll_option_image.dart';

void main() {
  const image =
      'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/aN8AAAAASUVORK5CYII=';
  final option = PollOption.fromJson({
    'id': 'a',
    'text': 'Opção',
    'images': [image],
    'voteCount': 0
  });

  test('lê imagens da API e preserva imagens após resposta de voto', () {
    final before = PollDetail.fromJson({
      'id': 'p',
      'options': [
        {
          'id': 'a',
          'text': 'Opção',
          'images': [image]
        }
      ]
    });
    final after = PollDetail.fromJson({
      'id': 'p',
      'options': [
        {'id': 'a', 'text': 'Opção', 'images': [], 'voteCount': 1}
      ]
    });
    final result = after.preserveOptionImagesFrom(before);
    expect(result.options.single.images, [image]);
    expect(result.options.single.voteCount, 1);
    expect(
        PollOption.fromJson({'imageUrl': 'https://example.com/a.png'}).imageUrl,
        'https://example.com/a.png');
  });

  testWidgets('administrador vê imagens em votos individuais e múltiplos',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Column(children: [
      AdminSingleVotePicker(
          options: [option],
          selectedId: null,
          enabled: true,
          onSelected: (_) {}),
      AdminMultiVotePicker(
          options: [option],
          selectedIds: const [],
          enabled: true,
          onSave: (_) {}),
    ]))));
    await tester.tap(find.text('Sem resposta'));
    await tester.pumpAndSettle();
    expect(find.byType(PollOptionImage), findsOneWidget);
    Navigator.of(tester.element(find.byType(PollOptionImage))).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Selecionar'));
    await tester.pumpAndSettle();
    expect(find.byType(PollOptionImage), findsOneWidget);
  });

  testWidgets('tocar na miniatura amplia sem selecionar a opção',
      (tester) async {
    var votes = 0;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Center(
      child: GestureDetector(
        onTap: () => votes++,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const PollImageThumbnail(source: image),
          const SizedBox(width: 24),
          const Text('Escolha'),
        ]),
      ),
    ))));
    await tester.tap(find.byType(PollImageThumbnail));
    await tester.pumpAndSettle();
    expect(votes, 0);
    expect(find.byType(PollImageViewer), findsOneWidget);
    await tester.tap(find.byTooltip('Fechar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Escolha'));
    expect(votes, 1);
  });

  for (final brightness in [Brightness.light, Brightness.dark]) {
    testWidgets('visualizador mantém margens no tema ${brightness.name}',
        (tester) async {
      tester.view.physicalSize = const Size(320, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(MaterialApp(
        theme: ThemeData(brightness: brightness),
        home: Scaffold(
            body: Builder(
                builder: (context) => TextButton(
                      onPressed: () => showDialog<void>(
                          context: context,
                          builder: (_) =>
                              const PollImageViewer(images: [image])),
                      child: const Text('Abrir'),
                    ))),
      ));
      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();
      final dialog = tester.getRect(find
          .descendant(of: find.byType(Dialog), matching: find.byType(Material))
          .first);
      final photo = tester.getRect(find.byType(PollOptionImage));
      expect(dialog.left, greaterThanOrEqualTo(24));
      expect(dialog.right, lessThanOrEqualTo(296));
      expect(photo.left - dialog.left, greaterThanOrEqualTo(16));
      expect(dialog.right - photo.right, greaterThanOrEqualTo(16));
      await tester.tap(find.byTooltip('Fechar'));
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsNothing);
    });
  }
}
