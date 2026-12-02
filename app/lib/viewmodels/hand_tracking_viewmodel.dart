import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:hand_detection/hand_detection.dart'
    show CameraFrameRotation, FpsCounter;

import '../models/hand_frame.dart';
import '../services/camera_service.dart';
import '../services/feature_extractor.dart';
import '../services/hand_landmark_service.dart';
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
       _carregarClassificador = carregarClassificador ?? PoseClassifier.carregar;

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

  CameraController? get cameraController => _camera.controller;
  bool get isFrontal => _camera.isFrontal;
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

  Future<void> iniciar() async {
    _estado = EstadoRastreamento.iniciando;
    _erro = null;
    notifyListeners();
    await _carregarModeloDePose();
    try {
      await _detector.inicializar(usarGpu: _detector.usaGpu);
      await _camera.inicializar();
      await _camera.iniciarStream(_aoReceberFrame);
      _estado = EstadoRastreamento.rodando;
    } on CameraException catch (e) {
      _estado = EstadoRastreamento.erro;
      _erro = e.code == 'CameraAccessDenied'
          ? 'Permissão da câmera negada. Libere nas configurações do Android.'
          : 'Erro na câmera: ${e.description ?? e.code}';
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
      await _camera.trocarCamera();
      await _detector.reiniciarRastreamento();
      await _camera.iniciarStream(_aoReceberFrame);
    } on CameraException catch (e) {
      _estado = EstadoRastreamento.erro;
      _erro = 'Erro ao trocar de câmera: ${e.description ?? e.code}';
    } finally {
      _trocando = false;
      if (!_liberado) notifyListeners();
    }
  }

  Future<void> _aoReceberFrame(CameraImage imagem) async {
    if (_trocando || _liberado) return;
    final relogio = Stopwatch()..start();
    final HandFrame? resultado;
    try {
      resultado = await _detector.processar(
        imagem,
        sensorOrientation: _camera.sensorOrientation,
        isFrontal: _camera.isFrontal,
      );
    } catch (e) {
      // Um frame com erro não deve derrubar o stream.
      debugPrint('Falha ao detectar mão: $e');
      return;
    }
    if (resultado == null || _trocando || _liberado) return; // descartado

    final pontos = resultado.pontos;
    final classificador = _classificador;
    _frame = pontos != null && classificador != null
        ? resultado.comPose(classificador.classificar(_extrator.extrair(pontos)))
        : resultado;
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

  @override
  void dispose() {
    _liberado = true;
    _camera.liberar();
    _detector.liberar();
    _classificador?.fechar();
    super.dispose();
  }
}
