import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/hand_pose.dart';
import '../../viewmodels/collection_viewmodel.dart';
import '../../viewmodels/hand_tracking_viewmodel.dart';
import '../widgets/hand_preview.dart';

/// Modo de coleta (etapa 3): grava as features da mão em `features.csv` para
/// treinar o classificador no notebook (`MODO = "csv"`).
class ColetaView extends StatefulWidget {
  const ColetaView({super.key});

  @override
  State<ColetaView> createState() => _ColetaViewState();
}

class _ColetaViewState extends State<ColetaView> {
  final _pessoaController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<HandTrackingViewModel>().iniciar();
      context.read<CollectionViewModel>().carregar();
    });
  }

  Future<void> _confirmarNovo(CollectionViewModel coleta) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Começar dataset novo?'),
        content: Text(
          'As ${coleta.total} amostras atuais não são apagadas: o arquivo é '
          'guardado com a data no nome e a contagem volta a zero.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Começar do zero'),
          ),
        ],
      ),
    );
    if (ok == true) await coleta.comecarDatasetNovo();
  }

  @override
  void dispose() {
    _pessoaController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final coleta = context.watch<CollectionViewModel>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Coleta de dados'),
        actions: [
          IconButton(
            tooltip: 'Desfazer última gravação',
            onPressed: coleta.podeDesfazer ? coleta.desfazerUltima : null,
            icon: const Icon(Icons.undo),
          ),
          IconButton(
            tooltip: 'Exportar features.csv',
            onPressed: coleta.podeExportar ? coleta.exportar : null,
            icon: const Icon(Icons.share),
          ),
          IconButton(
            tooltip: 'Começar dataset novo',
            onPressed: coleta.podeExportar
                ? () => _confirmarNovo(coleta)
                : null,
            icon: const Icon(Icons.restart_alt),
          ),
        ],
      ),
      body: Column(
        children: [
          const Expanded(child: _AreaCamera()),
          _PainelControles(pessoaController: _pessoaController),
        ],
      ),
    );
  }
}

class _AreaCamera extends StatelessWidget {
  const _AreaCamera();

  @override
  Widget build(BuildContext context) {
    final rastreamento = context.watch<HandTrackingViewModel>();
    final coleta = context.watch<CollectionViewModel>();
    final controller = rastreamento.cameraController;

    if (rastreamento.estado == EstadoRastreamento.erro) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            rastreamento.erro ?? 'Erro na câmera',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    if (controller == null || !controller.value.isInitialized) {
      return const Center(child: CircularProgressIndicator());
    }

    return ColoredBox(
      color: Colors.black,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Center(
            child: HandPreview(
              controller: controller,
              frame: rastreamento.frame,
              espelhar: rastreamento.isFrontal,
            ),
          ),
          Positioned(
            top: 8,
            left: 8,
            child: _Etiqueta(
              rastreamento.frame?.temMao ?? false
                  ? '✋ mão detectada · ${rastreamento.fps} fps'
                  : 'sem mão · ${rastreamento.fps} fps',
            ),
          ),
          Positioned(
            top: 4,
            right: 4,
            child: IconButton.filledTonal(
              tooltip: 'Trocar câmera',
              onPressed: coleta.parado && rastreamento.podeTrocarCamera
                  ? rastreamento.trocarCamera
                  : null,
              icon: const Icon(Icons.cameraswitch),
            ),
          ),
          if (coleta.fase == FaseColeta.contagem)
            Center(
              child: Text(
                '${coleta.segundosRestantes}',
                style: const TextStyle(
                  fontSize: 120,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  shadows: [Shadow(blurRadius: 12)],
                ),
              ),
            ),
          if (coleta.fase == FaseColeta.gravando)
            Positioned(
              bottom: 12,
              left: 0,
              right: 0,
              child: Center(
                child: _Etiqueta(
                  '● Gravando "${coleta.pose.rotulo}" · '
                  '${coleta.segundosRestantes} s · '
                  '${coleta.amostrasNaSessao} amostras',
                  cor: Colors.red.shade700,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PainelControles extends StatelessWidget {
  const _PainelControles({required this.pessoaController});

  final TextEditingController pessoaController;

  @override
  Widget build(BuildContext context) {
    final coleta = context.watch<CollectionViewModel>();
    final tema = Theme.of(context);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (coleta.erro != null)
              Text(
                coleta.erro!,
                style: TextStyle(color: tema.colorScheme.error),
              ),
            TextField(
              controller: pessoaController,
              enabled: coleta.parado,
              onChanged: coleta.definirPessoa,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                labelText: 'Pessoa',
                hintText: 'apelido ou código, ex.: p01',
                isDense: true,
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final p in HandPose.values)
                  ChoiceChip(
                    label: Text('${p.rotulo} ${coleta.totalDaPose(p)}'),
                    selected: coleta.pose == p,
                    onSelected: coleta.parado
                        ? (_) => coleta.definirPose(p)
                        : null,
                  ),
              ],
            ),
            const SizedBox(height: 6),
            _TabelaContagem(coleta: coleta),
            const SizedBox(height: 8),
            _BotaoGravar(coleta: coleta),
            if (coleta.mensagem != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  coleta.mensagem!,
                  textAlign: TextAlign.center,
                  style: tema.textTheme.bodySmall,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TabelaContagem extends StatelessWidget {
  const _TabelaContagem({required this.coleta});

  final CollectionViewModel coleta;

  @override
  Widget build(BuildContext context) {
    final estilo = Theme.of(context).textTheme.bodySmall;
    final negrito = estilo?.copyWith(fontWeight: FontWeight.bold);

    Widget celula(String texto, {TextStyle? style}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Text(texto, textAlign: TextAlign.center, style: style ?? estilo),
    );

    return Table(
      children: [
        TableRow(
          children: [
            celula('', style: negrito),
            for (final p in HandPose.values) celula(p.rotulo, style: negrito),
          ],
        ),
        for (final c in CameraLado.values)
          TableRow(
            children: [
              celula(c.name, style: negrito),
              for (final p in HandPose.values)
                celula('${coleta.contagem(p, c)}'),
            ],
          ),
      ],
    );
  }
}

class _BotaoGravar extends StatelessWidget {
  const _BotaoGravar({required this.coleta});

  final CollectionViewModel coleta;

  @override
  Widget build(BuildContext context) {
    return switch (coleta.fase) {
      FaseColeta.parado => FilledButton.icon(
        onPressed: coleta.podeGravar ? coleta.gravar : null,
        icon: const Icon(Icons.fiber_manual_record),
        label: Text(
          coleta.pessoa.trim().isEmpty
              ? 'Digite o nome da pessoa'
              : 'Gravar "${coleta.pose.rotulo}" '
                    '(${coleta.cameraAtual.name})',
        ),
      ),
      FaseColeta.contagem || FaseColeta.gravando => FilledButton.tonalIcon(
        onPressed: coleta.cancelar,
        icon: const Icon(Icons.stop),
        label: const Text('Cancelar'),
      ),
      FaseColeta.salvando => const FilledButton(
        onPressed: null,
        child: Text('Salvando…'),
      ),
    };
  }
}

class _Etiqueta extends StatelessWidget {
  const _Etiqueta(this.texto, {this.cor = Colors.black54});

  final String texto;
  final Color cor;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: cor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Text(texto, style: const TextStyle(color: Colors.white)),
      ),
    );
  }
}
