import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:hand_detection/hand_detection.dart' show FpsCounter;

import '../models/hand_frame.dart';
import '../services/camera_nativa_service.dart';
import '../services/hand_landmark_service.dart';
import '../services/medidor_desempenho.dart';

/// Prova de conceito da câmera nativa (Etapa 8b, fase 1): preview HD numa
/// textura e detecção da mão nos frames da análise, puxados um por vez.
///
/// Usa um detector próprio, separado do `HandTrackingViewModel`; quem abre
/// esta tela pausa o rastreamento principal, porque só um pode usar a câmera.
class CameraNativaViewModel extends ChangeNotifier {
  CameraNativaViewModel({
    CameraNativaService? camera,
    HandLandmarkService? detector,
  }) : _camera = camera ?? CameraNativaService(),
       _detector = detector ?? HandLandmarkService() {
    _detector.medidor ??= medidor;
  }

  final CameraNativaService _camera;
  final HandLandmarkService _detector;
  final FpsCounter _contadorFps = FpsCounter();

  /// Mesmo medidor da fase 0, para comparar as linhas `[medir]` no log.
  final MedidorDesempenho medidor = MedidorDesempenho();

  InfoCameraNativa? _info;
  HandFrame? _frame;
  String? _erro;
  int _fpsDeteccao = 0;
  double _fpsCamera = 0;
  int _latenciaMs = 0;
  int _giroExtra = 0;
  bool _rodando = false;
  bool _liberado = false;
  Timer? _timerEstatisticas;

  InfoCameraNativa? get info => _info;
  HandFrame? get frame => _frame;
  String? get erro => _erro;
  int get fpsDeteccao => _fpsDeteccao;

  /// Frames por segundo que a câmera entrega à análise (lado Kotlin).
  double get fpsCamera => _fpsCamera;
  int get latenciaMs => _latenciaMs;

  /// Quartos de volta extras no preview, para corrigir à mão se a rotação
  /// calculada estiver errada no aparelho (só para a prova de conceito).
  int get giroExtra => _giroExtra;

  /// Quartos de volta (horário) a aplicar no preview.
  int get quartosDeVolta {
    final info = _info;
    if (info == null) return 0;
    final base = info.texturaGira ? 0 : info.rotacaoSensor ~/ 90;
    return (base + _giroExtra) % 4;
  }

  void girarPreview() {
    _giroExtra = (_giroExtra + 1) % 4;
    notifyListeners();
  }

  Future<void> abrir() async {
    _erro = null;
    notifyListeners();
    try {
      await _detector.inicializar();
      _info = await _camera.abrir();
      _rodando = true;
      _timerEstatisticas = Timer.periodic(
        const Duration(seconds: 1),
        (_) => _lerEstatisticas(),
      );
      unawaited(_laco());
    } catch (e) {
      _erro = 'Erro ao abrir a câmera nativa: $e';
    }
    if (!_liberado) notifyListeners();
  }

  /// Pede um frame, detecta, pede o próximo. Sem fila: a câmera guarda só o
  /// mais recente.
  Future<void> _laco() async {
    while (_rodando && !_liberado) {
      final quadro = await _camera.proximo();
      if (quadro == null || !_rodando || _liberado) break;
      medidor.frameDaCamera();
      final relogio = Stopwatch()..start();
      try {
        final resultado = await _detector.processarQuadro(quadro);
        if (resultado == null || _liberado) continue;
        _frame = resultado;
      } catch (e) {
        debugPrint('Falha ao detectar mão (câmera nativa): $e');
        continue;
      }
      medidor
        ..tempo(EtapaPipeline.total, relogio.elapsed)
        ..frameDetectado();
      _latenciaMs = relogio.elapsedMilliseconds;
      if (_contadorFps.tick()) _fpsDeteccao = _contadorFps.fps;
      notifyListeners();
    }
  }

  Future<void> _lerEstatisticas() async {
    try {
      _fpsCamera = await _camera.fpsAnalise();
      if (!_liberado) notifyListeners();
    } catch (_) {}
  }

  Future<void> fechar() async {
    _rodando = false;
    _timerEstatisticas?.cancel();
    await _camera.fechar();
  }

  @override
  void dispose() {
    _liberado = true;
    fechar();
    _detector.liberar();
    super.dispose();
  }
}
