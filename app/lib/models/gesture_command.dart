import 'dart:ui' show Offset;

/// Comandos gerados pela máquina de estados de gestos (docs/gestos.md).
sealed class GestureCommand {
  const GestureCommand();

  /// Nome curto para log e testes.
  String get nome;

  @override
  String toString() => nome;
}

/// apontar → pinça curta → apontar.
final class Clicar extends GestureCommand {
  const Clicar();
  @override
  String get nome => 'clicar';
}

/// Pinça mantida além do tempo de clique.
final class InicioArrasto extends GestureCommand {
  const InicioArrasto();
  @override
  String get nome => 'inicioArrasto';
}

/// Movimento durante o arrasto. [delta] em unidades de tela normalizadas.
final class Arrastar extends GestureCommand {
  const Arrastar(this.delta);
  final Offset delta;
  @override
  String get nome => 'arrastar';
}

final class FimArrasto extends GestureCommand {
  const FimArrasto();
  @override
  String get nome => 'fimArrasto';
}

/// Mão aberta deslizando rápido para a direita (a página volta).
final class PaginaAnterior extends GestureCommand {
  const PaginaAnterior();
  @override
  String get nome => 'paginaAnterior';
}

/// Mão aberta deslizando rápido para a esquerda (como arrastar o dedo
/// para a esquerda na tela).
final class ProximaPagina extends GestureCommand {
  const ProximaPagina();
  @override
  String get nome => 'proximaPagina';
}

/// Mão aberta parada.
final class Voltar extends GestureCommand {
  const Voltar();
  @override
  String get nome => 'voltar';
}

/// Punho mantido.
final class Inicio extends GestureCommand {
  const Inicio();
  @override
  String get nome => 'inicio';
}

/// Punho mantido por mais tempo: sai do modo óculos.
final class SairOculos extends GestureCommand {
  const SairOculos();
  @override
  String get nome => 'sairOculos';
}
