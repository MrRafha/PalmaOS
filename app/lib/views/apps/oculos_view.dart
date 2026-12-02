import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/app_interno.dart';
import '../../viewmodels/shell_viewmodel.dart';
import '../widgets/hover_target.dart';

/// Entra e sai do modo óculos e ajusta as duas metades da tela às lentes.
class OculosView extends StatelessWidget {
  const OculosView({super.key});

  @override
  Widget build(BuildContext context) {
    final shell = context.watch<ShellViewModel>();
    final oculos = shell.oculos;

    return Scaffold(
      appBar: AppBar(title: const Text('Modo óculos')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 160),
        children: [
          HoverTarget(
            raio: 20,
            aoAcionar: () => shell.definirModo(
              oculos ? ModoShell.suporte : ModoShell.oculos,
            ),
            child: Container(
              height: 88,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(oculos ? Icons.exit_to_app : Icons.vrpano, size: 40),
                  const SizedBox(width: 12),
                  Text(
                    oculos ? 'Sair do modo óculos' : 'Entrar no modo óculos',
                    style: const TextStyle(fontSize: 22),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Coloque o celular no VR Box com a câmera traseira livre. '
            'Para sair: punho fechado por 3 s, botão de volume ou o botão '
            'acima.',
            style: TextStyle(fontSize: 16),
          ),
          const SizedBox(height: 24),
          _Ajuste(
            titulo: 'Margem de cada olho',
            valor: shell.margemOlho,
            minimo: 0,
            maximo: ShellViewModel.margemMaxima,
            aoMudar: shell.definirMargemOlho,
          ),
          _Ajuste(
            titulo: 'Distância entre os olhos (IPD)',
            valor: shell.ajusteIpd,
            minimo: -ShellViewModel.ajusteIpdMaximo,
            maximo: ShellViewModel.ajusteIpdMaximo,
            aoMudar: shell.definirAjusteIpd,
          ),
          const Text(
            'Ajuste até as duas imagens se juntarem numa só, sem forçar a '
            'vista. Os ajustes são pelo toque, antes de pôr o celular no '
            'óculos.',
            style: TextStyle(fontSize: 14),
          ),
          if (shell.appAtual == AppInterno.oculos && oculos) ...[
            const SizedBox(height: 16),
            const Text(
              'Você está no modo óculos.',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ],
        ],
      ),
    );
  }
}

class _Ajuste extends StatelessWidget {
  const _Ajuste({
    required this.titulo,
    required this.valor,
    required this.minimo,
    required this.maximo,
    required this.aoMudar,
  });

  final String titulo;
  final double valor;
  final double minimo;
  final double maximo;
  final ValueChanged<double> aoMudar;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('$titulo: ${valor.toStringAsFixed(0)} px'),
        Slider(value: valor, min: minimo, max: maximo, onChanged: aoMudar),
      ],
    );
  }
}
