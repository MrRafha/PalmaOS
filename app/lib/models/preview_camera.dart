import 'dart:ui' show Size;

/// O que a tela precisa para desenhar a imagem da câmera nativa: a textura,
/// o tamanho do buffer e quanto girar para ficar como o usuário vê.
class PreviewCamera {
  const PreviewCamera({
    required this.textureId,
    required this.tamanhoBuffer,
    required this.rotacaoGraus,
  });

  final int textureId;

  /// Tamanho do buffer como sai do sensor, antes de girar.
  final Size tamanhoBuffer;

  /// Giro horário (múltiplo de 90) para a imagem ficar de pé.
  final int rotacaoGraus;

  /// Quartos de volta (0 a 3) para o `RotatedBox`.
  int get quartosDeVolta => (rotacaoGraus ~/ 90) % 4;

  /// Tamanho da imagem já girada, como aparece na tela.
  Size get tamanhoNaTela => quartosDeVolta.isOdd
      ? Size(tamanhoBuffer.height, tamanhoBuffer.width)
      : tamanhoBuffer;

  /// Largura / altura da imagem na tela.
  double get aspecto => tamanhoNaTela.width / tamanhoNaTela.height;
}
