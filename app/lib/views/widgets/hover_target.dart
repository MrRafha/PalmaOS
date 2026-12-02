import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../viewmodels/shell_viewmodel.dart';
import 'olho.dart';

/// Área que reage ao cursor de gestos e ao toque: destaca quando o cursor
/// está em cima e chama [aoAcionar] no `clicar` (ou no toque).
///
/// Registra-se no [ShellViewModel]; a área é lida na hora do teste, então
/// continua certa quando a página rola. No modo óculos só o olho principal
/// se registra; no outro olho o alvo destaca quando ocupa a mesma posição
/// (relativa ao olho) do alvo em foco.
class HoverTarget extends StatefulWidget {
  const HoverTarget({
    super.key,
    required this.aoAcionar,
    required this.child,
    this.raio = 16,
  });

  final VoidCallback? aoAcionar;
  final Widget child;
  final double raio;

  @override
  State<HoverTarget> createState() => _HoverTargetState();
}

class _HoverTargetState extends State<HoverTarget> implements AlvoHover {
  ShellViewModel? _shell;

  Olho? _olho;

  bool get _primario => _olho?.primario ?? true;

  bool _registrado = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Também é chamado a cada notificação do shell (por causa do `select`
    // no build): só registra de novo se o shell ou o olho mudaram, senão
    // remover o alvo apagaria o foco que acabou de ser definido.
    _olho = Olho.of(context);
    final shell = context.read<ShellViewModel>();
    final registrar = _primario;
    if (identical(shell, _shell) && registrar == _registrado) return;
    if (_registrado) _shell?.removerAlvo(this);
    _shell = shell;
    _registrado = registrar;
    if (registrar) shell.registrarAlvo(this);
  }

  @override
  void dispose() {
    if (_registrado) _shell?.removerAlvo(this);
    super.dispose();
  }

  @override
  Rect? get area => widget.aoAcionar == null ? null : _areaNaTela();

  Rect? _areaNaTela() {
    if (!mounted) return null;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  /// Olho secundário: destaca se está no mesmo lugar do alvo em foco.
  bool _espelhaFoco(ShellViewModel s) {
    final foco = s.focoLocal;
    final minha = _areaNaTela()?.shift(-(_olho?.origem ?? Offset.zero));
    if (foco == null || minha == null) return false;
    return (minha.center - foco.center).distance < 2 &&
        (minha.width - foco.width).abs() < 2;
  }

  @override
  void acionar() => widget.aoAcionar?.call();

  @override
  Widget build(BuildContext context) {
    final emFoco = context.select<ShellViewModel, bool>(
      (s) => _primario ? identical(s.emFoco, this) : _espelhaFoco(s),
    );
    final cores = Theme.of(context).colorScheme;
    return AnimatedScale(
      scale: emFoco ? 1.06 : 1,
      duration: const Duration(milliseconds: 120),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(widget.raio),
          border: Border.all(
            color: emFoco ? cores.primary : Colors.transparent,
            width: 3,
          ),
          color: emFoco ? cores.primary.withValues(alpha: 0.15) : null,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(widget.raio),
            onTap: widget.aoAcionar,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// Registra um [ReceptorGestos] enquanto este widget estiver na tela.
class ReceptorDeGestos extends StatefulWidget {
  const ReceptorDeGestos({
    super.key,
    required this.receptor,
    required this.child,
  });

  final ReceptorGestos receptor;
  final Widget child;

  @override
  State<ReceptorDeGestos> createState() => _ReceptorDeGestosState();
}

class _ReceptorDeGestosState extends State<ReceptorDeGestos> {
  late final ShellViewModel _shell = context.read<ShellViewModel>();
  late ReceptorGestos _atual;

  /// No olho secundário (modo óculos) não registra: os comandos vão só
  /// para o principal, e o secundário espelha o estado pelos viewmodels.
  late final bool _primario = Olho.primarioSemDependencia(context);

  @override
  void initState() {
    super.initState();
    _atual = widget.receptor;
    if (_primario) _shell.registrarReceptor(_atual);
  }

  @override
  void didUpdateWidget(ReceptorDeGestos old) {
    super.didUpdateWidget(old);
    if (_primario && !identical(old.receptor, widget.receptor)) {
      _shell.substituirReceptor(_atual, widget.receptor);
      _atual = widget.receptor;
    }
  }

  @override
  void dispose() {
    if (_primario) _shell.removerReceptor(_atual);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
