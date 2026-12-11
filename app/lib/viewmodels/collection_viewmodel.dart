import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../config/coleta_config.dart';
import '../models/hand_frame.dart';
import '../models/hand_pose.dart';
import '../services/dataset_recorder.dart';
import '../services/feature_extractor.dart';
import 'hand_tracking_viewmodel.dart';

enum FaseColeta { parado, contagem, gravando, salvando }

/// Modo de coleta: grava as features de cada frame com mão no `features.csv`.
///
/// Usa o [HandTrackingViewModel] como fonte de frames (o mesmo detector do
/// uso ao vivo).
class CollectionViewModel extends ChangeNotifier {
  CollectionViewModel(
    this._rastreamento, {
    Future<DatasetRecorder> Function()? abrirGravador,
    this._extrator = const FeatureExtractor(),
    DateTime Function()? agora,
    Future<void> Function(File arquivo)? compartilhar,
  }) : _abrirGravador = abrirGravador ?? _gravadorPadrao,
       _agora = agora ?? DateTime.now,
       _compartilhar = compartilhar ?? _compartilharPadrao {
    _rastreamento.addListener(_aoMudarFrame);
  }

  final HandTrackingViewModel _rastreamento;
  final Future<DatasetRecorder> Function() _abrirGravador;
  final FeatureExtractor _extrator;
  final DateTime Function() _agora;
  final Future<void> Function(File) _compartilhar;

  DatasetRecorder? _gravador;
  String? _erro;
  String? _mensagem;

  String _pessoa = '';
  HandPose _pose = HandPose.aberta;
  FaseColeta _fase = FaseColeta.parado;

  Timer? _timer;
  DateTime? _fimDaFase;
  DateTime? _ultimaAmostra;
  HandFrame? _ultimoFrame;
  CameraLado? _cameraDaSessao;
  bool _liberado = false;

  // ---------- estado para a view ----------

  bool get pronto => _gravador != null;
  String? get erro => _erro;

  /// Mensagem curta do último evento (gravação concluída, desfeita...).
  String? get mensagem => _mensagem;

  String get pessoa => _pessoa;
  HandPose get pose => _pose;
  FaseColeta get fase => _fase;
  bool get parado => _fase == FaseColeta.parado;

  /// O app só usa a traseira; `frontal` fica no CSV para as amostras
  /// antigas.
  CameraLado get cameraAtual => CameraLado.traseira;

  bool get podeGravar =>
      pronto &&
      parado &&
      DatasetRecorder.normalizarPessoa(_pessoa).isNotEmpty &&
      _rastreamento.estado == EstadoRastreamento.rodando;

  bool get podeDesfazer => parado && (_gravador?.podeDesfazer ?? false);
  bool get podeExportar => parado && (_gravador?.total ?? 0) > 0;

  /// Segundos que faltam na contagem ou na gravação (arredondado para cima).
  int get segundosRestantes {
    final fim = _fimDaFase;
    if (fim == null) return 0;
    final ms = fim.difference(_agora()).inMilliseconds;
    return ms <= 0 ? 0 : (ms / 1000).ceil();
  }

  int get amostrasNaSessao => _gravador?.amostrasNaSessao ?? 0;

  int contagem(HandPose pose, CameraLado camera) =>
      _gravador?.contagem(pose, camera) ?? 0;
  int totalDaPose(HandPose pose) => _gravador?.totalDaPose(pose) ?? 0;
  int get total => _gravador?.total ?? 0;

  String? get caminhoArquivo => _gravador?.arquivo.path;

  // ---------- ações ----------

  Future<void> carregar() async {
    try {
      final gravador = await _abrirGravador();
      await gravador.carregar();
      _gravador = gravador;
      _erro = null;
    } catch (e) {
      _erro = 'Não foi possível abrir o features.csv: $e';
    }
    _notificar();
  }

  void definirPessoa(String valor) {
    _pessoa = valor;
    _notificar();
  }

  void definirPose(HandPose pose) {
    if (!parado) return;
    _pose = pose;
    _notificar();
  }

  /// Começa a contagem regressiva; a gravação começa sozinha no fim dela.
  void gravar() {
    if (!podeGravar) return;
    _mensagem = null;
    _fase = FaseColeta.contagem;
    _fimDaFase = _agora().add(ColetaConfig.contagemRegressiva);
    _iniciarTimer();
    _notificar();
  }

