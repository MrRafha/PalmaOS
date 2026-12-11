import 'package:flutter_litert/flutter_litert.dart' show CoverFitTransform;
import 'package:hand_detection/hand_detection.dart'
    show handLandmarkConnections;
import 'package:material_ui/material_ui.dart';

import '../../models/hand_frame.dart';
import '../../models/preview_camera.dart';

/// Câmera em tela cheia (corte `BoxFit.cover`) com os pontos da mão. É o
/// mesmo corte usado para pôr o cursor na tela (`coverParaTela`), então o
/// cursor fica sobre o dedo.
class CameraFundo extends StatelessWidget {
  const CameraFundo({super.key, required this.preview, required this.frame});

  final PreviewCamera preview;
  final HandFrame? frame;

  @override
  Widget build(BuildContext context) {
    final tela = preview.tamanhoNaTela;
    return SizedBox.expand(
      child: ClipRect(
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: tela.width,
            height: tela.height,
            child: HandPreview(preview: preview, frame: frame),
          ),
        ),
      ),
    );
  }
}

/// Imagem da câmera (textura do CameraX) com o esqueleto da mão por cima,
/// na proporção da imagem.
///
/// Preview e análise são 4:3 e têm o mesmo campo de visão, então os pontos,
/// que vêm da análise em baixa resolução, caem no lugar certo da imagem HD.
class HandPreview extends StatelessWidget {
  const HandPreview({super.key, required this.preview, required this.frame});

  final PreviewCamera preview;
  final HandFrame? frame;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: preview.aspecto,
      child: Stack(
        fit: StackFit.expand,
        children: [
          TexturaCamera(preview: preview),
          CustomPaint(
            painter: _PontosPainter(frame: frame, espelhar: preview.espelhar),
          ),
        ],
      ),
    );
  }
}

/// Só a textura da câmera, girada e espelhada como o usuário deve ver.
/// O `RepaintBoundary` isola a textura: o redesenho dos pontos a cada
/// detecção não obriga a recompor a imagem.
class TexturaCamera extends StatelessWidget {
  const TexturaCamera({super.key, required this.preview});

  final PreviewCamera preview;

  @override
  Widget build(BuildContext context) {
    final buffer = preview.tamanhoBuffer;
    return RepaintBoundary(
      child: FittedBox(
        fit: BoxFit.fill,
        child: Transform.flip(
          flipX: preview.espelhar,
          child: RotatedBox(
            quarterTurns: preview.quartosDeVolta,
            child: SizedBox(
              width: buffer.width,
              height: buffer.height,
              child: Texture(textureId: preview.textureId),
            ),
          ),
        ),
      ),
    );
  }
}

class _PontosPainter extends CustomPainter {
  _PontosPainter({required this.frame, required this.espelhar});

  final HandFrame? frame;

  /// A imagem da câmera frontal é espelhada; os pontos da análise não.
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
