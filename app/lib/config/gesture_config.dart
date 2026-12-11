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

  /// Frames seguidos para apontar e pinça valerem (as poses do clique).
  ///
  /// 11/12: 3 → 2. No teste do Treino 4 ~9 tentativas de clique se
  /// perderam porque a pinça aparecia confiante em 2 frames seguidos e
  /// depois oscilava; a 13 fps cada frame a menos tira ~75 ms do clique.
  static const int framesParaEstabilizarClique = 2;

  // ---------- detector de mão (hand_detection) ----------

  /// Confiança mínima do detector de palma para achar uma mão **nova**.
  /// Com o rastreamento ligado, uma mão já achada é seguida sem passar por
  /// este limiar.
  ///
  /// 11/12: 0,5 (padrão) → 0,7. No teste do Treino 4, 25 das 55 aparições
  /// de mão duraram menos de 400 ms (objetos do fundo vistos como mão).
  static const double detectorConfiancaPalma = 0.7;

  /// Tamanho mínimo da mão (pulso → base do dedo médio, em larguras da
  /// imagem) para ela valer. Mãos menores estão longe: são de outra pessoa
  /// na frente da câmera, não do usuário. Com a mão a ~50 cm da câmera o
  /// tamanho fica em ~0,14; a 1 m, ~0,07; a 2 m, ~0,035.
  ///
  /// 11/12: criado depois do teste no IFPI, em que a palma aberta de um
  /// amigo na frente da câmera tirou a mão do usuário.
  static const double tamanhoMinimoMao = 0.07;

  /// Confiança mínima dos pontos para manter a mão. Fica no padrão: subir
  /// faz a mão sumir na pinça, quando os dedos se escondem.
  static const double detectorConfiancaPontos = 0.5;

  // ---------- comandos ----------

  /// apontar → pinça → apontar mais curto que isto é um clique; pinça mais
  /// longa vira arrasto.
  ///
  /// 02/12: 600 → 800 ms. A 13 fps a suavização (3 frames) já consome
  /// ~230 ms de cada transição e o clique ficava difícil.
  /// 11/12: 800 → 1000 ms. No teste do Treino 4 os cliques que saíram
  /// levaram de 206 a 794 ms (dois perto do limite) e os arrastos de
  /// verdade duraram mais de 1,4 s.
  static const Duration cliqueMaximo = Duration(milliseconds: 1000);

  /// Mão aberta parada por este tempo → voltar.
  static const Duration abertaParadaVoltar = Duration(milliseconds: 1000);

  /// Raio em que a mão aberta ainda conta como "parada".
  static const double raioParada = 0.05;

  /// Punho mantido por este tempo → início.
  static const Duration punhoInicio = Duration(milliseconds: 1500);

  /// Punho mantido por este tempo → sai do modo óculos (saída de
  /// emergência; o botão de volume faz o mesmo).
  static const Duration punhoSairOculos = Duration(milliseconds: 3000);

  /// Velocidade mínima do pulso para o deslize (larguras de imagem por
  /// segundo).
  ///
  /// 02/12: 1,2 → 0,8, junto com distância 0,15 → 0,12 e janela 300 →
  /// 450 ms: a 13 fps a janela de 300 ms tinha 3–4 frames e o deslize quase
  /// não saía.
  static const double deslizeVelocidadeMinima = 0.8;

  /// Deslocamento mínimo do pulso no deslize, para tremidas rápidas não
  /// contarem.
  static const double deslizeDistanciaMinima = 0.12;

  /// Janela usada para medir a velocidade do deslize.
  static const Duration deslizeJanela = Duration(milliseconds: 450);

  /// Com a mão em movimento o modelo vê poses de transição (`outro`) ou o
  /// detector perde a mão por um instante. Durante este tempo isso não
  /// interrompe a mão aberta (deslize).
  static const Duration toleranciaTransicao = Duration(milliseconds: 400);

  /// Depois de um comando, novos comandos são ignorados por este tempo.
  static const Duration intervaloEntreComandos = Duration(milliseconds: 400);

  // ---------- cursor ----------

  // 02/12: a área ativa de 60% e a EMA (α 0,35) saíram. Com a câmera
  // traseira (óculos) o cursor fica exatamente sobre o dedo: a imagem é
  // mapeada na tela com o mesmo corte do preview em tela cheia, e a
  // suavização é o filtro One Euro (suaviza parado, segue rápido em
  // movimento).

  /// One Euro: corte mínimo (Hz). Menor = cursor mais firme quando parado.
  static const double cursorCorteMinimo = 1.0;

  /// One Euro: quanto a velocidade aumenta o corte. Maior = menos atraso em
  /// movimento. Velocidade em larguras de imagem por segundo.
  static const double cursorBeta = 6.0;

  /// One Euro: corte do filtro da derivada (Hz).
  static const double cursorCorteDerivada = 1.0;

  /// O cursor fica congelado por este tempo quando a pinça começa, para o
  /// clique não sair no lugar errado.
  static const Duration congelarCursorNaPinca = Duration(milliseconds: 150);
}
