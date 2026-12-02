import 'package:material_ui/material_ui.dart';

/// Diz a quem está dentro dele em qual olho a interface está sendo
/// desenhada. No modo óculos o shell é desenhado duas vezes; só o olho
/// [primario] (o esquerdo) registra alvos e receptores de gesto, e o outro
/// apenas espelha o mesmo estado. No modo suporte há um olho só, primário.
class Olho extends InheritedWidget {
  const Olho({
    super.key,
    required this.primario,
    required this.origem,
    required super.child,
  });

  final bool primario;

  /// Canto superior esquerdo deste olho na tela.
  final Offset origem;

  static Olho? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<Olho>();

  /// Para `initState` (não cria dependência). Sem [Olho] acima (testes),
  /// conta como primário.
  static bool primarioSemDependencia(BuildContext context) =>
      context.getInheritedWidgetOfExactType<Olho>()?.primario ?? true;

  @override
  bool updateShouldNotify(Olho old) =>
      old.primario != primario || old.origem != origem;
}
