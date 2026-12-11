import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patotas_app/features/auth/presentation/providers/auth_provider.dart';
import 'package:patotas_app/features/groups/presentation/pages/join_group_page.dart';

void main() {
  for (final brightness in [Brightness.light, Brightness.dark]) {
    testWidgets('entrada cabe em tela pequena no tema $brightness',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 560));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final dio = Dio(BaseOptions(baseUrl: 'https://example.test'));
      dio.interceptors.add(InterceptorsWrapper(onRequest: (options, handler) {
        handler.resolve(
            Response(requestOptions: options, statusCode: 200, data: []));
      }));
      await tester.pumpWidget(ProviderScope(
          overrides: [dioProvider.overrideWithValue(dio)],
          child: MaterialApp(
              theme: ThemeData(brightness: brightness),
              home: const JoinGroupPage())));
      await tester.pumpAndSettle();
      expect(find.text('Código da patota'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('mostra pedido pendente sem exigir código novamente',
      (tester) async {
    final dio = Dio(BaseOptions(baseUrl: 'https://example.test'));
    dio.interceptors.add(InterceptorsWrapper(onRequest: (options, handler) {
      handler.resolve(Response(requestOptions: options, statusCode: 200, data: [
        {'id': 'request', 'groupName': 'Patota de teste'}
      ]));
    }));
    await tester.pumpWidget(ProviderScope(
        overrides: [dioProvider.overrideWithValue(dio)],
        child: const MaterialApp(home: JoinGroupPage())));
    await tester.pumpAndSettle();
    expect(find.text('Patota de teste'), findsOneWidget);
    expect(find.text('Aguardando aprovação'), findsOneWidget);
    expect(find.text('Cancelar'), findsOneWidget);
  });

  testWidgets('consulta código exato e envia solicitação para aprovação',
      (tester) async {
    final calls = <String>[];
    final dio = Dio(BaseOptions(baseUrl: 'https://example.test'));
    dio.interceptors.add(InterceptorsWrapper(onRequest: (options, handler) {
      calls.add('${options.method} ${options.path}');
      dynamic data = [];
      if (options.path.endsWith('/lookup')) {
        expect(options.data, {'code': 'ABCD2345'});
        data = {
          'id': 'group',
          'name': 'Patota de teste',
          'alreadyMember': false
        };
      } else if (options.method == 'POST') {
        data = {'id': 'request'};
      }
      handler.resolve(
          Response(requestOptions: options, statusCode: 200, data: data));
    }));
    await tester.pumpWidget(ProviderScope(
        overrides: [dioProvider.overrideWithValue(dio)],
        child: const MaterialApp(home: JoinGroupPage())));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'abcd2345');
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    expect(find.text('Patota de teste'), findsOneWidget);
    await tester.tap(find.text('Solicitar entrada'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Solicitação enviada'), findsOneWidget);
    expect(calls, contains('POST /api/group-join-requests'));
  });
}
