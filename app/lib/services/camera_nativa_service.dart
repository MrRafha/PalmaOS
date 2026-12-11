import 'package:flutter/services.dart';

import '../models/quadro_camera.dart';

/// O que o Kotlin devolve ao abrir a câmera nativa.
class InfoCameraNativa {
  const InfoCameraNativa({
    required this.textureId,
    required this.tamanhoPreview,
    required this.tamanhoAnalise,
    required this.rotacaoSensor,
    required this.texturaGira,
    required this.rotacaoPreview,
    required this.frontal,
    required this.temFrontal,
    required this.temTraseira,
    required this.fotoDisponivel,
    required this.fpsMin,
    required this.fpsMax,
  });

  factory InfoCameraNativa.doMapa(Map<Object?, Object?> m) => InfoCameraNativa(
    textureId: m['textureId']! as int,
    tamanhoPreview: Size(
      (m['larguraPreview']! as int).toDouble(),
      (m['alturaPreview']! as int).toDouble(),
    ),
    tamanhoAnalise: Size(
      (m['larguraAnalise']! as int).toDouble(),
      (m['alturaAnalise']! as int).toDouble(),
    ),
    rotacaoSensor: m['rotacaoSensor']! as int,
    texturaGira: m['texturaGira']! as bool,
    rotacaoPreview: m['rotacaoPreview']! as int,
    frontal: m['frontal']! as bool,
    temFrontal: m['temFrontal']! as bool,
    temTraseira: m['temTraseira']! as bool,
    fotoDisponivel: m['fotoDisponivel']! as bool,
    fpsMin: m['fpsMin']! as int,
    fpsMax: m['fpsMax']! as int,
  );

  final int textureId;

  /// Tamanho do buffer do preview, sem girar (paisagem no sensor).
  final Size tamanhoPreview;
  final Size tamanhoAnalise;

  /// Orientação do sensor em relação ao aparelho em pé, em graus.
  final int rotacaoSensor;

  /// `true` quando a textura do Flutter já aplica a rotação do sensor.
  final bool texturaGira;

  /// Graus (horário) para girar a textura e ela ficar de pé na tela.
  final int rotacaoPreview;

  final bool frontal;
  final bool temFrontal;
  final bool temTraseira;

  /// `false` se o aparelho não aceitou foto junto com preview e análise.
  final bool fotoDisponivel;

  /// Faixa de fps pedida à exposição automática.
  final int fpsMin;
  final int fpsMax;
}

/// Fala com o `PalmaCameraPlugin.kt` (canal "palmaos/camera_nativa").
///
/// `rotacaoTela` segue o `Surface.ROTATION_*` do Android: 0 = retrato,
/// 1 = paisagem com o topo à esquerda, 2 = retrato invertido, 3 = paisagem
/// com o topo à direita.
class CameraNativaService {
  CameraNativaService({MethodChannel? canal})
    : _canal = canal ?? const MethodChannel('palmaos/camera_nativa');

  final MethodChannel _canal;

  Future<InfoCameraNativa> abrir({
    bool frontal = false,
    int rotacaoTela = 0,
    int larguraPreview = 1280,
    int larguraAnalise = 320,
  }) async {
    final m = await _canal.invokeMapMethod<Object?, Object?>('abrir', {
      'frontal': frontal,
      'rotacaoTela': rotacaoTela,
      'larguraPreview': larguraPreview,
      'larguraAnalise': larguraAnalise,
    });
    return InfoCameraNativa.doMapa(m!);
  }

  /// Muda a rotação da interface sem reabrir a câmera. Devolve a nova
  /// rotação do preview, em graus.
  Future<int> orientar(int rotacaoTela) async =>
      await _canal.invokeMethod<int>('orientar', {
        'rotacaoTela': rotacaoTela,
      }) ??
      0;

  /// Espera o próximo frame da análise. `null` quando a câmera fechou.
  Future<QuadroCamera?> proximo() async {
    final m = await _canal.invokeMapMethod<Object?, Object?>('proximo');
    return m == null ? null : QuadroCamera.doMapa(m);
  }

  /// Tira uma foto em resolução alta e devolve o caminho do JPEG.
  Future<String> tirarFoto() async =>
      (await _canal.invokeMethod<String>('tirarFoto'))!;

  /// fps com que a câmera está entregando frames à análise (medido no Kotlin).
  Future<double> fpsAnalise() async {
    final m = await _canal.invokeMapMethod<Object?, Object?>('estatisticas');
    return (m?['fpsAnalise'] as num?)?.toDouble() ?? 0;
  }

  Future<void> fechar() => _canal.invokeMethod<void>('fechar');
}
