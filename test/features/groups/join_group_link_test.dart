import 'package:flutter_test/flutter_test.dart';
import 'package:patotas_app/core/share/pending_share_link.dart';

void main() {
  test('preserva link de entrada válido durante o login', () {
    final pending = PendingShareLink();
    pending
        .remember(Uri.parse('https://open.patotasapp.com.br/entrar/ABCD2345'));
    expect(pending.take(), '/entrar/ABCD2345');
    expect(pending.take(), isNull);
  });

  test('não guarda caminho de entrada com código inválido', () {
    final pending = PendingShareLink();
    pending.remember(Uri.parse('https://open.patotasapp.com.br/entrar/abc'));
    expect(pending.take(), isNull);
  });
}
