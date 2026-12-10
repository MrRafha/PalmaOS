import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hand_detection/hand_detection.dart' show CameraFrameRotation;
import 'package:palmaos/models/quadro_camera.dart';

/// Mapa como o `PalmaCameraPlugin.kt` envia: YUV 420 de 4×2 com U e V
/// intercalados (pixelStride 2), como o Android costuma entregar.
Map<Object?, Object?> _mapa({int rotacao = 90}) => {
  'largura': 4,
  'altura': 2,
  'rotacao': rotacao,
  'tempoNs': 123,
  'planos': [
    {
      'bytes': Uint8List.fromList(List.filled(8, 100)),
      'bytesPorLinha': 4,
      'bytesPorPixel': 1,
    },
    {
      'bytes': Uint8List.fromList([128, 120, 128]),
      'bytesPorLinha': 4,
      'bytesPorPixel': 2,
    },
    {
      'bytes': Uint8List.fromList([120, 128, 120]),
      'bytesPorLinha': 4,
      'bytesPorPixel': 2,
    },
  ],
};

void main() {
  test('lê o mapa do canal', () {
    final q = QuadroCamera.doMapa(_mapa());
    expect(q.largura, 4);
    expect(q.altura, 2);
    expect(q.rotacaoGraus, 90);
    expect(q.tempoNs, 123);
    expect(q.planos, hasLength(3));
    expect(q.planos[1].bytesPorPixel, 2);
    expect(q.planos[0].bytesPorLinha, 4);
  });

  test('converte a rotação em graus para o hand_detection', () {
    CameraFrameRotation? r(int g) => QuadroCamera.doMapa(_mapa(rotacao: g)).rotacao;
    expect(r(0), isNull);
    expect(r(90), CameraFrameRotation.cw90);
    expect(r(180), CameraFrameRotation.cw180);
    expect(r(270), CameraFrameRotation.cw270);
  });

  test('tamanho girado troca largura e altura só em 90 e 270', () {
    expect(QuadroCamera.doMapa(_mapa(rotacao: 90)).tamanhoGirado, (2, 4));
    expect(QuadroCamera.doMapa(_mapa(rotacao: 270)).tamanhoGirado, (2, 4));
    expect(QuadroCamera.doMapa(_mapa(rotacao: 0)).tamanhoGirado, (4, 2));
    expect(QuadroCamera.doMapa(_mapa(rotacao: 180)).tamanhoGirado, (4, 2));
  });

  test('gera o frame de detecção com a rotação', () {
    final frame = QuadroCamera.doMapa(_mapa()).paraFrameDeteccao();
    expect(frame, isNotNull);
    expect(frame!.width, 4);
    expect(frame.rotation, CameraFrameRotation.cw90);
  });
}
