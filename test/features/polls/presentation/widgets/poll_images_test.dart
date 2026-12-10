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
}
