import 'package:material_ui/material_ui.dart';

import '../../models/hand_pose.dart';
import '../../services/pose_classifier.dart';

/// Etiqueta grande com a pose e a confiança. Fica cinza abaixo do limiar.
class PoseEtiqueta extends StatelessWidget {
  const PoseEtiqueta({super.key, required this.resultado});

  final ResultadoPose resultado;

  @override
  Widget build(BuildContext context) {
    final ok = resultado.confiavel;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: ok ? Colors.teal.shade700 : Colors.grey.shade800,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Text(
          '${resultado.pose.rotulo}  '
          '${(resultado.confianca * 100).toStringAsFixed(0)}%'
          '${ok ? '' : '  (incerto)'}',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 26,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}

/// Uma barra por classe com a probabilidade.
class BarrasProbabilidade extends StatelessWidget {
  const BarrasProbabilidade({super.key, required this.resultado});

  final ResultadoPose resultado;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final pose in HandPose.values)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: [
                SizedBox(width: 72, child: Text(pose.rotulo)),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: resultado.probabilidades[pose.index],
                      minHeight: 14,
                      color: pose == resultado.pose
                          ? tema.colorScheme.primary
                          : tema.colorScheme.outline,
                    ),
                  ),
                ),
                SizedBox(
                  width: 52,
                  child: Text(
                    '${(resultado.probabilidades[pose.index] * 100).toStringAsFixed(1)}%',
                    textAlign: TextAlign.right,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
