import 'dart:ui' show Offset;

import 'package:camera/camera.dart';
import 'package:flutter/services.dart' show DeviceOrientation;
import 'package:flutter_litert/flutter_litert.dart' show FrameThrottle;
import 'package:hand_detection/hand_detection.dart';

import '../models/hand_frame.dart';

/// Recebe frames da câmera e devolve os 21 pontos da mão em pixels.
///
/// Usa o `hand_detection` (modelos do MediaPipe em TFLite, num isolate).
/// Frames que chegam enquanto outro está sendo processado são descartados,
/// para a detecção não acumular atraso.
class HandLandmarkService {
  /// Lado maior da imagem entregue ao detector.
  static const int maxDim = 640;

  HandDetector? _detector;
  final FrameThrottle _throttle = FrameThrottle();

  /// Rotação usada no último frame (para a tela de debug e as notas técnicas).
  CameraFrameRotation? ultimaRotacao;

  /// `true` quando o detector usa o CompiledModel (GPU/NPU com fallback para
  /// CPU); `false` para o Interpreter padrão (CPU/XNNPACK).
  bool get usaGpu => _usaGpu;
  bool _usaGpu = false;

  /// Cria o detector. Se já existir um com outro motor, ele é trocado.
  Future<void> inicializar({bool usarGpu = false}) async {
    if (_detector != null && usarGpu == _usaGpu) return;
    await liberar();
    _usaGpu = usarGpu;
    _detector = await HandDetector.create(
      maxDetections: 1,
      // Segue a mão entre frames e só roda o detector de palma para achar
      // uma mão nova: mais rápido e com menos "piscadas" no vídeo.
      enableTracking: true,
      useCompiledModel: usarGpu,
    );
  }

  /// Processa um frame. Devolve `null` se o frame foi descartado (detector
  /// ocupado); caso contrário, um [HandFrame] com ou sem mão.
  Future<HandFrame?> processar(
    CameraImage imagem, {
    required int sensorOrientation,
    required bool isFrontal,
    DeviceOrientation orientacaoAparelho = DeviceOrientation.portraitUp,
  }) {
    final detector = _detector;
    if (detector == null) return Future.value(null);

    return _throttle.run(() async {
      final rotacao = rotationForFrame(
        width: imagem.width,
        height: imagem.height,
        sensorOrientation: sensorOrientation,
        isFrontCamera: isFrontal,
        deviceOrientation: orientacaoAparelho,
      );
      ultimaRotacao = rotacao;

      final tamanho = detectionSize(
        width: imagem.width,
        height: imagem.height,
        rotation: rotacao,
        maxDim: maxDim,
      );

      final maos = await detector.detectFromCameraImage(
        imagem,
        rotation: rotacao,
        maxDim: maxDim,
      );

      if (maos.isEmpty || !maos.first.hasLandmarks) {
        return HandFrame(pontos: null, tamanhoImagem: tamanho);
      }
      final mao = maos.first;
      return HandFrame(
        pontos: [for (final p in mao.landmarks) Offset(p.x, p.y)],
        tamanhoImagem: tamanho,
        score: mao.score,
      );
    });
  }

  /// Chamar ao trocar de câmera, para não reaproveitar a região da mão
  /// do frame anterior.
  Future<void> reiniciarRastreamento() async {
    _throttle.reset();
    await _detector?.resetTracking();
  }

  Future<void> liberar() async {
    final detector = _detector;
    _detector = null;
    _throttle.reset();
    await detector?.dispose();
  }
}
