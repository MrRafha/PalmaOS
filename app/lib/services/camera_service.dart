import 'package:camera/camera.dart';
import 'package:flutter/services.dart' show DeviceOrientation;

/// Cuida da câmera: inicializa, troca frontal/traseira e entrega o stream de
/// frames.
class CameraService {
  List<CameraDescription> _cameras = const [];
  CameraController? _controller;
  /// Traseira por padrão: o PalmaOS é feito para os óculos (VR Box), em que
  /// só a câmera traseira vê a mão. A frontal fica para depurar.
  CameraLensDirection _direcao = CameraLensDirection.back;

  /// Orientação da interface: retrato (modo suporte) ou paisagem (óculos).
  DeviceOrientation _orientacao = DeviceOrientation.portraitUp;
  DeviceOrientation get orientacao => _orientacao;

  bool get isTraseira => !isFrontal;

  CameraController? get controller => _controller;

  bool get isFrontal =>
      _controller?.description.lensDirection == CameraLensDirection.front;

  int get sensorOrientation => _controller?.description.sensorOrientation ?? 0;

  bool get temDuasCameras =>
      _cameras.any((c) => c.lensDirection == CameraLensDirection.front) &&
      _cameras.any((c) => c.lensDirection == CameraLensDirection.back);

  /// Abre a câmera na direção pedida; sem direção, reabre a última usada
  /// (traseira na primeira vez).
  Future<void> inicializar({CameraLensDirection? direcao}) async {
    await liberar();
    _direcao = direcao ?? _direcao;
    if (_cameras.isEmpty) _cameras = await availableCameras();
    if (_cameras.isEmpty) {
      throw CameraException('SemCamera', 'Nenhuma câmera encontrada.');
    }
    final descricao = _cameras.firstWhere(
      (c) => c.lensDirection == _direcao,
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
    // Retrato no modo suporte, paisagem no modo óculos.
    await controller.lockCaptureOrientation(_orientacao);
    _controller = controller;
  }

  Future<void> iniciarStream(void Function(CameraImage) aoReceberFrame) async {
    final controller = _controller;
    if (controller == null || controller.value.isStreamingImages) return;
    await controller.startImageStream(aoReceberFrame);
  }

  /// Tira uma foto sem parar o rastreamento. Se o aparelho não deixar
  /// fotografar com o stream ligado, pausa o stream só durante a foto.
  Future<XFile> tirarFoto(void Function(CameraImage) aoReceberFrame) async {
    final controller = _controller;
    if (controller == null) {
      throw CameraException('SemCamera', 'A câmera não está aberta.');
    }
    try {
      return await controller.takePicture();
    } on CameraException {
      if (!controller.value.isStreamingImages) rethrow;
      await controller.stopImageStream();
      try {
        return await controller.takePicture();
      } finally {
        await controller.startImageStream(aoReceberFrame);
      }
    }
  }

  /// Troca a orientação travada da captura (ao entrar/sair do modo óculos).
  Future<void> travarOrientacao(DeviceOrientation orientacao) async {
    _orientacao = orientacao;
    await _controller?.lockCaptureOrientation(orientacao);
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
