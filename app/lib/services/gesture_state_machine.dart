import 'dart:ui' show Offset;

import '../config/gesture_config.dart';
import '../models/gesture_command.dart';
import '../models/hand_pose.dart';

enum EstadoGesto { ocioso, cursor, pincaInicio, arrastando, maoAberta, punho }

/// Máquina de estados de docs/gestos.md. Recebe a pose **já estável** (saída
/// do `PoseSmoother`) e devolve os comandos do frame.
///
/// Posições normalizadas (0–1) e do ponto de vista do usuário: na câmera
/// frontal, quem chama já espelhou o x, para "direita" ser a direita dele.
class GestureStateMachine {
  EstadoGesto _estado = EstadoGesto.ocioso;
  EstadoGesto get estado => _estado;

  /// Início do estado atual (pinça, punho, mão aberta).
  Duration _inicioEstado = Duration.zero;
  Duration? _ultimoComando;

  /// Já disparou o comando deste estado (voltar/início só uma vez).
  bool _disparou = false;

  // mão aberta
  Offset? _ancora;
  Duration _inicioParada = Duration.zero;
  final List<(Duration, double)> _historicoX = [];

  // arrasto
  Offset? _ultimoCursor;

  /// Processa um frame. [pulso] é o ponto 0 normalizado na imagem; [cursor]
  /// é a posição do cursor na tela (para o arrasto).
  List<GestureCommand> atualizar({
    required HandPose? pose,
    required Duration agora,
    Offset? pulso,
    Offset? cursor,
  }) {
    final saida = <GestureCommand>[];

    bool emitir(GestureCommand c) {
      final ultimo = _ultimoComando;
      if (ultimo != null &&
          agora - ultimo < GestureConfig.intervaloEntreComandos) {
        return false;
      }
      _ultimoComando = agora;
      saida.add(c);
      return true;
    }

    switch (_estado) {
      case EstadoGesto.cursor:
        if (pose == HandPose.pinca) {
          _entrar(EstadoGesto.pincaInicio, agora);
          _ultimoCursor = cursor;
        } else if (pose != HandPose.apontar) {
          _entrarPelaPose(pose, agora, pulso);
        }

      case EstadoGesto.pincaInicio:
        if (pose == HandPose.pinca) {
          if (agora - _inicioEstado > GestureConfig.cliqueMaximo &&
              emitir(const InicioArrasto())) {
            _entrar(EstadoGesto.arrastando, agora);
            _ultimoCursor = cursor;
          }
        } else if (pose == HandPose.apontar) {
          if (agora - _inicioEstado <= GestureConfig.cliqueMaximo) {
            emitir(const Clicar());
          }
          _entrar(EstadoGesto.cursor, agora);
        } else if ((pose == HandPose.outro || pose == null) &&
            agora - _inicioEstado <= GestureConfig.cliqueMaximo) {
          // Ao abrir a pinça a mão passa por poses de transição ("outro")
          // ou some por um instante: espera o apontar até o fim do prazo.
        } else {
          _entrarPelaPose(pose, agora, pulso); // soltou sem voltar a apontar
        }

      case EstadoGesto.arrastando:
        if (pose == HandPose.pinca) {
          final anterior = _ultimoCursor;
          if (cursor != null && anterior != null && cursor != anterior) {
            saida.add(Arrastar(cursor - anterior));
          }
          if (cursor != null) _ultimoCursor = cursor;
        } else {
          saida.add(const FimArrasto()); // o fim nunca é bloqueado
          _ultimoComando = agora;
          _entrarPelaPose(pose, agora, pulso);
        }

      case EstadoGesto.maoAberta:
        if (pose != HandPose.aberta) {
          _entrarPelaPose(pose, agora, pulso);
        } else if (pulso != null) {
          _maoAberta(pulso, agora, emitir);
        }

      case EstadoGesto.punho:
        if (pose != HandPose.punho) {
          _entrarPelaPose(pose, agora, pulso);
        } else if (!_disparou &&
            agora - _inicioEstado >= GestureConfig.punhoInicio) {
          _disparou = emitir(const Inicio());
        }

      case EstadoGesto.ocioso:
        _entrarPelaPose(pose, agora, pulso);
    }
    return saida;
  }

  void _maoAberta(
    Offset pulso,
    Duration agora,
    bool Function(GestureCommand) emitir,
  ) {
    // Deslize: deslocamento horizontal rápido dentro da janela.
    _historicoX
      ..add((agora, pulso.dx))
      ..removeWhere((e) => agora - e.$1 > GestureConfig.deslizeJanela);
    final (t0, x0) = _historicoX.first;
    final dx = pulso.dx - x0;
    final dt = (agora - t0).inMicroseconds / 1e6;
    if (dt > 0 &&
        dx.abs() >= GestureConfig.deslizeDistanciaMinima &&
        dx.abs() / dt >= GestureConfig.deslizeVelocidadeMinima) {
      // Convenção do toque: a página acompanha a mão, então mover para a
      // esquerda traz a próxima (como arrastar o dedo para a esquerda).
      if (emitir(dx < 0 ? const ProximaPagina() : const PaginaAnterior())) {
        _historicoX.clear();
        _ancora = pulso;
        _inicioParada = agora;
        _disparou = true; // depois de deslizar não conta como "parada"
        return;
      }
    }

    // Parada: o pulso fica dentro de um raio pequeno.
    final ancora = _ancora;
    if (ancora == null ||
        (pulso - ancora).distance > GestureConfig.raioParada) {
      _ancora = pulso;
      _inicioParada = agora;
      _disparou = false;
      return;
    }
    if (!_disparou &&
        agora - _inicioParada >= GestureConfig.abertaParadaVoltar) {
      _disparou = emitir(const Voltar());
    }
  }

  void _entrarPelaPose(HandPose? pose, Duration agora, Offset? pulso) {
    switch (pose) {
      case HandPose.apontar:
        _entrar(EstadoGesto.cursor, agora);
      case HandPose.aberta:
        _entrar(EstadoGesto.maoAberta, agora);
        _ancora = pulso;
        _inicioParada = agora;
        if (pulso != null) _historicoX.add((agora, pulso.dx));
      case HandPose.punho:
        _entrar(EstadoGesto.punho, agora);
      // Pinça direto do ocioso não clica: o clique exige apontar antes.
      case HandPose.pinca || HandPose.outro || null:
        _entrar(EstadoGesto.ocioso, agora);
    }
  }

  void _entrar(EstadoGesto estado, Duration agora) {
    _estado = estado;
    _inicioEstado = agora;
    _disparou = false;
    _ancora = null;
    _historicoX.clear();
  }

  void reiniciar() {
    _entrar(EstadoGesto.ocioso, Duration.zero);
    _ultimoComando = null;
    _ultimoCursor = null;
  }
}
