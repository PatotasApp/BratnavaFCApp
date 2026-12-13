import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patotas_app/features/auth/presentation/providers/auth_provider.dart';
import 'package:patotas_app/features/groups/presentation/widgets/group_join_requests_card.dart';

void main() {
  for (final guest in [false, true]) {
    testWidgets('aprova como ${guest ? 'convidado' : 'mensalista'}',
        (tester) async {
      dynamic decision;
      final dio = Dio(BaseOptions(baseUrl: 'https://example.test'));
      dio.interceptors.add(InterceptorsWrapper(onRequest: (options, handler) {
        if (options.method == 'POST') decision = options.data;
        handler.resolve(Response(
            requestOptions: options,
            statusCode: 200,
            data: options.path == '/api/discovery/groups/g1'
                ? {
                    'data': {
                      'groupId': 'g1',
                      'name': 'Patota',
                      'code': 'ABCD1234'
                    }
                  }
                : options.method == 'GET'
                    ? [
                        {
                          'id': 'r1',
                          'name': 'Pessoa',
                          'userName': 'pessoa',
                          'createDate': '2026-12-13T12:00:00Z'
                        }
                      ]
                    : null));
      }));
      await tester.pumpWidget(ProviderScope(
          overrides: [dioProvider.overrideWithValue(dio)],
          child: MaterialApp(
              home: Scaffold(body: GroupJoinRequestsCard(groupId: 'g1')))));
      await tester.pumpAndSettle();
      expect(find.text('1'), findsOneWidget);
      expect(find.text('Solicitações de entrada'), findsNothing);
      await tester.tap(find.text('Acesso à patota'));
      await tester.pumpAndSettle();
      expect(find.text('ABCD1234'), findsOneWidget);
      expect(find.textContaining('13/12/2026'), findsOneWidget);
      final local = DateTime.parse('2026-12-13T12:00:00Z').toLocal();
      final time =
          '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
      expect(find.textContaining(time), findsOneWidget);
      await tester.tap(find.byTooltip('Aceitar'));
      await tester.pumpAndSettle();
      if (guest) {
        await tester.tap(find.text('Convidado'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('Aprovar'));
      await tester.pumpAndSettle();
      expect(decision, {'memberType': guest ? 2 : 1});
    });
  }

  testWidgets('recolhido sem solicitações e rotação confirmada',
      (tester) async {
    final dio = Dio(BaseOptions(baseUrl: 'https://example.test'));
    dio.interceptors.add(InterceptorsWrapper(onRequest: (options, handler) {
      final data = options.path.endsWith('/code/regenerate')
          ? {'data': 'NOVO1234'}
          : options.path == '/api/discovery/groups/g1'
              ? {
                  'data': {
                    'groupId': 'g1',
                    'name': 'Patota',
                    'code': 'ABCD1234'
                  }
                }
              : <dynamic>[];
      handler.resolve(
          Response(requestOptions: options, statusCode: 200, data: data));
    }));
    await tester.pumpWidget(ProviderScope(
      overrides: [dioProvider.overrideWithValue(dio)],
      child: const MaterialApp(
          home: Scaffold(body: GroupJoinRequestsCard(groupId: 'g1'))),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Acesso à patota'), findsOneWidget);
    expect(find.text('Nenhuma solicitação pendente.'), findsNothing);
    await tester.tap(find.text('Acesso à patota'));
    await tester.pumpAndSettle();
    expect(find.text('Nenhuma solicitação pendente.'), findsOneWidget);
    await tester.tap(find.byTooltip('Gerar novo código'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gerar novo código').last);
    await tester.pumpAndSettle();
    expect(find.text('NOVO1234'), findsOneWidget);
  });
}
