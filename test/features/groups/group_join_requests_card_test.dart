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
            data: options.method == 'GET'
                ? [
                    {'id': 'r1', 'name': 'Pessoa', 'userName': 'pessoa'}
                  ]
                : null));
      }));
      await tester.pumpWidget(ProviderScope(
          overrides: [dioProvider.overrideWithValue(dio)],
          child: MaterialApp(
              home: Scaffold(body: GroupJoinRequestsCard(groupId: 'g1')))));
      await tester.pumpAndSettle();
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
}
