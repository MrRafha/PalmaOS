import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart'
    show DeviceOrientation, PlatformException;
import 'package:hand_detection/hand_detection.dart'
    show CameraFrameRotation, FpsCounter;

import '../models/hand_frame.dart';
import '../models/preview_camera.dart';
import '../models/quadro_camera.dart';
import '../services/camera_service.dart';
import '../services/feature_extractor.dart';
import '../services/hand_landmark_service.dart';
import '../services/medidor_desempenho.dart';
import '../services/pose_classifier.dart';

enum EstadoRastreamento { iniciando, rodando, erro }

/// Liga câmera, detector de pontos e classificador de pose, e guarda o
/// estado do último frame.
class HandTrackingViewModel extends ChangeNotifier {
  HandTrackingViewModel({
    CameraService? camera,
    HandLandmarkService? detector,
    Future<PoseClassifier> Function()? carregarClassificador,
  }) : _camera = camera ?? CameraService(),
       _detector = detector ?? HandLandmarkService(),
       _carregarClassificador =
           carregarClassificador ?? PoseClassifier.carregar {
    _detector.medidor ??= medidor;
  }

  /// Tempos do pipeline e fps da câmera × detecção, no log (Etapa 8b).
  final MedidorDesempenho medidor = MedidorDesempenho();

  final CameraService _camera;
  final HandLandmarkService _detector;
  final Future<PoseClassifier> Function() _carregarClassificador;
  final FeatureExtractor _extrator = const FeatureExtractor();
  final FpsCounter _contadorFps = FpsCounter();
  PoseClassifier? _classificador;
  String? _erroClassificador;

  EstadoRastreamento _estado = EstadoRastreamento.iniciando;
  String? _erro;
  HandFrame? _frame;
  int _fps = 0;
  int _latenciaMs = 0;
  bool _trocando = false;
  bool _liberado = false;

  EstadoRastreamento get estado => _estado;
  String? get erro => _erro;
  HandFrame? get frame => _frame;

  /// Detecções concluídas por segundo.
  int get fps => _fps;

  /// Tempo da última detecção, em ms.
  int get latenciaMs => _latenciaMs;

  /// Imagem da câmera para as telas; `null` enquanto ela está fechada.
  PreviewCamera? get preview => _camera.preview;
  bool get isFrontal => _camera.isFrontal;
  bool get fotoDisponivel => _camera.fotoDisponivel;
  bool get podeTrocarCamera => _camera.temDuasCameras && !_trocando;
  int get sensorOrientation => _camera.sensorOrientation;
  CameraFrameRotation? get rotacao => _detector.ultimaRotacao;
  bool get usaGpu => _detector.usaGpu;
  bool get ocupado => _trocando;

  /// Erro ao carregar o modelo de pose; o rastreamento continua sem pose.
  String? get erroClassificador => _erroClassificador;

  /// Alterna o detector entre CPU (Interpreter/XNNPACK) e GPU (CompiledModel),
  /// para comparar o fps no aparelho (plano B da etapa 1).
  Future<void> alternarMotor() async {
    if (_trocando) return;
    _trocando = true;
    _frame = null;
    _contadorFps.reset();
    _fps = 0;
    notifyListeners();
    try {
      await _detector.inicializar(usarGpu: !_detector.usaGpu);
    } catch (e) {
      _estado = EstadoRastreamento.erro;
      _erro = 'Erro ao trocar o motor do detector: $e';
    } finally {
      _trocando = false;
      if (!_liberado) notifyListeners();
    }
  }

  /// Liga câmera e detector. Pode ser chamado por várias telas: se já está
  /// rodando (ou iniciando), não faz nada.
  Future<void> iniciar() {
    if (_estado == EstadoRastreamento.rodando && _camera.aberta) {
      return Future.value();
    }
    return _inicio ??= _iniciar().whenComplete(() => _inicio = null);
  }

  Future<void>? _inicio;
  bool _pausado = false;

  /// Solta a câmera (app em segundo plano ou outro app usando a câmera,
  /// como o `image_picker` do Laboratório).
  Future<void> pausar() async {
    if (_pausado || _liberado) return;
    _pausado = true;
    await _inicio;
    _frame = null;
    _geracao++; // encerra o laço de frames
    _timerFpsCamera?.cancel();
    await _camera.liberar();
    _estado = EstadoRastreamento.iniciando;
    if (!_liberado) notifyListeners();
  }

  /// Reabre a câmera do mesmo lado depois de [pausar].
  Future<void> retomar() async {
    if (!_pausado || _liberado) return;
    _pausado = false;
    await iniciar();
  }

  /// Ajusta câmera e detector à orientação da interface: paisagem no modo
  /// óculos, retrato no suporte. No modo óculos usa sempre a traseira.
  Future<void> definirOrientacao(
    DeviceOrientation orientacao, {
    bool forcarTraseira = false,
  }) async {
    await _inicio;
    await _camera.travarOrientacao(orientacao);
    await _detector.reiniciarRastreamento();
    if (forcarTraseira && _camera.isFrontal && podeTrocarCamera) {
      await trocarCamera();
    }
    _frame = null;
    if (!_liberado) notifyListeners();
  }

