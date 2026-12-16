import 'package:flutter/widgets.dart';

/// Ponto de onde o menu de compartilhar do sistema "sai" na tela.
///
/// Obrigatório no iPad e, desde o iOS 26, também no iPhone: sem ele (ou com um
/// retângulo vazio ou fora da tela) o share_plus devolve erro e o menu não abre.
/// Devolve sempre um retângulo pequeno e dentro da tela: o centro da parte
/// visível do widget de [context] ou, na falta dela, o centro da tela.
///
/// Calcule antes de fechar a tela ou a folha a que [context] pertence.
Rect shareOriginOf(BuildContext context) {
  final screen = Offset.zero & MediaQuery.sizeOf(context);
  var center = screen.center;
  final box = context.findRenderObject();
  if (box is RenderBox && box.hasSize) {
    final visible =
        (box.localToGlobal(Offset.zero) & box.size).intersect(screen);
    if (visible.width > 2 && visible.height > 2) center = visible.center;
  }
  return Rect.fromCenter(center: center, width: 2, height: 2);
}
