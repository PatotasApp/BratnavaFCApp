import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patotas_app/features/payments/presentation/widgets/create_event_charge_sheet.dart';
import 'package:patotas_app/features/polls/domain/entities/poll_detail.dart';

void main() {
  testWidgets('valor digitado usa vírgula no campo e envia reais e centavos', (tester) async {
    Map<String, dynamic>? sent;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: CreateEventChargeSheet(
      title: 'Janta',
      players: const [EventChargePlayer(id: 'p1', name: 'Fulano', confirmed: true, guests: [])],
      onSubmit: (dto) async { sent = dto; },
    ))));
    final amount = find.byType(TextField).at(1);
    await tester.enterText(amount, '1299');
    await tester.pump();
    expect(find.text('12,99'), findsOneWidget);
    expect(find.byTooltip('Inserir vírgula'), findsNothing);
    await tester.ensureVisible(find.text('Criar cobrança'));
    await tester.tap(find.text('Criar cobrança'));
    await tester.pump();
    expect(sent!['amount'], 12.99);
  });

  testWidgets('confirma presença, acompanhantes e opção de não cobrar crianças',
      (tester) async {
    Map<String, dynamic>? sent;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: CreateEventChargeSheet(
      title: 'Janta',
      initialAmount: 20,
      players: const [
        EventChargePlayer(id: 'p1', name: 'Fulano', confirmed: true, guests: [
          PollGuest(id: 'g1', name: 'Adulto', isAdult: true),
          PollGuest(id: 'g2', name: 'Criança', isAdult: false),
        ]),
        EventChargePlayer(id: 'p2', name: 'Outro', confirmed: false, guests: [])
      ],
      onSubmit: (dto) async {
        sent = dto;
      },
    ))));
    expect(find.text('3 pessoas · R\$ 60,00'), findsOneWidget);
    await tester.tap(find.text('Não cobrar crianças'));
    await tester.pump();
    expect(find.text('2 pessoas · R\$ 40,00'), findsOneWidget);
    await tester.ensureVisible(find.byTooltip('Adicionar Adultos extras').first);
    await tester.tap(find.byTooltip('Adicionar Adultos extras').first);
    await tester.pump();
    expect(find.text('3 pessoas · R\$ 60,00'), findsOneWidget);
    await tester.ensureVisible(find.text('Criar cobrança'));
    await tester.tap(find.text('Criar cobrança'));
    await tester.pump();
    expect(sent!['excludeChildren'], isTrue);
    final attendees = sent!['attendees'] as List;
    expect(attendees.length, 1);
    expect(attendees.first['includePlayer'], isTrue);
    expect(attendees.first['guestIds'], ['g1', 'g2']);
    expect(attendees.first['additionalAdults'], 1);
  });
}
