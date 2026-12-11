import 'dart:io';
import 'dart:typed_data';

import '../models/hand_pose.dart';
import 'feature_extractor.dart';

/// Grava o dataset do modo de coleta em `features.csv`.
///
/// Formato (o mesmo que o notebook lê com `MODO = "csv"`):
///
/// ```text
/// pessoa,classe,camera,x0,y0,x1,y1,...,x20,y20
/// ```
///
/// As features já vêm normalizadas pelo [FeatureExtractor]. Cada gravação é
/// uma **sessão**: as linhas ficam em memória enquanto ela dura e só vão para
/// o arquivo em [encerrarSessao]. Assim, [desfazerUltimaSessao] só precisa
/// cortar o arquivo de volta ao tamanho anterior.
class DatasetRecorder {
  DatasetRecorder(this.arquivo);

  final File arquivo;

  static final String cabecalho = [
    'pessoa',
    'classe',
    'camera',
    for (var i = 0; i < FeatureExtractor.numPontos; i++) ...['x$i', 'y$i'],
  ].join(',');

  final Map<(HandPose, CameraLado), int> _contagem = {};

  List<String>? _sessao;
  final Map<(HandPose, CameraLado), int> _contagemSessao = {};

  int? _tamanhoAntesDaUltima;
  Map<(HandPose, CameraLado), int> _contagemUltima = const {};

  /// Cria o arquivo com o cabeçalho, se não existir, e conta as amostras
  /// que já estão nele.
  Future<void> carregar() async {
    _contagem.clear();
    if (!await arquivo.exists()) {
      await arquivo.create(recursive: true);
      await arquivo.writeAsString('$cabecalho\n', flush: true);
      return;
    }
    final linhas = await arquivo.readAsLines();
    if (linhas.isEmpty) {
      await arquivo.writeAsString('$cabecalho\n', flush: true);
      return;
    }
    if (linhas.first.trim() != cabecalho) {
      throw FormatException(
        'Cabeçalho inesperado em ${arquivo.path}',
        linhas.first,
      );
    }
    for (final linha in linhas.skip(1)) {
      final campos = linha.split(',');
      if (campos.length < 3) continue;
      final pose = HandPose.porId(campos[1]);
      final camera = CameraLado.porId(campos[2]);
      if (pose == null || camera == null) continue;
      _somar(_contagem, pose, camera, 1);
    }
  }

  /// Amostras gravadas (incluindo a sessão em andamento).
  int contagem(HandPose pose, CameraLado camera) =>
      (_contagem[(pose, camera)] ?? 0) + (_contagemSessao[(pose, camera)] ?? 0);

  int totalDaPose(HandPose pose) =>
      CameraLado.values.fold(0, (s, c) => s + contagem(pose, c));

  int get total => HandPose.values.fold(0, (s, p) => s + totalDaPose(p));

  bool get emSessao => _sessao != null;
  int get amostrasNaSessao => _sessao?.length ?? 0;
  bool get podeDesfazer => !emSessao && _tamanhoAntesDaUltima != null;

  void iniciarSessao() {
    if (emSessao) throw StateError('Já existe uma sessão em andamento');
    _sessao = [];
    _contagemSessao.clear();
  }

  void adicionar({
    required String pessoa,
    required HandPose pose,
    required CameraLado camera,
    required Float32List features,
  }) {
    final sessao = _sessao;
    if (sessao == null) throw StateError('Nenhuma sessão em andamento');
    if (features.length != FeatureExtractor.numFeatures) {
      throw ArgumentError.value(features.length, 'features');
    }
    final nome = normalizarPessoa(pessoa);
    if (nome.isEmpty) throw ArgumentError.value(pessoa, 'pessoa', 'vazio');

    sessao.add(
      [
        nome,
        pose.id,
        camera.name,
        for (final v in features) v.toStringAsFixed(6),
      ].join(','),
    );
    _somar(_contagemSessao, pose, camera, 1);
  }

  /// Grava as linhas da sessão no arquivo. Devolve quantas foram gravadas.
  /// Uma sessão vazia não conta como "última sessão" para o desfazer.
  Future<int> encerrarSessao() async {
    final sessao = _sessao;
    if (sessao == null) return 0;
    _sessao = null;
    final gravadas = Map.of(_contagemSessao);
    _contagemSessao.clear();
    if (sessao.isEmpty) return 0;

    // Passa a contagem da sessão para o total antes de escrever, para o
    // contador não "piscar" em zero enquanto o arquivo é gravado.
    gravadas.forEach((k, n) => _somar(_contagem, k.$1, k.$2, n));
    final int tamanhoAntes;
    try {
      tamanhoAntes = await arquivo.length();
      await arquivo.writeAsString(
        '${sessao.join('\n')}\n',
        mode: FileMode.append,
        flush: true,
      );
    } catch (_) {
      gravadas.forEach((k, n) => _somar(_contagem, k.$1, k.$2, -n));
      rethrow;
    }
    _tamanhoAntesDaUltima = tamanhoAntes;
    _contagemUltima = gravadas;
    return sessao.length;
  }

  /// Joga fora a sessão em andamento sem gravar.
  void descartarSessao() {
    _sessao = null;
    _contagemSessao.clear();
  }

  /// Apaga as linhas da última sessão gravada. Devolve quantas foram apagadas.
  Future<int> desfazerUltimaSessao() async {
    final tamanho = _tamanhoAntesDaUltima;
    if (tamanho == null || emSessao) return 0;
    final arq = await arquivo.open(mode: FileMode.append);
    try {
      await arq.truncate(tamanho);
    } finally {
      await arq.close();
    }
    var apagadas = 0;
    _contagemUltima.forEach((k, n) {
      _somar(_contagem, k.$1, k.$2, -n);
      apagadas += n;
    });
    _tamanhoAntesDaUltima = null;
    _contagemUltima = const {};
    return apagadas;
  }

  /// Começa um dataset do zero sem perder o anterior: renomeia o arquivo
  /// atual para `features-AAAAMMDD-HHMMSS.csv` (mesma pasta) e cria um novo
  /// só com o cabeçalho. Devolve o arquivo guardado, ou `null` se não havia
  /// amostras (nesse caso nada é renomeado).
  Future<File?> arquivarERecomecar(DateTime agora) async {
    if (emSessao) throw StateError('Há uma sessão em andamento');
    File? guardado;
    if (total > 0 && await arquivo.exists()) {
      String d(int v) => v.toString().padLeft(2, '0');
      final carimbo =
          '${agora.year}${d(agora.month)}${d(agora.day)}-'
          '${d(agora.hour)}${d(agora.minute)}${d(agora.second)}';
      final pasta = arquivo.parent.path;
      final base = arquivo.uri.pathSegments.last.replaceAll(
        RegExp(r'\.csv$'),
        '',
      );
      guardado = await arquivo.rename('$pasta/$base-$carimbo.csv');
    }
    await arquivo.writeAsString('$cabecalho\n', flush: true);
    _contagem.clear();
    _tamanhoAntesDaUltima = null;
    _contagemUltima = const {};
    return guardado;
  }

  /// Nome da pessoa como vai para o CSV: minúsculo, sem vírgulas nem
  /// espaços (o notebook separa treino e teste por esse campo).
  static String normalizarPessoa(String pessoa) => pessoa
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'[\s,;"]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');

  static void _somar(
    Map<(HandPose, CameraLado), int> mapa,
    HandPose pose,
    CameraLado camera,
    int n,
  ) {
    mapa[(pose, camera)] = (mapa[(pose, camera)] ?? 0) + n;
  }
}
