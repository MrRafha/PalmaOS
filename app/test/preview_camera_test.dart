import 'dart:ui' show Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:palmaos/models/preview_camera.dart';

PreviewCamera _preview(int graus) => PreviewCamera(
  textureId: 1,
  tamanhoBuffer: const Size(1280, 960),
  rotacaoGraus: graus,
);

void main() {
  test('sensor 90° com a tela em retrato: gira um quarto', () {
    final p = _preview(90);
    expect(p.quartosDeVolta, 1);
    expect(p.tamanhoNaTela, const Size(960, 1280));
    expect(p.aspecto, closeTo(0.75, 1e-9));
  });

  test('app em paisagem (M32): sem giro, imagem deitada 4:3', () {
    final p = _preview(0);
    expect(p.quartosDeVolta, 0);
    expect(p.tamanhoNaTela, const Size(1280, 960));
    expect(p.aspecto, closeTo(4 / 3, 1e-9));
  });

  test('180° e 270° viram 2 e 3 quartos', () {
    expect(_preview(180).quartosDeVolta, 2);
    expect(_preview(270).quartosDeVolta, 3);
    expect(_preview(270).tamanhoNaTela, const Size(960, 1280));
  });
}
