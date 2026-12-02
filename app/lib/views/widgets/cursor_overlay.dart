import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/gesture_command.dart';
import '../../services/gesture_state_machine.dart' show EstadoGesto;
import '../../viewmodels/gesture_viewmodel.dart';
import '../../viewmodels/shell_viewmodel.dart';

/// Camada por cima de tudo: cursor, anel de progresso dos gestos de segurar
/// (voltar/início) e um aviso curto de cada comando. Não recebe toques.
class CursorOverlay extends StatelessWidget {
  const CursorOverlay({super.key});

  @override
  Widget build(BuildContext context) {
    final shell = context.watch<ShellViewModel>();
    final gestos = context.watch<GestureViewModel>();
    final paraSair = gestos.segurandoParaSair;
    // Com gestos pausados (coleta) só a saída do modo óculos aparece.
    if (shell.gestosPausados && !(paraSair && shell.oculos)) {
      return const SizedBox.shrink();
    }
    // Relativo ao olho: no modo óculos cada olho desenha o seu.
    final cursor = shell.gestosPausados ? null : shell.cursorLocal;
    // A segunda volta do punho (sair) só faz sentido no modo óculos.
    final progresso = paraSair && !shell.oculos
        ? null
        : gestos.progressoSegurar;

    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (progresso != null && progresso > 0.15)
            Center(
              child: _AnelSegurar(
                progresso: progresso,
                icone: switch (gestos.estado) {
                  _ when paraSair => Icons.exit_to_app,
                  EstadoGesto.maoAberta => Icons.arrow_back,
                  _ => Icons.home,
                },
              ),
            ),
          if (cursor != null)
            Positioned(
              left: cursor.dx - 20,
              top: cursor.dy - 20,
              child: _Cursor(
                destacado: shell.emFoco != null,
                // Pulsa a cada clique.
                pulso: shell.ultimoComando is Clicar
                    ? shell.sequenciaComando
                    : null,
              ),
            ),
          Positioned(
            top: MediaQuery.paddingOf(context).top + 12,
            left: 0,
            right: 0,
            child: Center(
              child: _AvisoComando(
                comando: shell.ultimoComando,
                sequencia: shell.sequenciaComando,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Cursor extends StatelessWidget {
  const _Cursor({required this.destacado, required this.pulso});

  final bool destacado;
  final int? pulso;

  @override
  Widget build(BuildContext context) {
    final cor = Theme.of(context).colorScheme.primary;
    return TweenAnimationBuilder<double>(
      // Chave nova a cada clique reinicia a animação.
      key: ValueKey(pulso),
      tween: Tween(begin: pulso == null ? 1 : 0.6, end: 1),
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOutBack,
      builder: (context, escala, _) => Transform.scale(
        scale: escala,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white.withValues(alpha: destacado ? 0.9 : 0.6),
            border: Border.all(color: cor, width: destacado ? 6 : 4),
            boxShadow: const [BoxShadow(blurRadius: 8, color: Colors.black45)],
          ),
        ),
      ),
    );
  }
}

class _AnelSegurar extends StatelessWidget {
  const _AnelSegurar({required this.progresso, required this.icone});

  final double progresso;
  final IconData icone;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 120,
      height: 120,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.black54,
      ),
      child: CustomPaint(
        painter: _ArcoPainter(
          progresso,
          Theme.of(context).colorScheme.primary,
        ),
        child: Icon(
          icone,
          size: 56,
          color: Colors.white,
        ),
      ),
    );
  }
}

class _ArcoPainter extends CustomPainter {
  _ArcoPainter(this.progresso, this.cor);

  final double progresso;
  final Color cor;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTWH(6, 6, size.width - 12, size.height - 12);
    canvas.drawArc(
      r,
      -math.pi / 2,
      2 * math.pi * progresso,
      false,
      Paint()
        ..color = cor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_ArcoPainter old) =>
      old.progresso != progresso || old.cor != cor;
}

/// Etiqueta que aparece e some a cada comando ("Clique", "Voltar"...).
class _AvisoComando extends StatelessWidget {
  const _AvisoComando({required this.comando, required this.sequencia});

  final GestureCommand? comando;
  final int sequencia;

  static String? _texto(GestureCommand? c) => switch (c) {
    Clicar() => 'Clique',
    Voltar() => '← Voltar',
    Inicio() => 'Início',
    SairOculos() => 'Saindo do modo óculos',
    ProximaPagina() => 'Próxima →',
    PaginaAnterior() => '← Anterior',
    InicioArrasto() => 'Arrastando',
    FimArrasto() => 'Soltou',
    Arrastar() || null => null,
  };

  @override
  Widget build(BuildContext context) {
    final texto = _texto(comando);
    if (texto == null) return const SizedBox.shrink();
    return TweenAnimationBuilder<double>(
      key: ValueKey(sequencia),
      tween: Tween(begin: 1, end: 0),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeIn,
      builder: (context, opacidade, child) =>
          Opacity(opacity: opacidade, child: child),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.primaryContainer,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
          child: Text(
            texto,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
  }
}
