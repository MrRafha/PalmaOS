import 'dart:ui' show Size;

import 'package:flutter/services.dart' show DeviceOrientation;
import 'package:flutter_test/flutter_test.dart';
import 'package:palmaos/models/preview_camera.dart';
import 'package:palmaos/services/camera_service.dart';

PreviewCamera _preview(int graus, {bool espelhar = false}) => PreviewCamera(
  textureId: 1,
  tamanhoBuffer: const Size(1280, 960),
  rotacaoGraus: graus,
  espelhar: espelhar,
);

void main() {
  test('traseira em retrato (sensor 90°): gira um quarto e fica em pé', () {
    final p = _preview(90);
    expect(p.quartosDeVolta, 1);
    expect(p.tamanhoNaTela, const Size(960, 1280));
    expect(p.aspecto, closeTo(0.75, 1e-9));
  });

  test('modo óculos (paisagem): sem giro, imagem deitada', () {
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

  test('comRotacao mantém textura, tamanho e espelhamento', () {
    final p = _preview(90, espelhar: true).comRotacao(0);
    expect(p.textureId, 1);
    expect(p.tamanhoBuffer, const Size(1280, 960));
    expect(p.espelhar, isTrue);
    expect(p.quartosDeVolta, 0);
  });

  test('orientação da interface vira Surface.ROTATION_*', () {
    expect(CameraService.rotacaoTela(DeviceOrientation.portraitUp), 0);
    expect(CameraService.rotacaoTela(DeviceOrientation.landscapeLeft), 1);
    expect(CameraService.rotacaoTela(DeviceOrientation.portraitDown), 2);
    expect(CameraService.rotacaoTela(DeviceOrientation.landscapeRight), 3);
  });
}
