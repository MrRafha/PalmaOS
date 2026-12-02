import 'package:material_ui/material_ui.dart';

/// Cola dos gestos do PalmaOS.
class SobreView extends StatelessWidget {
  const SobreView({super.key});

  static const _gestos = [
    ('☝️', 'Apontar', 'Move o cursor (ponta do indicador)'),
    ('👌', 'Apontar → pinça rápida → apontar', 'Clique'),
    ('🤏', 'Pinça segurada', 'Arrasta e rola listas'),
    ('✋', 'Mão aberta parada 1 s', 'Voltar'),
    ('👋', 'Mão aberta passando rápido para o lado', 'Troca de página'),
    ('✊', 'Punho por 1,5 s', 'Volta para o início'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Gestos')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 140),
        children: [
          for (final (emoji, gesto, acao) in _gestos)
            ListTile(
              leading: Text(emoji, style: const TextStyle(fontSize: 36)),
              title: Text(gesto, style: const TextStyle(fontSize: 18)),
              subtitle: Text(acao, style: const TextStyle(fontSize: 16)),
            ),
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Mantenha a mão inteira dentro da miniatura da câmera, no canto '
              'da tela. O toque continua funcionando.',
              style: TextStyle(fontSize: 16),
            ),
          ),
        ],
      ),
    );
  }
}
