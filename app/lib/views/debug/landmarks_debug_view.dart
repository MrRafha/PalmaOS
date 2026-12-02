import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../viewmodels/gesture_viewmodel.dart';
import '../../viewmodels/hand_tracking_viewmodel.dart';
import '../widgets/hand_preview.dart';
import '../widgets/pose_widgets.dart';

/// Tela de debug da etapa 1: preview da câmera com os 21 pontos da mão por
/// cima, fps de detecção e botão de trocar câmera.
class LandmarksDebugView extends StatefulWidget {
  const LandmarksDebugView({super.key});

  @override
  State<LandmarksDebugView> createState() => _LandmarksDebugViewState();
}

class _LandmarksDebugViewState extends State<LandmarksDebugView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<HandTrackingViewModel>().iniciar();
    });
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<HandTrackingViewModel>();
    final gestos = context.watch<GestureViewModel>();
    final controller = vm.cameraController;

    return Scaffold(
      backgroundColor: Colors.black,
      body: switch (vm.estado) {
        EstadoRastreamento.erro => _Mensagem(
          texto: vm.erro ?? 'Erro desconhecido',
          acao: vm.iniciar,
        ),
        _ when controller == null || !controller.value.isInitialized =>
          const Center(child: CircularProgressIndicator()),
        _ => Stack(
          children: [
            Center(
              child: HandPreview(
                controller: controller,
                frame: vm.frame,
                espelhar: vm.isFrontal,
              ),
            ),
            Positioned(
              top: MediaQuery.paddingOf(context).top + 8,
              left: 8,
              child: _PainelInfo(vm: vm),
            ),
            Positioned(
              top: MediaQuery.paddingOf(context).top + 8,
              right: 8,
              child: _LogComandos(gestos: gestos),
            ),
            if (gestos.cursor case final cursor?)
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(painter: _CursorPainter(cursor)),
                ),
              ),
            if (vm.frame?.pose case final pose?)
              Positioned(
                left: 16,
                bottom: 24,
                child: PoseEtiqueta(resultado: pose),
              ),
          ],
        ),
      },
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          FloatingActionButton.extended(
            heroTag: 'motor',
            onPressed: vm.ocupado ? null : vm.alternarMotor,
            icon: const Icon(Icons.memory),
            label: Text(vm.usaGpu ? 'Usar CPU' : 'Usar GPU'),
          ),
          const SizedBox(height: 12),
          FloatingActionButton(
            heroTag: 'camera',
            onPressed: vm.podeTrocarCamera ? vm.trocarCamera : null,
            tooltip: 'Trocar câmera',
            child: const Icon(Icons.cameraswitch),
          ),
        ],
      ),
    );
  }
}

class _PainelInfo extends StatelessWidget {
  const _PainelInfo({required this.vm});

  final HandTrackingViewModel vm;

  @override
  Widget build(BuildContext context) {
    final frame = vm.frame;
    final tamanho = frame?.tamanhoImagem;
    final linhas = [
      '${vm.fps} fps  ·  ${vm.latenciaMs} ms',
      'Motor: ${vm.usaGpu ? 'GPU (CompiledModel)' : 'CPU (XNNPACK)'}'
          '${vm.ocupado ? '  …trocando' : ''}',
      'Câmera: ${vm.isFrontal ? 'frontal' : 'traseira'}'
          '  (sensor ${vm.sensorOrientation}°)',
      'Rotação: ${vm.rotacao?.name ?? 'nenhuma'}',
      if (tamanho != null)
        'Imagem: ${tamanho.width.toInt()}×${tamanho.height.toInt()}',
      frame == null
          ? 'Aguardando frame…'
          : frame.temMao
          ? 'Mão: ${(frame.score * 100).toStringAsFixed(0)}%'
          : 'Nenhuma mão',
      if (vm.erroClassificador != null) vm.erroClassificador!,
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black54,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Text(
          linhas.join('\n'),
          style: const TextStyle(
            color: Colors.white,
            fontFamily: 'monospace',
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}

class _Mensagem extends StatelessWidget {
  const _Mensagem({required this.texto, required this.acao});

  final String texto;
  final VoidCallback acao;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              texto,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white),
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: acao, child: const Text('Tentar de novo')),
          ],
        ),
      ),
    );
  }
}

/// Últimos comandos da máquina de estados, mais recente em cima.
class _LogComandos extends StatelessWidget {
  const _LogComandos({required this.gestos});

  final GestureViewModel gestos;

  @override
  Widget build(BuildContext context) {
    final linhas = [
      'Estado: ${gestos.estado.name}',
      'Pose estável: ${gestos.poseEstavel?.rotulo ?? '—'}',
      for (final (t, c) in gestos.log)
        '${(t.inMilliseconds / 1000).toStringAsFixed(1)}s  ${c.nome}',
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black54,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Text(
          linhas.join('\n'),
          style: const TextStyle(
            color: Colors.white,
            fontFamily: 'monospace',
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}

/// Cursor do motor de gestos, em coordenadas normalizadas da tela.
class _CursorPainter extends CustomPainter {
  _CursorPainter(this.cursor);

  final Offset cursor;

  @override
  void paint(Canvas canvas, Size size) {
    final centro = Offset(cursor.dx * size.width, cursor.dy * size.height);
    canvas
      ..drawCircle(centro, 18, Paint()..color = Colors.white70)
      ..drawCircle(
        centro,
        18,
        Paint()
          ..color = Colors.deepPurple
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4,
      );
  }

  @override
  bool shouldRepaint(_CursorPainter old) => old.cursor != cursor;
}
