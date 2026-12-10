import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/app_interno.dart';
import '../../viewmodels/shell_viewmodel.dart';
import '../widgets/hover_target.dart';

/// Ícone de cada app interno.
IconData iconeDoApp(AppInterno app) => switch (app) {
  AppInterno.galeria => Icons.photo_library,
  AppInterno.camera => Icons.photo_camera,
  AppInterno.oculos => Icons.vrpano,
  AppInterno.laboratorio => Icons.science,
  AppInterno.sobre => Icons.back_hand,
  AppInterno.coleta => Icons.dataset,
  AppInterno.pontos => Icons.bug_report,
  AppInterno.cameraNativa => Icons.hd,
};

/// Tela inicial: grade paginada de apps, 2×2 por página, com ícones grandes
/// para o cursor de gestos acertar.
class HomeView extends StatefulWidget {
  const HomeView({super.key});

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  late final ShellViewModel _shell;
  late final PageController _paginas;
  late final ReceptorGestos _receptor;

  @override
  void initState() {
    super.initState();
    _shell = context.read<ShellViewModel>();
    _paginas = PageController(initialPage: _shell.paginaHome);
    // A página fica no ShellViewModel; cada cópia da home (uma por olho no
    // modo óculos) anima até ela.
    _receptor = ReceptorGestos(
      aoPaginar: (d) => _shell.irParaPaginaHome(_shell.paginaHome + d),
    );
  }

  void _seguirPagina(int pagina) {
    if (!_paginas.hasClients) return;
    if ((_paginas.page ?? pagina.toDouble()).round() == pagina) return;
    _paginas.animateToPage(
      pagina,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  @override
  void dispose() {
    _paginas.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pagina = context.select<ShellViewModel, int>((s) => s.paginaHome);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _seguirPagina(pagina);
    });
    final apps = AppInterno.values;
    return ReceptorDeGestos(
      receptor: _receptor,
      child: Scaffold(
        // Transparente: a câmera fica de fundo (ShellView).
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Column(
            children: [
              const SizedBox(height: 48), // espaço do aviso de comando
              const Text(
                'PalmaOS',
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _paginas,
                  itemCount: ShellViewModel.numPaginas,
                  onPageChanged: _shell.irParaPaginaHome,
                  itemBuilder: (context, p) {
                    final inicio = p * ShellViewModel.appsPorPagina;
                    final daPagina = apps
                        .skip(inicio)
                        .take(ShellViewModel.appsPorPagina)
                        .toList();
                    // 2×2 que cabe na altura disponível (no modo óculos
                    // cada olho é quase quadrado e bem mais baixo).
                    return LayoutBuilder(
                      builder: (context, c) {
                        const espaco = 16.0;
                        final largura = (c.maxWidth - espaco * 3) / 2;
                        final altura = (c.maxHeight - espaco * 3) / 2;
                        return GridView.count(
                          crossAxisCount: 2,
                          padding: const EdgeInsets.all(espaco),
                          mainAxisSpacing: espaco,
                          crossAxisSpacing: espaco,
                          childAspectRatio: altura > 0 ? largura / altura : 1,
                          physics: const NeverScrollableScrollPhysics(),
                          children: [
                            for (final app in daPagina) _IconeApp(app: app),
                          ],
                        );
                      },
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < ShellViewModel.numPaginas; i++)
                      Container(
                        margin: const EdgeInsets.all(6),
                        width: i == pagina ? 28 : 12,
                        height: 12,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(6),
                          color: i == pagina
                              ? Theme.of(context).colorScheme.primary
                              : Colors.white24,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IconeApp extends StatelessWidget {
  const _IconeApp({required this.app});

  final AppInterno app;

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    return HoverTarget(
      raio: 28,
      aoAcionar: () => context.read<ShellViewModel>().abrir(app),
      // Encolhe o ícone quando a célula é baixa (modo óculos).
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 88,
                height: 88,
                decoration: BoxDecoration(
                  color: cores.primaryContainer,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Icon(iconeDoApp(app), size: 52),
              ),
              const SizedBox(height: 10),
              Text(
                app.rotulo,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 18),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
