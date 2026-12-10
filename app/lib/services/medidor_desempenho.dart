import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// Etapas medidas no caminho câmera → pose.
enum EtapaPipeline {
  /// Empacotar os planos YUV do frame (na thread da interface).
  preparar,

  /// Ida ao isolate, conversão, modelos de palma e pontos, e volta.
  detectar,

  /// Features + classificador de pose.
  classificar,

  /// Da chegada do frame até o resultado pronto.
  total,
}

/// Mede o desempenho do pipeline (Etapa 8b, fase 0) e escreve um resumo no
/// log a cada [janela]. Leitura pelo `adb logcat`, tag `flutter`, linhas que
/// começam com `[medir]`.
///
/// Conta separadamente:
/// - frames que a câmera entregou (fps da câmera);
/// - frames que a detecção terminou (fps da detecção);
/// - frames da interface acima de 16,7 ms (travadas na tela).
class MedidorDesempenho {
  MedidorDesempenho({
    this.janela = const Duration(seconds: 3),
    Duration Function()? relogio,
    void Function(String)? escrever,
  }) : _relogio = relogio ?? _relogioPadrao(),
       _escrever = escrever ?? debugPrint;

  final Duration janela;
  final Duration Function() _relogio;
  final void Function(String) _escrever;

  static Duration Function() _relogioPadrao() {
    final s = Stopwatch()..start();
    return () => s.elapsed;
  }

  bool ligado = true;

  Duration? _inicioJanela;
  int _framesCamera = 0;
  int _framesDetectados = 0;
  Duration? _ultimoFrameCamera;
  final List<int> _intervalosCameraUs = [];
  final Map<EtapaPipeline, List<int>> _tempos = {
    for (final e in EtapaPipeline.values) e: <int>[],
  };
  int _quadrosInterface = 0;
  int _quadrosLentos = 0;
  final List<int> _quadrosInterfaceUs = [];

  /// Último resumo (para mostrar na tela "Pontos da mão").
  String? ultimoResumo;

  /// Um frame chegou da câmera (processado ou descartado).
  void frameDaCamera() {
    if (!ligado) return;
    final agora = _relogio();
    _inicioJanela ??= agora;
    final anterior = _ultimoFrameCamera;
    if (anterior != null) {
      _intervalosCameraUs.add((agora - anterior).inMicroseconds);
    }
    _ultimoFrameCamera = agora;
    // Fecha a janela antes de contar: o frame que a fecha abre a próxima.
    _talvezResumir(agora);
    _framesCamera++;
  }

  /// A detecção terminou um frame.
  void frameDetectado() {
    if (!ligado) return;
    _framesDetectados++;
  }

  void tempo(EtapaPipeline etapa, Duration duracao) {
    if (!ligado) return;
    _tempos[etapa]!.add(duracao.inMicroseconds);
  }

  /// Duração de construção + desenho de um quadro da interface.
  void quadroInterface(Duration duracao) {
    if (!ligado) return;
    _quadrosInterface++;
    _quadrosInterfaceUs.add(duracao.inMicroseconds);
    if (duracao > const Duration(microseconds: 16700)) _quadrosLentos++;
  }

  void _talvezResumir(Duration agora) {
    final inicio = _inicioJanela!;
    final passou = agora - inicio;
    if (passou < janela) return;
    final s = passou.inMicroseconds / 1e6;
    final b = StringBuffer('[medir] ')
      ..write('camera=${(_framesCamera / s).toStringAsFixed(1)}fps ')
      ..write('(intervalo ${_ms(_mediana(_intervalosCameraUs))}) ')
      ..write('deteccao=${(_framesDetectados / s).toStringAsFixed(1)}fps');
    for (final e in EtapaPipeline.values) {
      final l = _tempos[e]!;
      if (l.isEmpty) continue;
      b.write(' ${e.name}=${_ms(_mediana(l))}/p90 ${_ms(_p90(l))}');
    }
    if (_quadrosInterface > 0) {
      final pct = 100 * _quadrosLentos / _quadrosInterface;
      b.write(
        ' ui=${(_quadrosInterface / s).toStringAsFixed(0)}q/s '
        'lentos=${pct.toStringAsFixed(0)}% '
        'p90=${_ms(_p90(_quadrosInterfaceUs))}',
      );
    }
    ultimoResumo = b.toString();
    _escrever(ultimoResumo!);
    _reiniciar(agora);
  }

  void _reiniciar(Duration agora) {
    _inicioJanela = agora;
    _framesCamera = 0;
    _framesDetectados = 0;
    _intervalosCameraUs.clear();
    for (final l in _tempos.values) {
      l.clear();
    }
    _quadrosInterface = 0;
    _quadrosLentos = 0;
    _quadrosInterfaceUs.clear();
  }

  static String _ms(int us) => '${(us / 1000).toStringAsFixed(1)}ms';

  static int _mediana(List<int> l) => _percentil(l, 0.5);
  static int _p90(List<int> l) => _percentil(l, 0.9);

  static int _percentil(List<int> l, double p) {
    if (l.isEmpty) return 0;
    final o = [...l]..sort();
    return o[math.min(o.length - 1, (p * o.length).floor())];
  }
}
