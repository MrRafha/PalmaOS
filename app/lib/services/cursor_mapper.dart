import 'dart:math' as math;
import 'dart:ui' show Offset, Size;

import '../config/gesture_config.dart';

/// Posição da ponta do indicador na tela quando a imagem da câmera cobre a
/// tela inteira (mesmo corte do preview em tela cheia, `BoxFit.cover`).
///
/// [imagemNorm] é o ponto normalizado (0–1) na imagem de tamanho [imagem];
/// devolve pixels de [tela], presos às bordas (o que foi cortado fica na
/// borda).
Offset coverParaTela(Offset imagemNorm, Size imagem, Size tela) {
  if (imagem.isEmpty || tela.isEmpty) return Offset.zero;
  final escala = math.max(
    tela.width / imagem.width,
    tela.height / imagem.height,
  );
  final largura = imagem.width * escala;
  final altura = imagem.height * escala;
  final x = imagemNorm.dx * largura - (largura - tela.width) / 2;
  final y = imagemNorm.dy * altura - (altura - tela.height) / 2;
  return Offset(x.clamp(0.0, tela.width), y.clamp(0.0, tela.height));
}

/// Filtro One Euro (Casiez et al., 2012) para um valor: passa-baixas cujo
/// corte sobe com a velocidade. Parado, tira o tremor; em movimento, quase
/// não atrasa.
class FiltroUmEuro {
  FiltroUmEuro({
    this.corteMinimo = GestureConfig.cursorCorteMinimo,
    this.beta = GestureConfig.cursorBeta,
    this.corteDerivada = GestureConfig.cursorCorteDerivada,
  });

  final double corteMinimo;
  final double beta;
  final double corteDerivada;

  double? _x;
  double _dx = 0;
  Duration? _t;

  static double _alfa(double corte, double dt) {
    final tau = 1 / (2 * math.pi * corte);
    return 1 / (1 + tau / dt);
  }

  double filtrar(double x, Duration t) {
    final anterior = _x;
    final tAnterior = _t;
    _t = t;
    if (anterior == null || tAnterior == null || t <= tAnterior) {
      _x = x;
      return x;
    }
    final dt = (t - tAnterior).inMicroseconds / 1e6;
    final derivada = (x - anterior) / dt;
    _dx += _alfa(corteDerivada, dt) * (derivada - _dx);
    final corte = corteMinimo + beta * _dx.abs();
    final filtrado = anterior + _alfa(corte, dt) * (x - anterior);
    _x = filtrado;
    return filtrado;
  }

  void reiniciar() {
    _x = null;
    _dx = 0;
    _t = null;
  }
}

/// Suaviza a ponta do indicador (normalizada na imagem, 0–1) e congela o
/// cursor no início da pinça. O mapeamento para a tela é feito por
/// [coverParaTela], no shell, que conhece o tamanho da tela.
class CursorMapper {
  final FiltroUmEuro _x = FiltroUmEuro();
  final FiltroUmEuro _y = FiltroUmEuro();

  Offset? _cursor;
  Duration? _congeladoAte;

  Offset? get cursor => _cursor;

  Offset atualizar(Offset indicadorImagem, Duration agora) {
    final congeladoAte = _congeladoAte;
    final atual = _cursor;
    if (atual != null && congeladoAte != null && agora < congeladoAte) {
      return atual;
    }
    _congeladoAte = null;
    final novo = Offset(
      _x.filtrar(indicadorImagem.dx, agora),
      _y.filtrar(indicadorImagem.dy, agora),
    );
    _cursor = novo;
    return novo;
  }

  void congelar(
    Duration agora, [
    Duration duracao = GestureConfig.congelarCursorNaPinca,
  ]) {
    _congeladoAte = agora + duracao;
  }

  /// Mão sumiu: o próximo cursor começa sem suavização.
  void reiniciar() {
    _cursor = null;
    _congeladoAte = null;
    _x.reiniciar();
    _y.reiniciar();
  }
}
