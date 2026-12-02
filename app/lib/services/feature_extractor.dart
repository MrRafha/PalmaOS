import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Offset;

/// Converte os 21 pontos da mão (em pixels) nas 42 features do classificador.
///
/// Reproduz **exatamente** `features_from_points` do notebook
/// (`notebook/PalmaOS_Training.ipynb`):
///
/// 1. subtrai o ponto 0 (pulso);
/// 2. divide por `|p9 - p0|` (+1e-6);
/// 3. gira para que o vetor 0 → 9 aponte para (0, -1), "para cima";
/// 4. achata em `[x0, y0, x1, y1, ...]`.
///
/// A normalização estatística (média/desvio) está dentro do `.tflite`.
/// Qualquer mudança aqui precisa ser feita também no notebook, e o teste com
/// `test/fixtures/test_vectors.json` precisa continuar passando.
class FeatureExtractor {
  const FeatureExtractor();

  static const int numPontos = 21;
  static const int numFeatures = numPontos * 2;

  /// Ponto usado como referência de escala e direção (base do dedo médio).
  static const int _referencia = 9;

  Float32List extrair(List<Offset> pontos) {
    if (pontos.length != numPontos) {
      throw ArgumentError.value(
        pontos.length,
        'pontos',
        'esperados $numPontos pontos da mão',
      );
    }

    final pulso = pontos[0];
    final refX = pontos[_referencia].dx - pulso.dx;
    final refY = pontos[_referencia].dy - pulso.dy;
    final escala = math.sqrt(refX * refX + refY * refY) + 1e-6;

    // Ângulo entre 0→9 e (0, -1); igual a np.arctan2(ref[0], -ref[1]).
    final angulo = math.atan2(refX, -refY);
    final c = math.cos(angulo);
    final s = math.sin(angulo);

    final saida = Float32List(numFeatures);
    for (var i = 0; i < numPontos; i++) {
      final x = (pontos[i].dx - pulso.dx) / escala;
      final y = (pontos[i].dy - pulso.dy) / escala;
      // Q @ R.T com R = [[c, s], [-s, c]].
      saida[2 * i] = (c * x + s * y);
      saida[2 * i + 1] = (-s * x + c * y);
    }
    return saida;
  }
}
