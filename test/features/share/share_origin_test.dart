import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patotas_app/core/share/share_origin.dart';

void main() {
  Future<Rect> originAt(WidgetTester tester, Rect widgetRect) async {
    final key = GlobalKey();
    await tester.pumpWidget(MaterialApp(
      home: Stack(clipBehavior: Clip.none, children: [
        Positioned.fromRect(rect: widgetRect, child: SizedBox(key: key)),
      ]),
    ));
    return shareOriginOf(key.currentContext!);
  }

  // Mesma exigência do share_plus no iOS: não vazio e dentro da tela (800×600).
  void expectValid(Rect origin) {
    expect(origin.isEmpty, isFalse);
    expect(origin.left >= 0 && origin.top >= 0, isTrue);
    expect(origin.right <= 800 && origin.bottom <= 600, isTrue);
  }

  testWidgets('usa o centro do widget visível', (tester) async {
    final origin =
        await originAt(tester, const Rect.fromLTWH(100, 200, 50, 40));
    expectValid(origin);
    expect(origin.center, const Offset(125, 220));
  });

  testWidgets('widget maior que a tela ou fora dela continua válido',
      (tester) async {
    expectValid(
        await originAt(tester, const Rect.fromLTWH(0, -300, 800, 2000)));
    expectValid(await originAt(tester, const Rect.fromLTWH(0, 900, 100, 100)));
    expectValid(await originAt(tester, const Rect.fromLTWH(10, 10, 0, 0)));
  });
}
