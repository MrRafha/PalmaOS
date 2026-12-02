import 'package:camera/camera.dart';
import 'package:flutter/services.dart' show DeviceOrientation;

/// Cuida da câmera: inicializa, troca frontal/traseira e entrega o stream de
/// frames.
class CameraService {
  List<CameraDescription> _cameras = const [];
  CameraController? _controller;

  CameraController? get controller => _controller;

  bool get isFrontal =>
      _controller?.description.lensDirection == CameraLensDirection.front;

  int get sensorOrientation => _controller?.description.sensorOrientation ?? 0;

  bool get temDuasCameras =>
      _cameras.any((c) => c.lensDirection == CameraLensDirection.front) &&
      _cameras.any((c) => c.lensDirection == CameraLensDirection.back);

  /// Abre a câmera na direção pedida (frontal por padrão).
  Future<void> inicializar({
    CameraLensDirection direcao = CameraLensDirection.front,
  }) async {
    await liberar();
    if (_cameras.isEmpty) _cameras = await availableCameras();
    if (_cameras.isEmpty) {
      throw CameraException('SemCamera', 'Nenhuma câmera encontrada.');
    }
    final descricao = _cameras.firstWhere(
      (c) => c.lensDirection == direcao,
      orElse: () => _cameras.first,
    );

    final controller = CameraController(
      descricao,
      // 320×240 no Android. Os modelos usam entradas de 192–224 px, então
      // uma imagem maior só encarece a conversão YUV e a cópia para o
      // isolate (medido no M32: medium = 7 fps na CPU).
      ResolutionPreset.low,
      enableAudio: false,
      // Evita que o Android caia para JPEG no stream.
      imageFormatGroup: ImageFormatGroup.yuv420,
    );
    await controller.initialize();
    // O app fica em retrato por enquanto (o modo óculos trata paisagem).
    await controller.lockCaptureOrientation(DeviceOrientation.portraitUp);
    _controller = controller;
  }

  Future<void> iniciarStream(void Function(CameraImage) aoReceberFrame) async {
    final controller = _controller;
    if (controller == null || controller.value.isStreamingImages) return;
    await controller.startImageStream(aoReceberFrame);
  }

  /// Fecha a câmera atual e abre a do outro lado.
  Future<void> trocarCamera() async {
    final novaDirecao = isFrontal
        ? CameraLensDirection.back
        : CameraLensDirection.front;
    await liberar();
    await inicializar(direcao: novaDirecao);
  }

  Future<void> liberar() async {
    final controller = _controller;
    _controller = null;
    if (controller == null) return;
    if (controller.value.isStreamingImages) {
      await controller.stopImageStream();
    }
    await controller.dispose();
  }
}
