import 'dart:typed_data';
import 'dart:ui' as ui;
import 'dart:ui' show Offset, Size;

import 'package:camera/camera.dart';
import 'package:flutter/services.dart' show DeviceOrientation;
import 'package:flutter_litert/flutter_litert.dart' show FrameThrottle;
import 'package:hand_detection/hand_detection.dart';

import '../models/hand_frame.dart';
import '../models/quadro_camera.dart';
import 'medidor_desempenho.dart';

/// Recebe frames da câmera e devolve os 21 pontos da mão em pixels.
///
/// Usa o `hand_detection` (modelos do MediaPipe em TFLite, num isolate).
/// Frames que chegam enquanto outro está sendo processado são descartados,
/// para a detecção não acumular atraso.
class HandLandmarkService {
  /// [rastrear]: segue a mão entre frames (vídeo). Desligar para fotos
  /// independentes (Laboratório), senão a região de uma foto é reaproveitada
  /// na seguinte.
  HandLandmarkService({this.rastrear = true, this.medidor});

  final bool rastrear;

  /// Recebe o tempo de preparar e de detectar cada frame (Etapa 8b).
  MedidorDesempenho? medidor;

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
      // Com rastreamento, segue a mão entre frames e só roda o detector de
      // palma para achar uma mão nova: mais rápido e com menos "piscadas".
      enableTracking: rastrear,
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

      // Igual ao `detectFromCameraImage`, separado em duas partes para
      // medir a preparação (thread da interface) e a detecção (isolate).
      final relogio = Stopwatch()..start();
      final quadro = prepareCameraFrameFromImage(imagem, rotation: rotacao);
      medidor?.tempo(EtapaPipeline.preparar, relogio.elapsed);
      if (quadro == null) return HandFrame(pontos: null, tamanhoImagem: tamanho);
      relogio.reset();
      final maos = await detector.detectFromCameraFrame(quadro, maxDim: maxDim);
      medidor?.tempo(EtapaPipeline.detectar, relogio.elapsed);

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

  /// Processa um frame da câmera nativa (Etapa 8b). Não descarta frames:
  /// quem chama só pede o próximo quando este termina.
  Future<HandFrame?> processarQuadro(QuadroCamera q) async {
    final detector = _detector;
    if (detector == null) return null;
    ultimaRotacao = q.rotacao;
    final (largura, altura) = q.tamanhoGirado;
    final tamanho = detectionSize(
      width: largura,
      height: altura,
      rotation: null, // já girado
      maxDim: maxDim,
    );

    final relogio = Stopwatch()..start();
    final frame = q.paraFrameDeteccao();
    medidor?.tempo(EtapaPipeline.preparar, relogio.elapsed);
    if (frame == null) return HandFrame(pontos: null, tamanhoImagem: tamanho);
    relogio.reset();
    final maos = await detector.detectFromCameraFrame(frame, maxDim: maxDim);
    medidor?.tempo(EtapaPipeline.detectar, relogio.elapsed);

    if (maos.isEmpty || !maos.first.hasLandmarks) {
      return HandFrame(pontos: null, tamanhoImagem: tamanho);
    }
    final mao = maos.first;
    return HandFrame(
      pontos: [for (final p in mao.landmarks) Offset(p.x, p.y)],
      tamanhoImagem: tamanho,
      score: mao.score,
    );
  }

  /// Detecta a mão numa foto (JPEG/PNG). Os pontos vêm em pixels da imagem
  /// original; [HandFrame.tamanhoImagem] é o tamanho dela.
  Future<HandFrame> detectarFoto(Uint8List bytes) async {
    await inicializar(usarGpu: _usaGpu);
    final tamanho = await _tamanhoDaImagem(bytes);
    final maos = await _detector!.detect(bytes);
    if (maos.isEmpty || !maos.first.hasLandmarks) {
      return HandFrame(pontos: null, tamanhoImagem: tamanho);
    }
    final mao = maos.first;
    return HandFrame(
      pontos: [for (final p in mao.landmarks) Offset(p.x, p.y)],
      tamanhoImagem: tamanho,
      score: mao.score,
    );
  }

  static Future<Size> _tamanhoDaImagem(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    try {
      final quadro = await codec.getNextFrame();
      final img = quadro.image;
      final tamanho = Size(img.width.toDouble(), img.height.toDouble());
      img.dispose();
      return tamanho;
    } finally {
      codec.dispose();
    }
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