  /// Tira uma foto em resolução alta com a câmera do rastreamento, sem
  /// parar a detecção. Devolve o caminho do JPEG.
  Future<String> tirarFoto() => _camera.tirarFoto();

  /// fps com que a câmera entrega frames à análise (medido no Kotlin,
  /// atualizado a cada segundo). Mostra se a câmera está mesmo em 30.
  double get fpsCamera => _fpsCamera;
  double _fpsCamera = 0;
  Timer? _timerFpsCamera;

  void _lerFpsCamera() {
    _timerFpsCamera?.cancel();
    _timerFpsCamera = Timer.periodic(const Duration(seconds: 1), (_) async {
      try {
        _fpsCamera = await _camera.fpsAnalise();
      } catch (_) {}
    });
  }

  Future<void> _iniciar() async {
    _estado = EstadoRastreamento.iniciando;
    _erro = null;
    notifyListeners();
    await _carregarModeloDePose();
    try {
      await _detector.inicializar(usarGpu: _detector.usaGpu);
      await _camera.inicializar();
      _estado = EstadoRastreamento.rodando;
      _iniciarLaco();
      _lerFpsCamera();
    } on PlatformException catch (e) {
      _estado = EstadoRastreamento.erro;
      _erro = _mensagemDeErro(e);
    } catch (e) {
      _estado = EstadoRastreamento.erro;
      _erro = 'Erro ao iniciar: $e';
    }
    if (!_liberado) notifyListeners();
  }

  Future<void> _carregarModeloDePose() async {
    if (_classificador != null) return;
    try {
      _classificador = await _carregarClassificador();
      _erroClassificador = null;
    } catch (e) {
      // Sem modelo o app ainda mostra os pontos; só a pose fica de fora.
      _erroClassificador = 'Modelo de pose não carregou: $e';
      debugPrint(_erroClassificador);
    }
  }

  Future<void> trocarCamera() async {
    if (!podeTrocarCamera) return;
    _trocando = true;
    _frame = null;
    _contadorFps.reset();
    _fps = 0;
    notifyListeners();
    try {
      _geracao++;
      await _camera.trocarCamera();
      await _detector.reiniciarRastreamento();
      _iniciarLaco();
    } on PlatformException catch (e) {
      _estado = EstadoRastreamento.erro;
      _erro = 'Erro ao trocar de câmera: ${_mensagemDeErro(e)}';
    } finally {
      _trocando = false;
      if (!_liberado) notifyListeners();
    }
  }

  /// Cada abertura da câmera ganha um número; o laço de uma abertura antiga
  /// para sozinho quando ele muda.
  int _geracao = 0;

  void _iniciarLaco() {
    final geracao = ++_geracao;
    unawaited(_laco(geracao));
  }

  /// Pede um frame, detecta, pede o próximo. A câmera guarda só o mais
  /// recente, então nada se acumula e a latência fica mínima.
  Future<void> _laco(int geracao) async {
    bool vivo() => geracao == _geracao && !_liberado;
    while (vivo()) {
      final quadro = await _camera.proximo();
      if (quadro == null || !vivo()) return;
      await _aoReceberQuadro(quadro, vivo);
    }
  }

  Future<void> _aoReceberQuadro(
    QuadroCamera quadro,
    bool Function() vivo,
  ) async {
    if (_trocando) return;
    medidor.frameDaCamera();
    final relogio = Stopwatch()..start();
    final HandFrame? resultado;
    try {
      resultado = await _detector.processarQuadro(quadro);
    } catch (e) {
      // Um frame com erro não deve derrubar o laço.
      debugPrint('Falha ao detectar mão: $e');
      return;
    }
    if (resultado == null || _trocando || !vivo()) return;

    final pontos = resultado.pontos;
    final classificador = _classificador;
    final antesDaPose = relogio.elapsed;
    _frame = pontos != null && classificador != null
        ? resultado.comPose(
            classificador.classificar(_extrator.extrair(pontos)),
          )
        : resultado;
    medidor
      ..tempo(EtapaPipeline.classificar, relogio.elapsed - antesDaPose)
      ..tempo(EtapaPipeline.total, relogio.elapsed)
      ..frameDetectado();
    _latenciaMs = relogio.elapsedMilliseconds;
    if (_contadorFps.tick()) _fps = _contadorFps.fps;
    notifyListeners();
  }

  /// Simula a chegada de um frame já processado, sem câmera. Só para testes.
  @visibleForTesting
  void simularFrame(HandFrame frame) {
    _estado = EstadoRastreamento.rodando;
    _frame = frame;
    notifyListeners();
  }

  static String _mensagemDeErro(PlatformException e) {
    final texto = '${e.code} ${e.message ?? ''}';
    if (texto.contains('CAMERA_DISABLED') ||
        texto.contains('permission') ||
        texto.contains('Permission')) {
      return 'Permissão da câmera negada. Libere nas configurações do Android.';
    }
    return 'Erro na câmera: ${e.message ?? e.code}';
  }

  @override
  void dispose() {
    _liberado = true;
    _geracao++;
    _timerFpsCamera?.cancel();
    _camera.liberar();
    _detector.liberar();
    _classificador?.fechar();
    super.dispose();
  }
}
