import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:hand_detection/hand_detection.dart'
    show CameraFrameRotation, FpsCounter;

import '../models/hand_frame.dart';
import '../services/camera_service.dart';
import '../services/hand_landmark_service.dart';

enum EstadoRastreamento { iniciando, rodando, erro }

/// Liga câmera e detector de pontos e guarda o estado do último frame.
class HandTrackingViewModel extends ChangeNotifier {
  HandTrackingViewModel({
    CameraService? camera,
    HandLandmarkService? detector,
  }) : _camera = camera ?? CameraService(),
       _detector = detector ?? HandLandmarkService();

  final CameraService _camera;
  final HandLandmarkService _detector;
  final FpsCounter _contadorFps = FpsCounter();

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

    _frame = resultado;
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
    super.dispose();
  }
}
