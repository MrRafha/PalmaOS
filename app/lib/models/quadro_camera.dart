import 'dart:typed_data';

import 'package:hand_detection/hand_detection.dart'
    show CameraFrame, CameraFrameRotation, CameraPlane, prepareCameraFrame;

/// Um plano YUV de um [QuadroCamera].
typedef PlanoQuadro = ({Uint8List bytes, int bytesPorLinha, int bytesPorPixel});

/// Frame da análise da câmera nativa (Etapa 8b), como chega do Kotlin pelo
/// canal "palmaos/camera_nativa": YUV 420 em planos, sem girar.
class QuadroCamera {
  const QuadroCamera({
    required this.largura,
    required this.altura,
    required this.rotacaoGraus,
    required this.planos,
    this.tempoNs = 0,
  });

  /// Lê o mapa enviado pelo `PalmaCameraPlugin.kt`.
  factory QuadroCamera.doMapa(Map<Object?, Object?> mapa) {
    final planos = (mapa['planos']! as List<Object?>).map((p) {
      final m = p! as Map<Object?, Object?>;
      return (
        bytes: m['bytes']! as Uint8List,
        bytesPorLinha: m['bytesPorLinha']! as int,
        bytesPorPixel: m['bytesPorPixel']! as int,
      );
    }).toList();
    return QuadroCamera(
      largura: mapa['largura']! as int,
      altura: mapa['altura']! as int,
      rotacaoGraus: mapa['rotacao']! as int,
      planos: planos,
      tempoNs: (mapa['tempoNs'] as int?) ?? 0,
    );
  }

  final int largura;
  final int altura;

  /// Quanto girar no sentido horário para ficar de pé (do `ImageInfo`).
  final int rotacaoGraus;

  final List<PlanoQuadro> planos;

  /// Momento da captura (relógio do sensor), em nanossegundos.
  final int tempoNs;

  /// Rotação no formato do `hand_detection`; `null` quando não precisa girar.
  CameraFrameRotation? get rotacao => switch (rotacaoGraus % 360) {
    90 => CameraFrameRotation.cw90,
    180 => CameraFrameRotation.cw180,
    270 => CameraFrameRotation.cw270,
    _ => null,
  };

  /// Largura e altura depois de girar.
  (int, int) get tamanhoGirado =>
      rotacaoGraus % 180 == 0 ? (largura, altura) : (altura, largura);

  /// Converte para o frame que o `HandDetector` aceita, ou `null` se os
  /// planos não tiverem um formato conhecido.
  CameraFrame? paraFrameDeteccao() => prepareCameraFrame(
    width: largura,
    height: altura,
    planes: <CameraPlane>[
      for (final p in planos)
        (
          bytes: p.bytes,
          rowStride: p.bytesPorLinha,
          pixelStride: p.bytesPorPixel,
        ),
    ],
    rotation: rotacao,
  );
}
