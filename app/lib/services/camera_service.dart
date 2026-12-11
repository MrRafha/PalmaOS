import 'package:flutter/services.dart'
    show DeviceOrientation, PlatformException;
import 'package:permission_handler/permission_handler.dart';

import '../models/preview_camera.dart';
import '../models/quadro_camera.dart';
import 'camera_nativa_service.dart';

/// Cuida da câmera do app (CameraX, via [CameraNativaService]): abre, troca
/// frontal/traseira, acompanha a orientação da interface, entrega os frames
/// da análise e tira fotos.
class CameraService {
  CameraService({CameraNativaService? nativa})
    : _nativa = nativa ?? CameraNativaService();

  final CameraNativaService _nativa;

  InfoCameraNativa? _info;
  PreviewCamera? _preview;

  /// Traseira por padrão: o PalmaOS é feito para os óculos (VR Box), em que
  /// só a câmera traseira vê a mão. A frontal fica para depurar.
  bool _querFrontal = false;

  /// Orientação da interface: retrato (modo suporte) ou paisagem (óculos).
  DeviceOrientation _orientacao = DeviceOrientation.portraitUp;
  DeviceOrientation get orientacao => _orientacao;

  /// `null` enquanto a câmera está fechada.
  PreviewCamera? get preview => _preview;
  InfoCameraNativa? get info => _info;
  bool get aberta => _info != null;

  bool get isFrontal => _info?.frontal ?? false;
  bool get isTraseira => !isFrontal;
  int get sensorOrientation => _info?.rotacaoSensor ?? 0;
  bool get temDuasCameras =>
      (_info?.temFrontal ?? false) && (_info?.temTraseira ?? false);
  bool get fotoDisponivel => _info?.fotoDisponivel ?? false;

  /// Abre a câmera do lado pedido; sem lado, reabre a última usada.
  Future<void> inicializar({bool? frontal}) async {
    _querFrontal = frontal ?? _querFrontal;
    _info = null;
    _preview = null;
    // O CameraX não pede a permissão sozinho (o plugin `camera` pedia).
    if (!await Permission.camera.request().isGranted) {
      throw PlatformException(
        code: 'permission',
        message: 'Permissão da câmera negada',
      );
    }
    final info = await _nativa.abrir(
      frontal: _querFrontal,
      rotacaoTela: rotacaoTela(_orientacao),
    );
    _info = info;
    _preview = PreviewCamera(
      textureId: info.textureId,
      tamanhoBuffer: info.tamanhoPreview,
      rotacaoGraus: info.rotacaoPreview,
      espelhar: info.frontal,
    );
  }

  /// Próximo frame da análise; `null` quando a câmera fechou.
  Future<QuadroCamera?> proximo() => _nativa.proximo();

  /// Tira uma foto em resolução alta (sem parar a análise) e devolve o
  /// caminho do JPEG.
  Future<String> tirarFoto() => _nativa.tirarFoto();

  /// Troca a orientação da interface (ao entrar/sair do modo óculos).
  Future<void> travarOrientacao(DeviceOrientation orientacao) async {
    _orientacao = orientacao;
    if (!aberta) return;
    final graus = await _nativa.orientar(rotacaoTela(orientacao));
    _preview = _preview?.comRotacao(graus);
  }

  /// Fecha a câmera atual e abre a do outro lado.
  Future<void> trocarCamera() => inicializar(frontal: !isFrontal);

  Future<double> fpsAnalise() => _nativa.fpsAnalise();

  Future<void> liberar() async {
    if (_info == null) return;
    _info = null;
    _preview = null;
    await _nativa.fechar();
  }

  /// `Surface.ROTATION_*` do Android para cada orientação da interface.
  static int rotacaoTela(DeviceOrientation o) => switch (o) {
    DeviceOrientation.portraitUp => 0,
    DeviceOrientation.landscapeLeft => 1,
    DeviceOrientation.portraitDown => 2,
    DeviceOrientation.landscapeRight => 3,
  };
}
