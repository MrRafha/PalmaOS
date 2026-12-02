import 'dart:ui' show Offset, Size;

/// Resultado da detecção de pontos da mão em um frame.
///
/// [pontos] tem os 21 pontos da mão em pixels da imagem que chegou ao
/// detector (já girada e reduzida), ou é `null` quando nenhuma mão foi
/// encontrada. [tamanhoImagem] é o tamanho dessa imagem, usado para mapear
/// os pontos sobre o preview.
///
/// Nas próximas etapas este modelo ganha a pose e a confiança do classificador.
class HandFrame {
  const HandFrame({
    required this.pontos,
    required this.tamanhoImagem,
    this.score = 0,
  });

  final List<Offset>? pontos;
  final Size tamanhoImagem;

  /// Confiança do detector de pontos (0 a 1).
  final double score;

  bool get temMao => pontos != null;
}
