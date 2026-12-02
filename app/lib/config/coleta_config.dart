/// Tempos do modo de coleta (etapa 3).
///
/// Os tempos e limiares dos **gestos** ficam em `gesture_config.dart`; aqui
/// só o que é da gravação do dataset.
abstract final class ColetaConfig {
  /// Contagem antes de gravar, para posicionar a mão.
  static const Duration contagemRegressiva = Duration(seconds: 3);

  /// Duração de cada gravação; para sozinha no fim.
  static const Duration duracaoGravacao = Duration(seconds: 10);

  /// Intervalo mínimo entre amostras (máximo de 5 por segundo): frames
  /// seguidos são quase iguais e só inflariam o dataset.
  static const Duration intervaloMinimo = Duration(milliseconds: 200);

  /// Nome do arquivo gravado no diretório de documentos do app.
  static const String nomeArquivo = 'features.csv';
}
