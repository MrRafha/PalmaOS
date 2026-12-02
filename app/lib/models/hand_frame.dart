import 'dart:ui' show Offset, Size;

import '../services/pose_classifier.dart' show ResultadoPose;

/// Resultado do processamento de um frame (ou de uma foto).
///
/// [pontos] tem os 21 pontos da mão em pixels da imagem que chegou ao
/// detector (já girada e reduzida), ou é `null` quando nenhuma mão foi
/// encontrada. [tamanhoImagem] é o tamanho dessa imagem, usado para mapear
/// os pontos sobre o preview. [pose] é o resultado do classificador, quando
/// há mão e o modelo está carregado.
class HandFrame {
  const HandFrame({
    required this.pontos,
    required this.tamanhoImagem,
    this.score = 0,
    this.pose,
  });

  final List<Offset>? pontos;
  final Size tamanhoImagem;

  /// Confiança do detector de pontos (0 a 1).
  final double score;

  final ResultadoPose? pose;

  bool get temMao => pontos != null;

  HandFrame comPose(ResultadoPose? pose) => HandFrame(
    pontos: pontos,
    tamanhoImagem: tamanhoImagem,
    score: score,
    pose: pose,
  );
}
