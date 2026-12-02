import 'dart:ui' show Offset;

import '../config/gesture_config.dart';

/// Converte a ponta do indicador (normalizada na imagem da câmera, 0–1) na
/// posição do cursor (normalizada na tela, 0–1).
///
/// - Só a área central ([areaAtiva] da imagem) é mapeada para a tela
///   inteira; fora dela o cursor fica preso na borda.
/// - Média móvel exponencial ([alfa] = peso do frame novo) contra tremidas.
/// - [congelar] segura o cursor parado por um tempo (início da pinça).
class CursorMapper {
  CursorMapper({
    this.areaAtiva = GestureConfig.areaAtivaCursor,
    this.alfa = GestureConfig.emaCursor,
  });

  final double areaAtiva;
  final double alfa;

  Offset? _cursor;
  Duration? _congeladoAte;

  Offset? get cursor => _cursor;

  /// Mapeamento sem suavização: área ativa → tela, preso às bordas.
  Offset mapear(Offset imagem) {
    final margem = (1 - areaAtiva) / 2;
    double ajusta(double v) => ((v - margem) / areaAtiva).clamp(0.0, 1.0);
    return Offset(ajusta(imagem.dx), ajusta(imagem.dy));
  }

  Offset atualizar(Offset indicadorImagem, Duration agora) {
    final congeladoAte = _congeladoAte;
    final atual = _cursor;
    if (atual != null && congeladoAte != null && agora < congeladoAte) {
      return atual;
    }
    _congeladoAte = null;
    final alvo = mapear(indicadorImagem);
    final novo = atual == null ? alvo : atual + (alvo - atual) * alfa;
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
  }
}
