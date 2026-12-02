import 'package:camera/camera.dart';
import 'package:flutter_litert/flutter_litert.dart' show CoverFitTransform;
import 'package:hand_detection/hand_detection.dart'
    show handLandmarkConnections;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/hand_frame.dart';
import '../../viewmodels/hand_tracking_viewmodel.dart';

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
            Center(child: _PreviewComPontos(vm: vm, controller: controller)),
            Positioned(
              top: MediaQuery.paddingOf(context).top + 8,
              left: 8,
              child: _PainelInfo(vm: vm),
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

class _PreviewComPontos extends StatelessWidget {
  const _PreviewComPontos({required this.vm, required this.controller});

  final HandTrackingViewModel vm;
  final CameraController controller;

  @override
  Widget build(BuildContext context) {
    // aspectRatio do controller é largura/altura do sensor (paisagem);
    // em retrato o preview fica com o inverso.
    final aspecto = 1 / controller.value.aspectRatio;
    return AspectRatio(
      aspectRatio: aspecto,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CameraPreview(controller),
          CustomPaint(
            painter: _PontosPainter(frame: vm.frame, espelhar: vm.isFrontal),
          ),
        ],
      ),
    );
  }
}

class _PontosPainter extends CustomPainter {
  _PontosPainter({required this.frame, required this.espelhar});

  final HandFrame? frame;

  /// O preview da câmera frontal vem espelhado; os pontos não.
  final bool espelhar;

  @override
  void paint(Canvas canvas, Size size) {
    final pontos = frame?.pontos;
    if (pontos == null || pontos.length != 21) return;

    final t = CoverFitTransform.cover(
      sourceWidth: frame!.tamanhoImagem.width,
      sourceHeight: frame!.tamanhoImagem.height,
      viewWidth: size.width,
      viewHeight: size.height,
      mirror: espelhar,
    );
    final tela = [for (final p in pontos) t.mapOffset(p)];

    final linha = Paint()
      ..color = Colors.tealAccent
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (final c in handLandmarkConnections) {
      canvas.drawLine(tela[c[0].index], tela[c[1].index], linha);
    }

    final ponto = Paint()..color = Colors.white;
    final pulso = Paint()..color = Colors.redAccent;
    final indicador = Paint()..color = Colors.amber;
    for (var i = 0; i < tela.length; i++) {
      final cor = switch (i) {
        0 => pulso,
        8 => indicador,
        _ => ponto,
      };
      canvas.drawCircle(tela[i], i == 0 || i == 8 ? 7 : 4.5, cor);
    }
  }

  @override
  bool shouldRepaint(_PontosPainter old) =>
      old.frame != frame || old.espelhar != espelhar;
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
