import 'package:flutter/services.dart' show PlatformException;
import 'package:permission_handler/permission_handler.dart';

import '../models/preview_camera.dart';
import '../models/quadro_camera.dart';
import 'camera_nativa_service.dart';

/// Cuida da câmera do app (CameraX, via [CameraNativaService]): abre a
/// traseira, entrega os frames da análise e tira fotos. O app é sempre na
/// horizontal, então a rotação é fixa.
class CameraService {
  CameraService({CameraNativaService? nativa})
    : _nativa = nativa ?? CameraNativaService();

  final CameraNativaService _nativa;

  InfoCameraNativa? _info;
  PreviewCamera? _preview;

  /// `null` enquanto a câmera está fechada.
  PreviewCamera? get preview => _preview;
  InfoCameraNativa? get info => _info;
  bool get aberta => _info != null;

  int get sensorOrientation => _info?.rotacaoSensor ?? 0;
  bool get fotoDisponivel => _info?.fotoDisponivel ?? false;

  Future<void> inicializar() async {
    _info = null;
    _preview = null;
    // O CameraX não pede a permissão sozinho (o plugin `camera` pedia).
    if (!await Permission.camera.request().isGranted) {
      throw PlatformException(
        code: 'permission',
        message: 'Permissão da câmera negada',
      );
    }
    final info = await _nativa.abrir();
    _info = info;
    _preview = PreviewCamera(
      textureId: info.textureId,
      tamanhoBuffer: info.tamanhoPreview,
      rotacaoGraus: info.rotacaoPreview,
    );
  }

  /// Próximo frame da análise; `null` quando a câmera fechou.
  Future<QuadroCamera?> proximo() => _nativa.proximo();

  /// Tira uma foto em resolução alta (sem parar a análise) e devolve o
  /// caminho do JPEG.
  Future<String> tirarFoto() => _nativa.tirarFoto();

  Future<double> fpsAnalise() => _nativa.fpsAnalise();

  Future<void> liberar() async {
    if (_info == null) return;
    _info = null;
    _preview = null;
    await _nativa.fechar();
  }
}
