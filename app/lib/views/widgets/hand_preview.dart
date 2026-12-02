import 'package:camera/camera.dart';
import 'package:flutter/services.dart' show DeviceOrientation;
import 'package:flutter_litert/flutter_litert.dart' show CoverFitTransform;
import 'package:hand_detection/hand_detection.dart'
    show handLandmarkConnections;
import 'package:material_ui/material_ui.dart';

import '../../models/hand_frame.dart';

/// `true` quando a captura está travada em paisagem (modo óculos).
bool previewEmPaisagem(CameraController controller) {
  final o =
      controller.value.lockedCaptureOrientation ??
      controller.value.deviceOrientation;
  return o == DeviceOrientation.landscapeLeft ||
      o == DeviceOrientation.landscapeRight;
}

/// Câmera em tela cheia (corte `BoxFit.cover`) com os pontos da mão. É o
/// mesmo corte usado para pôr o cursor na tela (`coverParaTela`), então o
/// cursor fica sobre o dedo.
class CameraFundo extends StatelessWidget {
  const CameraFundo({
    super.key,
    required this.controller,
    required this.frame,
    required this.espelhar,
  });

  final CameraController controller;
  final HandFrame? frame;
  final bool espelhar;

  @override
  Widget build(BuildContext context) {
    final tamanho = controller.value.previewSize;
    if (tamanho == null) return const SizedBox.expand();
    return SizedBox.expand(
      child: ClipRect(
        child: FittedBox(
          fit: BoxFit.cover,
          // previewSize vem em paisagem; em retrato, inverte.
          child: SizedBox(
            width: previewEmPaisagem(controller)
                ? tamanho.width
                : tamanho.height,
            height: previewEmPaisagem(controller)
                ? tamanho.height
                : tamanho.width,
            child: HandPreview(
              controller: controller,
              frame: frame,
              espelhar: espelhar,
            ),
          ),
        ),
      ),
    );
  }
}

/// Preview da câmera em retrato com o esqueleto da mão desenhado por cima.
class HandPreview extends StatelessWidget {
  const HandPreview({
    super.key,
    required this.controller,
    required this.frame,
    required this.espelhar,
  });

  final CameraController controller;
  final HandFrame? frame;

  /// `true` na câmera frontal: o preview vem espelhado e os pontos não.
  final bool espelhar;

  @override
  Widget build(BuildContext context) {
    // aspectRatio do controller é largura/altura do sensor (paisagem);
    // em retrato o preview fica com o inverso.
    final aspecto = previewEmPaisagem(controller)
        ? controller.value.aspectRatio
        : 1 / controller.value.aspectRatio;
    return AspectRatio(
      aspectRatio: aspecto,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CameraPreview(controller),
          CustomPaint(
            painter: _PontosPainter(frame: frame, espelhar: espelhar),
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

    desenharMao(canvas, tela);
  }

  @override
  bool shouldRepaint(_PontosPainter old) =>
      old.frame != frame || old.espelhar != espelhar;
}

/// Desenha o esqueleto da mão já em coordenadas de tela: conexões, pontos,
/// pulso em vermelho e ponta do indicador em amarelo.
void desenharMao(Canvas canvas, List<Offset> tela) {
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
