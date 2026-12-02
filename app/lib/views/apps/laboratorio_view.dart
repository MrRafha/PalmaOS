import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/hand_frame.dart';
import '../../viewmodels/lab_viewmodel.dart';
import '../widgets/hand_preview.dart';
import '../widgets/pose_widgets.dart';

/// Laboratório: tira uma foto ou escolhe da galeria e mostra a pose
/// reconhecida, os pontos da mão e a probabilidade de cada classe.
class LaboratorioView extends StatelessWidget {
  const LaboratorioView({super.key});

  @override
  Widget build(BuildContext context) {
    final lab = context.watch<LabViewModel>();
    final resultado = lab.resultado;
    final pose = resultado?.pose;

    return Scaffold(
      appBar: AppBar(title: const Text('Laboratório')),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: lab.foto == null
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'Tire uma foto da mão ou escolha uma da galeria.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : Stack(
                      fit: StackFit.expand,
                      children: [
                        ColoredBox(
                          color: Colors.black,
                          child: Image.memory(lab.foto!, fit: BoxFit.contain),
                        ),
                        if (resultado != null)
                          CustomPaint(painter: _FotoPainter(resultado)),
                        if (lab.processando)
                          const Center(child: CircularProgressIndicator()),
                      ],
                    ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (lab.erro != null)
                    Text(
                      lab.erro!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  if (resultado != null && !resultado.temMao)
                    const Text(
                      'Nenhuma mão encontrada na foto.',
                      textAlign: TextAlign.center,
                    ),
                  if (pose != null) ...[
                    Center(child: PoseEtiqueta(resultado: pose)),
                    const SizedBox(height: 8),
                    BarrasProbabilidade(resultado: pose),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: lab.processando
                              ? null
                              : () => lab.abrirFoto(OrigemFoto.camera),
                          icon: const Icon(Icons.photo_camera),
                          label: const Text('Câmera'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton.tonalIcon(
                          onPressed: lab.processando
                              ? null
                              : () => lab.abrirFoto(OrigemFoto.galeria),
                          icon: const Icon(Icons.photo_library),
                          label: const Text('Galeria'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Desenha os pontos sobre a foto mostrada com [BoxFit.contain].
class _FotoPainter extends CustomPainter {
  _FotoPainter(this.frame);

  final HandFrame frame;

  @override
  void paint(Canvas canvas, Size size) {
    final pontos = frame.pontos;
    if (pontos == null || pontos.length != 21) return;
    final img = frame.tamanhoImagem;
    final escala = (size.width / img.width) < (size.height / img.height)
        ? size.width / img.width
        : size.height / img.height;
    final dx = (size.width - img.width * escala) / 2;
    final dy = (size.height - img.height * escala) / 2;
    desenharMao(canvas, [
      for (final p in pontos) Offset(p.dx * escala + dx, p.dy * escala + dy),
    ]);
  }

  @override
  bool shouldRepaint(_FotoPainter old) => old.frame != frame;
}
