/// Tempos e limiares dos gestos. **Todos** ficam aqui (regra do projeto),
/// para serem ajustados depois dos testes com usuários (etapa 9).
///
/// Posições e distâncias são normalizadas: 1,0 = largura (ou altura) da
/// imagem da câmera, ou da tela, no caso do cursor.
abstract final class GestureConfig {
  // ---------- pose ----------

  /// Confiança mínima do classificador para a pose valer. Frames abaixo
  /// disso são ignorados.
  ///
  /// 0,7 no treino 1 (docs/resultados.md): descarta ~5% dos frames e a
  /// acurácia nos aceitos sobe de 0,942 para 0,967.
  static const double limiarConfianca = 0.7;

  /// Frames seguidos com a mesma pose para ela valer (suavização).
  static const int framesParaEstabilizar = 3;

  // ---------- comandos ----------

  /// apontar → pinça → apontar mais curto que isto é um clique; pinça mais
  /// longa vira arrasto.
  ///
  /// 02/12: 600 → 800 ms. A 13 fps a suavização (3 frames) já consome
  /// ~230 ms de cada transição e o clique ficava difícil.
  static const Duration cliqueMaximo = Duration(milliseconds: 800);

  /// Mão aberta parada por este tempo → voltar.
  static const Duration abertaParadaVoltar = Duration(milliseconds: 1000);

  /// Raio em que a mão aberta ainda conta como "parada".
  static const double raioParada = 0.05;

  /// Punho mantido por este tempo → início.
  static const Duration punhoInicio = Duration(milliseconds: 1500);

  /// Velocidade mínima do pulso para o deslize (larguras de imagem por
  /// segundo).
  static const double deslizeVelocidadeMinima = 1.2;

  /// Deslocamento mínimo do pulso no deslize, para tremidas rápidas não
  /// contarem.
  static const double deslizeDistanciaMinima = 0.15;

  /// Janela usada para medir a velocidade do deslize.
  static const Duration deslizeJanela = Duration(milliseconds: 300);

  /// Depois de um comando, novos comandos são ignorados por este tempo.
  static const Duration intervaloEntreComandos = Duration(milliseconds: 400);

  // ---------- cursor ----------

  /// Fração central da imagem mapeada para a tela inteira.
  static const double areaAtivaCursor = 0.6;

  /// Peso do frame novo na média móvel exponencial do cursor.
  static const double emaCursor = 0.35;

  /// O cursor fica congelado por este tempo quando a pinça começa, para o
  /// clique não sair no lugar errado.
  static const Duration congelarCursorNaPinca = Duration(milliseconds: 150);
}
