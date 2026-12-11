import 'dart:ui' show Size;

/// O que a tela precisa para desenhar a imagem da câmera nativa: a textura,
/// o tamanho do buffer e como girar e espelhar para ficar como o usuário vê.
class PreviewCamera {
  const PreviewCamera({
    required this.textureId,
    required this.tamanhoBuffer,
    required this.rotacaoGraus,
    required this.espelhar,
  });

  final int textureId;

  /// Tamanho do buffer como sai do sensor, antes de girar.
  final Size tamanhoBuffer;

  /// Giro horário (múltiplo de 90) para a imagem ficar de pé.
  final int rotacaoGraus;

  /// Câmera frontal: a imagem é espelhada, como um espelho. Os pontos da
  /// mão vêm da análise, que não é espelhada, então também são espelhados
  /// ao desenhar.
  final bool espelhar;

  /// Quartos de volta (0 a 3) para o `RotatedBox`.
  int get quartosDeVolta => (rotacaoGraus ~/ 90) % 4;

  /// Tamanho da imagem já girada, como aparece na tela.
  Size get tamanhoNaTela => quartosDeVolta.isOdd
      ? Size(tamanhoBuffer.height, tamanhoBuffer.width)
      : tamanhoBuffer;

  /// Largura / altura da imagem na tela.
  double get aspecto => tamanhoNaTela.width / tamanhoNaTela.height;

  PreviewCamera comRotacao(int graus) => PreviewCamera(
    textureId: textureId,
    tamanhoBuffer: tamanhoBuffer,
    rotacaoGraus: graus,
    espelhar: espelhar,
  );
}
