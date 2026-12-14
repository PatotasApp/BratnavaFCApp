import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patotas_app/core/utils/money_input.dart';

void main() {
  test('digitação desloca os centavos e mantém a vírgula no valor', () {
    final formatter = MoneyInputFormatter();
    var value = const TextEditingValue();
    for (final digit in ['1', '2', '9', '9']) {
      value = formatter.formatEditUpdate(value, TextEditingValue(
        text: '${value.text}$digit',
        selection: TextSelection.collapsed(offset: value.text.length + 1),
      ));
    }
    expect(value.text, '12,99');
    value = formatter.formatEditUpdate(value, const TextEditingValue(
      text: '12,9', selection: TextSelection.collapsed(offset: 4),
    ));
    expect(value.text, '1,29');
    expect(formatter.formatEditUpdate(value, const TextEditingValue()).text, isEmpty);
  });
}
