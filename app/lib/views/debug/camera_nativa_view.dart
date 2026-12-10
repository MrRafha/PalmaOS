import 'dart:ui' show FrameTiming;

import 'package:flutter_litert/flutter_litert.dart' show CoverFitTransform;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/hand_frame.dart';
import '../../viewmodels/camera_nativa_viewmodel.dart';
import '../../viewmodels/hand_tracking_viewmodel.dart';
import '../widgets/hand_preview.dart' show desenharMao;

/// Prova de conceito da câmera nativa (Etapa 8b, fase 1): preview HD numa
/// textura, pontos da mão vindos da análise em baixa resolução, fps da
/// câmera e da detecção.
///
/// Pausa o rastreamento principal ao abrir e o retoma ao sair, porque só um
/// dos dois pode usar a câmera.
class CameraNativaView extends StatefulWidget {
  const CameraNativaView({super.key});

  @override
  State<CameraNativaView> createState() => _CameraNativaViewState();
}

class _CameraNativaViewState extends State<CameraNativaView> {
  late final HandTrackingViewModel _rastreamento = context
      .read<HandTrackingViewModel>();
  late final CameraNativaViewModel _vm = context.read<CameraNativaViewModel>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addTimingsCallback(_aoMedirQuadros);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _rastreamento.pausar();
      if (mounted) await _vm.abrir();
    });
  }

  void _aoMedirQuadros(List<FrameTiming> quadros) {
    for (final q in quadros) {
      _vm.medidor.quadroInterface(
        q.buildDuration > q.rasterDuration ? q.buildDuration : q.rasterDuration,
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeTimingsCallback(_aoMedirQuadros);
    final rastreamento = _rastreamento;
    _vm.fechar().whenComplete(rastreamento.retomar);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<CameraNativaViewModel>();
    final info = vm.info;

    return Scaffold(
      backgroundColor: Colors.black,
      body: switch (vm.erro) {
        final erro? => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  erro,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: vm.abrir,
                  child: const Text('Tentar de novo'),
                ),
              ],
            ),
          ),
        ),
        null when info == null => const Center(
          child: CircularProgressIndicator(),
        ),
        _ => Stack(
          children: [
            _PreviewNativo(
              textureId: info!.textureId,
              tamanho: info.tamanhoPreview,
              quartosDeVolta: vm.quartosDeVolta,
              frame: vm.frame,
            ),
            Positioned(
              top: MediaQuery.paddingOf(context).top + 8,
              left: 8,
              right: 8,
              child: _PainelInfo(vm: vm),
            ),
          ],
        ),
      },
      floatingActionButton: FloatingActionButton(
        onPressed: vm.info == null ? null : vm.girarPreview,
        tooltip: 'Girar o preview 90°',
        child: const Icon(Icons.rotate_90_degrees_cw),
      ),
    );
  }
}

/// Textura da câmera em tela cheia (corte `BoxFit.cover`) com os pontos.
/// Preview e análise têm a mesma proporção (4:3) e o mesmo campo de visão,
/// então o mesmo corte serve para os dois.
class _PreviewNativo extends StatelessWidget {
  const _PreviewNativo({
    required this.textureId,
    required this.tamanho,
    required this.quartosDeVolta,
    required this.frame,
  });

  final int textureId;
  final Size tamanho;
  final int quartosDeVolta;
  final HandFrame? frame;

  @override
  Widget build(BuildContext context) {
    final deitado = quartosDeVolta.isOdd;
    final largura = deitado ? tamanho.height : tamanho.width;
    final altura = deitado ? tamanho.width : tamanho.height;
    return SizedBox.expand(
      child: ClipRect(
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: largura,
            height: altura,
            child: Stack(
              fit: StackFit.expand,
              children: [
                RotatedBox(
                  quarterTurns: quartosDeVolta,
                  child: SizedBox(
                    width: tamanho.width,
                    height: tamanho.height,
                    child: Texture(textureId: textureId),
                  ),
                ),
                CustomPaint(painter: _PontosPainter(frame)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PontosPainter extends CustomPainter {
  _PontosPainter(this.frame);

  final HandFrame? frame;

  @override
  void paint(Canvas canvas, Size size) {
    final pontos = frame?.pontos;
    if (pontos == null || pontos.length != 21) return;
    final t = CoverFitTransform.cover(
      sourceWidth: frame!.tamanhoImagem.width,
      sourceHeight: frame!.tamanhoImagem.height,
      viewWidth: size.width,
      viewHeight: size.height,
      mirror: false,
    );
    desenharMao(canvas, [for (final p in pontos) t.mapOffset(p)]);
  }

  @override
  bool shouldRepaint(_PontosPainter old) => old.frame != frame;
}

class _PainelInfo extends StatelessWidget {
  const _PainelInfo({required this.vm});

  final CameraNativaViewModel vm;

  @override
  Widget build(BuildContext context) {
    final info = vm.info!;
    final frame = vm.frame;
    String tam(Size s) => '${s.width.toInt()}×${s.height.toInt()}';
    final linhas = [
      'Câmera nativa (teste)',
      'Câmera: ${vm.fpsCamera.toStringAsFixed(1)} fps'
          '  (pedido ${info.fpsMin}–${info.fpsMax})',
      'Detecção: ${vm.fpsDeteccao} fps  ·  ${vm.latenciaMs} ms',
      'Preview ${tam(info.tamanhoPreview)}  ·  análise ${tam(info.tamanhoAnalise)}',
      'Sensor ${info.rotacaoSensor}°  ·  textura gira: '
          '${info.texturaGira ? 'sim' : 'não'}  ·  giro extra ${vm.giroExtra}',
      frame == null
          ? 'Aguardando frame…'
          : frame.temMao
          ? 'Mão: ${(frame.score * 100).toStringAsFixed(0)}%'
          : 'Nenhuma mão',
      ?vm.medidor.ultimoResumo,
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
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}
