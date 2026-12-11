import 'dart:async';
import 'dart:ui' show Offset, Size;

import 'package:flutter/foundation.dart';

import '../models/gesture_command.dart';
import '../models/hand_frame.dart';
import '../models/hand_pose.dart';
import '../services/cursor_mapper.dart';
import '../services/gesture_state_machine.dart';
import '../services/pose_smoother.dart';
import 'hand_tracking_viewmodel.dart';

/// Liga o rastreamento ao motor de gestos: pose suavizada → máquina de
/// estados → comandos, e ponta do indicador → cursor.
class GestureViewModel extends ChangeNotifier {
  GestureViewModel(this._rastreamento, {Duration Function()? agora})
    : _agora = agora ?? _relogioPadrao() {
    _rastreamento.addListener(_aoMudarRastreamento);
  }

  /// Comandos guardados para o log da tela de debug.
  static const int tamanhoLog = 8;

  final HandTrackingViewModel _rastreamento;
  final Duration Function() _agora;
  final PoseSmoother _suavizador = PoseSmoother();
  final CursorMapper _cursor = CursorMapper();
  final GestureStateMachine _maquina = GestureStateMachine();
  final StreamController<GestureCommand> _comandos =
      StreamController.broadcast();
  final List<(Duration, GestureCommand)> _log = [];

  HandFrame? _ultimoFrame;
  Offset? _posicaoCursor;

  /// Última linha `[gesto]` escrita (só escreve quando algo muda).
  String? _ultimoRastro;

  /// Ponta do indicador suavizada, normalizada na imagem da câmera (0–1);
  /// `null` = sem cursor. O shell converte para a
  /// tela com `coverParaTela` e [tamanhoImagem].
  Offset? get cursor => _posicaoCursor;

  /// Tamanho da imagem do último frame (para mapear o cursor na tela).
  Size get tamanhoImagem => _ultimoFrame?.tamanhoImagem ?? Size.zero;
  HandPose? get poseEstavel => _suavizador.estavel;
  EstadoGesto get estado => _maquina.estado;

  /// Progresso (0–1) de voltar (mão aberta parada) ou início (punho).
  double? get progressoSegurar => _maquina.progressoSegurar;

  /// O anel está na segunda volta do punho (sair do modo óculos).
  bool get segurandoParaSair => _maquina.segurandoParaSair;
  Stream<GestureCommand> get comandos => _comandos.stream;

  /// Últimos comandos (mais recente primeiro), com o tempo em que saíram.
  List<(Duration, GestureCommand)> get log => List.unmodifiable(_log);

  void _aoMudarRastreamento() {
    final frame = _rastreamento.frame;
    if (frame == null || identical(frame, _ultimoFrame)) return;
    _ultimoFrame = frame;
    processar(frame);
  }

  /// Processa um frame.
  @visibleForTesting
  void processar(HandFrame frame) {
    _ultimoFrame = frame;
    final agora = _agora();
    final pontos = frame.pontos;
    final pose = _suavizador.adicionar(pontos == null ? null : frame.pose);

    Offset? normalizar(Offset p) {
      final t = frame.tamanhoImagem;
      if (t.width <= 0 || t.height <= 0) return null;
      return Offset(p.dx / t.width, p.dy / t.height);
    }

    final pulso = pontos == null ? null : normalizar(pontos[0]);
    final indicador = pontos == null ? null : normalizar(pontos[8]);

    // Cursor só com apontar ou pinça; congela quando a pinça começa.
    if ((pose == HandPose.apontar || pose == HandPose.pinca) &&
        indicador != null) {
      if (pose == HandPose.pinca && _maquina.estado == EstadoGesto.cursor) {
        _cursor.congelar(agora);
      }
      _posicaoCursor = _cursor.atualizar(indicador, agora);
    } else {
      _cursor.reiniciar();
      _posicaoCursor = null;
    }

    final novos = _maquina.atualizar(
      pose: pose,
      agora: agora,
      pulso: pulso,
      cursor: _posicaoCursor,
    );
    _rastrear(frame, pose, novos, agora);
    for (final c in novos) {
      _comandos.add(c);
      if (c is! Arrastar) {
        _log.insert(0, (agora, c));
        if (_log.length > tamanhoLog) _log.removeLast();
      }
    }
    notifyListeners();
  }

  /// Rastro dos gestos no log (`adb logcat`, tag `flutter`, linhas
  /// `[gesto]`), para ajustar o clique: pose crua do classificador com a
  /// confiança, pose estável, estado da máquina e comandos. Só escreve
  /// quando algo muda; fica desligado no build de release.
  void _rastrear(
    HandFrame frame,
    HandPose? estavel,
    List<GestureCommand> novos,
    Duration agora,
  ) {
    if (kReleaseMode) return;
    final r = frame.pose;
    final cru = frame.pontos == null
        ? 'sem-mao'
        : r == null
        ? '?'
        : '${r.pose.name} ${(r.confianca * 100).round()}% '
              'mao=${(frame.score * 100).round()}% '
              'tam=${frame.tamanhoMao?.toStringAsFixed(2)}';
    final comandos = [
      for (final c in novos)
        if (c is! Arrastar) c.runtimeType.toString(),
    ];
    // Confiança em faixas de 10%, para não escrever a cada frame.
    final chave =
        '${r?.pose.name}${r == null ? '' : (r.confianca * 10).floor()}'
        '|${estavel?.name}|${_maquina.estado.name}|$comandos';
    if (chave == _ultimoRastro && comandos.isEmpty) return;
    _ultimoRastro = chave;
    debugPrint(
      '[gesto] ${agora.inMilliseconds}ms cru=$cru '
      'estavel=${estavel?.name ?? '-'} estado=${_maquina.estado.name}'
      '${comandos.isEmpty ? '' : ' -> ${comandos.join(',')}'}',
    );
  }

  static Duration Function() _relogioPadrao() {
    final relogio = Stopwatch()..start();
    return () => relogio.elapsed;
  }

  @override
  void dispose() {
    _rastreamento.removeListener(_aoMudarRastreamento);
    _comandos.close();
    super.dispose();
  }
}
