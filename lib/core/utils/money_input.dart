import 'package:flutter/services.dart';

/// Formats digits as reais and cents: typing 1299 displays 12,99.
class MoneyInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    if (newValue.text.isEmpty) return const TextEditingValue();
    var digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty || digits.length > 12) return oldValue;
    if (oldValue.text.length == newValue.text.length + 1 &&
        oldValue.text.replaceAll(RegExp(r'[^0-9]'), '') == digits &&
        newValue.selection.isValid && newValue.selection.baseOffset > 0) {
      final offset = newValue.selection.baseOffset.clamp(0, newValue.text.length);
      final before = newValue.text.substring(0, offset).replaceAll(RegExp(r'[^0-9]'), '').length;
      if (before > 0) digits = digits.replaceRange(before - 1, before, '');
    }
    if (digits.isEmpty) return const TextEditingValue();
    final cents = int.parse(digits);
    final text = '${cents ~/ 100},${(cents % 100).toString().padLeft(2, '0')}';
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
  }
}
