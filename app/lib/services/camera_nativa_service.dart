import 'dart:ui' show Size;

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
    fpsMin: m['fpsMin']! as int,
    fpsMax: m['fpsMax']! as int,
  );

  final int textureId;

  /// Tamanho do buffer do preview, sem girar (paisagem no sensor).
  final Size tamanhoPreview;
  final Size tamanhoAnalise;

  /// Graus (horário) para o preview ficar de pé na orientação atual.
  final int rotacaoSensor;

  /// `true` quando a textura do Flutter já aplica a rotação sozinha.
  final bool texturaGira;

  /// Faixa de fps pedida à exposição automática.
  final int fpsMin;
  final int fpsMax;
}

/// Fala com o `PalmaCameraPlugin.kt` (canal "palmaos/camera_nativa").
class CameraNativaService {
  CameraNativaService({MethodChannel? canal})
    : _canal = canal ?? const MethodChannel('palmaos/camera_nativa');

  final MethodChannel _canal;

  Future<InfoCameraNativa> abrir({
    int larguraPreview = 1280,
    int larguraAnalise = 320,
  }) async {
    final m = await _canal.invokeMapMethod<Object?, Object?>('abrir', {
      'larguraPreview': larguraPreview,
      'larguraAnalise': larguraAnalise,
    });
    return InfoCameraNativa.doMapa(m!);
  }

  /// Espera o próximo frame da análise. `null` quando a câmera fechou.
  Future<QuadroCamera?> proximo() async {
    final m = await _canal.invokeMapMethod<Object?, Object?>('proximo');
    return m == null ? null : QuadroCamera.doMapa(m);
  }

  /// fps com que a câmera está entregando frames à análise (medido no Kotlin).
  Future<double> fpsAnalise() async {
    final m = await _canal.invokeMapMethod<Object?, Object?>('estatisticas');
    return (m?['fpsAnalise'] as num?)?.toDouble() ?? 0;
  }

  Future<void> fechar() => _canal.invokeMethod<void>('fechar');
}
