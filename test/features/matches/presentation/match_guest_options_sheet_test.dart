import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patotas_app/features/matches/presentation/widgets/match_guest_options_sheet.dart';

void main() {
  testWidgets('opção de cadastrado fica desabilitada sem partida', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: MatchGuestOptionsSheet(canChooseExisting: false)),
    ));
    final tile = tester.widget<ListTile>(find.ancestor(
      of: find.text('Escolher cadastrado'), matching: find.byType(ListTile),
    ));
    expect(tile.onTap, isNull);
  });

  for (final entry in {
    'Escolher cadastrado': MatchGuestChoice.existing,
    'Adicionar novo convidado': MatchGuestChoice.newGuest,
  }.entries) {
    testWidgets('${entry.key} abre a opção escolhida', (tester) async {
      MatchGuestChoice? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                return TextButton(
                  onPressed: () async {
                    result = await showModalBottomSheet<MatchGuestChoice>(
                      context: context,
                      builder: (_) =>
                          const MatchGuestOptionsSheet(canChooseExisting: true),
                    );
                  },
                  child: const Text('Abrir'),
                );
              },
            ),
          ),
        ),
      );
      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();
      expect(find.text('Escolher cadastrado'), findsOneWidget);
      expect(find.text('Adicionar novo convidado'), findsOneWidget);
      await tester.tap(find.text(entry.key));
      await tester.pumpAndSettle();
      expect(result, entry.value);
    });
  }
}
