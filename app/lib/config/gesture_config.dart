/// Tempos e limiares dos gestos. **Todos** ficam aqui (regra do projeto),
/// para serem ajustados depois dos testes com usuários (etapa 9).
abstract final class GestureConfig {
  /// Confiança mínima do classificador para a pose valer. Abaixo disso o
  /// frame é tratado como "sem pose".
  ///
  /// 0,7 no treino 1 (docs/resultados.md): descarta ~5% dos frames e a
  /// acurácia nos aceitos sobe de 0,942 para 0,967.
  static const double limiarConfianca = 0.7;
}
