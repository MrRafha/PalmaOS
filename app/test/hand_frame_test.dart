import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:palmaos/config/gesture_config.dart';
import 'package:palmaos/models/hand_frame.dart';

HandFrame _mao(double pulsoAoMedio) => HandFrame(
  pontos: [
    for (var i = 0; i < 21; i++)
      i == 9 ? Offset(320, 240 - pulsoAoMedio) : const Offset(320, 240),
  ],
  tamanhoImagem: const Size(640, 480),
);

void main() {
  test('tamanho da mão em larguras da imagem', () {
    expect(_mao(96).tamanhoMao, closeTo(0.15, 1e-9));
    expect(
      const HandFrame(pontos: null, tamanhoImagem: Size(640, 480)).tamanhoMao,
      isNull,
    );
  });

  test('mão perto vale; mão longe (outra pessoa) fica abaixo do mínimo', () {
    expect(_mao(90).tamanhoMao, greaterThan(GestureConfig.tamanhoMinimoMao));
    expect(_mao(20).tamanhoMao, lessThan(GestureConfig.tamanhoMinimoMao));
  });
}
