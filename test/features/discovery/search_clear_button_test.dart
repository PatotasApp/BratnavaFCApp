import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patotas_app/core/theme/app_theme.dart';
import 'package:patotas_app/features/discovery/presentation/pages/discovery_search_page.dart';
import 'package:patotas_app/shared/presentation/widgets/input_suffix_button.dart';

void main() {
  for (final brightness in [Brightness.light, Brightness.dark]) {
    testWidgets('limpar pesquisa no tema ${brightness.name}', (tester) async {
      await tester.pumpWidget(ProviderScope(
          child: MaterialApp(
        theme: brightness == Brightness.light ? AppTheme.light : AppTheme.dark,
        home: const Scaffold(body: DiscoverySearchPage()),
      )));
      await tester.enterText(find.byType(TextField), 'je');
      await tester.pump();
      final clear = find.byType(InputSuffixButton);
      expect(clear, findsOneWidget);
      final button = tester.widget<IconButton>(
          find.descendant(of: clear, matching: find.byType(IconButton)));
      expect(button.style!.backgroundColor!.resolve({}), Colors.transparent);
      expect(button.style!.side!.resolve({}), BorderSide.none);
      expect(tester.getSize(clear).width, greaterThanOrEqualTo(44));
      expect(tester.getSize(clear).height, greaterThanOrEqualTo(44));
      await tester.tap(find.byTooltip('Limpar pesquisa'));
      await tester.pump();
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
          isEmpty);
      expect(find.byType(InputSuffixButton), findsNothing);
    });
  }
}