  /// Interrompe a contagem ou a gravação, sem salvar nada.
  void cancelar() {
    if (parado || _fase == FaseColeta.salvando) return;
    _timer?.cancel();
    _gravador?.descartarSessao();
    _fase = FaseColeta.parado;
    _fimDaFase = null;
    _mensagem = 'Gravação cancelada';
    _notificar();
  }

  Future<void> desfazerUltima() async {
    final gravador = _gravador;
    if (!podeDesfazer || gravador == null) return;
    final n = await gravador.desfazerUltimaSessao();
    _mensagem = 'Última gravação desfeita ($n amostras apagadas)';
    _notificar();
  }

  /// Guarda o `features.csv` atual com a data no nome e começa um vazio.
  Future<void> comecarDatasetNovo() async {
    final gravador = _gravador;
    if (!podeExportar || gravador == null) return;
    try {
      final guardado = await gravador.arquivarERecomecar(_agora());
      _mensagem = guardado == null
          ? 'Dataset novo iniciado'
          : 'Dataset novo iniciado. O anterior foi guardado como '
                '${guardado.uri.pathSegments.last}';
    } catch (e) {
      _mensagem = 'Erro ao começar dataset novo: $e';
    }
    _notificar();
  }

  Future<void> exportar() async {
    final gravador = _gravador;
    if (!podeExportar || gravador == null) return;
    try {
      await _compartilhar(gravador.arquivo);
    } catch (e) {
      _mensagem = 'Erro ao exportar: $e';
      _notificar();
    }
  }

  // ---------- interno ----------

  void _iniciarTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(
      const Duration(milliseconds: 100),
      (_) => verificarTempo(),
    );
  }

  /// Avança as fases conforme o relógio. Chamado pelo timer; público só para
  /// os testes.
  @visibleForTesting
  void verificarTempo() {
    final fim = _fimDaFase;
    if (fim == null || _agora().isBefore(fim)) {
      _notificar(); // atualiza o contador na tela
      return;
    }
    switch (_fase) {
      case FaseColeta.contagem:
        _gravador!.iniciarSessao();
        _cameraDaSessao = cameraAtual;
        _ultimaAmostra = null;
        _fase = FaseColeta.gravando;
        _fimDaFase = _agora().add(ColetaConfig.duracaoGravacao);
        _notificar();
      case FaseColeta.gravando:
        _concluir();
      case FaseColeta.parado:
      case FaseColeta.salvando:
        break;
    }
  }

  Future<void> _concluir() async {
    _timer?.cancel();
    _fase = FaseColeta.salvando;
    _fimDaFase = null;
    _notificar();
    try {
      final n = await _gravador!.encerrarSessao();
      _mensagem = n == 0
          ? 'Nenhuma mão detectada: nada foi gravado'
          : '$n amostras de "${_pose.rotulo}" gravadas';
    } catch (e) {
      _mensagem = 'Erro ao salvar: $e';
    }
    _fase = FaseColeta.parado;
    _notificar();
  }

  void _aoMudarFrame() {
    if (_fase != FaseColeta.gravando) return;
    final frame = _rastreamento.frame;
    if (frame == null || identical(frame, _ultimoFrame)) return;
    _ultimoFrame = frame;

    final pontos = frame.pontos;
    if (pontos == null) return; // só grava frames com mão

    final agora = _agora();
    final ultima = _ultimaAmostra;
    if (ultima != null &&
        agora.difference(ultima) < ColetaConfig.intervaloMinimo) {
      return;
    }
    _ultimaAmostra = agora;
    _gravador!.adicionar(
      pessoa: _pessoa,
      pose: _pose,
      camera: _cameraDaSessao ?? cameraAtual,
      features: _extrator.extrair(pontos),
    );
    _notificar();
  }

  void _notificar() {
    if (!_liberado) notifyListeners();
  }

  @override
  void dispose() {
    _liberado = true;
    _timer?.cancel();
    _gravador?.descartarSessao();
    _rastreamento.removeListener(_aoMudarFrame);
    super.dispose();
  }

  static Future<DatasetRecorder> _gravadorPadrao() async {
    final dir = await getApplicationDocumentsDirectory();
    return DatasetRecorder(File('${dir.path}/${ColetaConfig.nomeArquivo}'));
  }

  static Future<void> _compartilharPadrao(File arquivo) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(arquivo.path, mimeType: 'text/csv')],
        subject: 'PalmaOS: features.csv',
      ),
    );
  }
}
