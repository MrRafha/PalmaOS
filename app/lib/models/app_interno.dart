/// Apps internos do PalmaOS, na ordem em que aparecem na tela inicial.
enum AppInterno {
  galeria('Galeria'),
  camera('Câmera'),
  oculos('Modo óculos'),
  sobre('Gestos'),
  laboratorio('Laboratório'),
  coleta('Coleta de dados'),
  pontos('Pontos da mão'),
  cameraNativa('Câmera nativa');

  const AppInterno(this.rotulo);
  final String rotulo;

  /// Apps em que o usuário faz poses de propósito (gravar amostras, testar
  /// o modelo): o shell ignora os comandos de gesto, senão a mão aberta
  /// fecharia o app no meio da coleta. Sai pelo botão voltar do Android.
  bool get pausaGestos =>
      this == AppInterno.coleta ||
      this == AppInterno.pontos ||
      this == AppInterno.cameraNativa;

  /// Apps que já mostram a câmera; neles o shell esconde a miniatura.
  bool get mostraCamera =>
      this == AppInterno.camera ||
      this == AppInterno.coleta ||
      this == AppInterno.pontos ||
      this == AppInterno.cameraNativa;
}

/// Modo de exibição do shell. O modo óculos chega na etapa 8.
enum ModoShell { suporte, oculos }
