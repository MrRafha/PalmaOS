import 'dart:ui' show FrameTiming;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/app_interno.dart';
import '../../viewmodels/camera_app_viewmodel.dart';
import '../../viewmodels/camera_nativa_viewmodel.dart';
import '../../viewmodels/collection_viewmodel.dart';
import '../../viewmodels/galeria_viewmodel.dart';
import '../../viewmodels/hand_tracking_viewmodel.dart';
import '../../viewmodels/lab_viewmodel.dart';
import '../../viewmodels/shell_viewmodel.dart';
import '../apps/camera_view.dart';
import '../apps/coleta_view.dart';
import '../apps/galeria_view.dart';
import '../apps/laboratorio_view.dart';
import '../apps/oculos_view.dart';
import '../apps/sobre_view.dart';
import '../debug/camera_nativa_view.dart';
import '../debug/landmarks_debug_view.dart';
import '../widgets/cursor_overlay.dart';
import '../widgets/hand_preview.dart';
import '../widgets/olho.dart';
import 'home_view.dart';

/// Moldura do PalmaOS.
///
/// - Modo suporte: um "olho" na tela inteira.
/// - Modo óculos: tela em paisagem dividida ao meio, com o mesmo conteúdo
///   desenhado nas duas metades. Os viewmodels dos apps ficam num escopo
///   acima dos dois olhos, então as duas cópias mostram o mesmo estado; só
///   o olho esquerdo registra alvos e recebe os gestos.
///
/// Liga a câmera ao abrir e a solta quando o app vai para segundo plano.
class ShellView extends StatefulWidget {
  const ShellView({super.key});

  @override
  State<ShellView> createState() => _ShellViewState();
}

class _ShellViewState extends State<ShellView> with WidgetsBindingObserver {
  late final HandTrackingViewModel _rastreamento = context
      .read<HandTrackingViewModel>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _rastreamento.iniciar());
    WidgetsBinding.instance.addTimingsCallback(_aoMedirQuadros);
  }

  /// Tempo de cada quadro da interface, para o medidor de desempenho. Conta
  /// a etapa mais lenta (construção na thread da interface ou desenho na de
  /// raster), que é o que faz o quadro passar de 16,7 ms.
  void _aoMedirQuadros(List<FrameTiming> quadros) {
    for (final q in quadros) {
      final pior = q.buildDuration > q.rasterDuration
          ? q.buildDuration
          : q.rasterDuration;
      _rastreamento.medidor.quadroInterface(pior);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeTimingsCallback(_aoMedirQuadros);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    // `paused`: outro app na frente (inclusive a câmera do sistema aberta
    // pelo Laboratório), que pode precisar da câmera.
    switch (estado) {
      case AppLifecycleState.paused:
        _rastreamento.pausar();
      case AppLifecycleState.resumed:
        _rastreamento.retomar();
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    // Só troca de app/modo e os ajustes do óculos reconstroem a moldura;
    // cursor e foco mudam a cada frame e ficam no CursorOverlay e nos
    // HoverTargets.
    final shell = Provider.of<ShellViewModel>(context, listen: false);
    final app = context.select<ShellViewModel, AppInterno?>((s) => s.appAtual);
    final oculos = context.select<ShellViewModel, bool>((s) => s.oculos);
    final margem = context.select<ShellViewModel, double>((s) => s.margemOlho);
    final ipd = context.select<ShellViewModel, double>((s) => s.ajusteIpd);

    return PopScope(
      canPop: app == null && !oculos,
      // Botão "voltar" do Android = gesto voltar (toque continua valendo);
      // na home do modo óculos, sai do modo óculos.
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (app == null && oculos) {
          shell.sairDoModoOculos();
        } else {
          shell.voltar();
        }
      },
      child: ColoredBox(
        color: Colors.black,
        child: _EscopoDoApp(
          // Viewmodel novo a cada app aberto.
          key: ValueKey(app),
          app: app,
          child: LayoutBuilder(
            builder: (context, c) {
              final tela = c.biggest;
              if (!oculos) {
                shell
                  ..tamanhoTela = tela
                  ..origemOlho = Offset.zero;
                return Olho(
                  primario: true,
                  origem: Offset.zero,
                  child: _Conteudo(app: app),
                );
              }
              // Cada olho ocupa metade da largura, menos a margem; o ajuste
              // de IPD afasta (+) ou aproxima (−) as metades do centro.
              final metade = tela.width / 2;
              final olho = Size(
                (metade - 2 * margem).clamp(100.0, metade),
                (tela.height - 2 * margem).clamp(100.0, tela.height),
              );
              final esquerdo = Offset(
                (margem - ipd).clamp(0.0, metade - olho.width),
                (tela.height - olho.height) / 2,
              );
              final direito = Offset(
                (metade + margem + ipd).clamp(metade, tela.width - olho.width),
                esquerdo.dy,
              );
              shell
                ..tamanhoTela = olho
                ..origemOlho = esquerdo;
              return Stack(
                children: [
                  for (final (origem, primario) in [
                    (esquerdo, true),
                    (direito, false),
                  ])
                    Positioned(
                      left: origem.dx,
                      top: origem.dy,
                      width: olho.width,
                      height: olho.height,
                      child: _UmOlho(
                        origem: origem,
                        primario: primario,
                        tamanho: olho,
                        child: _Conteudo(app: app),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Um olho no modo óculos: a interface acha que a tela é só esta área.
class _UmOlho extends StatelessWidget {
  const _UmOlho({
    required this.origem,
    required this.primario,
    required this.tamanho,
    required this.child,
  });

  final Offset origem;
  final bool primario;
  final Size tamanho;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(
        size: tamanho,
        padding: EdgeInsets.zero,
        viewPadding: EdgeInsets.zero,
        viewInsets: EdgeInsets.zero,
      ),
      child: Olho(
        primario: primario,
        origem: origem,
        child: ClipRect(child: child),
      ),
    );
  }
}

/// Viewmodels do app aberto, criados uma vez para os dois olhos.
class _EscopoDoApp extends StatelessWidget {
  const _EscopoDoApp({super.key, required this.app, required this.child});

  final AppInterno? app;
  final Widget child;

  @override
  Widget build(BuildContext context) => switch (app) {
    AppInterno.galeria => ChangeNotifierProvider(
      create: (_) => GaleriaViewModel()..carregar(),
      child: child,
    ),
    AppInterno.camera => ChangeNotifierProvider(
      create: (ctx) => CameraAppViewModel(ctx.read<HandTrackingViewModel>()),
      child: child,
    ),
    AppInterno.laboratorio => ChangeNotifierProvider(
      create: (_) => LabViewModel(),
      child: child,
    ),
    AppInterno.coleta => ChangeNotifierProvider(
      create: (ctx) => CollectionViewModel(ctx.read<HandTrackingViewModel>()),
      child: child,
    ),
    AppInterno.cameraNativa => ChangeNotifierProvider(
      create: (_) => CameraNativaViewModel(),
      child: child,
    ),
    AppInterno.oculos ||
    AppInterno.sobre ||
    AppInterno.pontos ||
    null => child,
  };
}

/// O que aparece num olho: home (com a câmera de fundo) ou o app aberto,
/// miniatura da câmera e a camada do cursor.
class _Conteudo extends StatelessWidget {
  const _Conteudo({required this.app});

  final AppInterno? app;

  @override
  Widget build(BuildContext context) {
    final app = this.app;
    return Stack(
      fit: StackFit.expand,
      children: [
        // Na home, a câmera fica de fundo (passthrough): o cursor aparece
        // sobre o dedo.
        if (app == null) ...[
          const _FundoCamera(),
          const ColoredBox(color: Colors.black38),
          const HomeView(),
        ] else
          _viewDoApp(app),
        if (app != null && !app.mostraCamera)
          const Positioned(right: 12, bottom: 12, child: _MiniCamera()),
        const CursorOverlay(),
      ],
    );
  }

  static Widget _viewDoApp(AppInterno app) => switch (app) {
    AppInterno.galeria => const GaleriaView(),
    AppInterno.camera => const CameraView(),
    AppInterno.oculos => const OculosView(),
    AppInterno.laboratorio => const LaboratorioView(),
    AppInterno.sobre => const SobreView(),
    AppInterno.coleta => const ColetaView(),
    AppInterno.pontos => const LandmarksDebugView(),
    AppInterno.cameraNativa => const CameraNativaView(),
  };
}

/// Miniatura da câmera com os pontos, para o usuário ver se a mão está
/// enquadrada.
class _MiniCamera extends StatelessWidget {
  const _MiniCamera();

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<HandTrackingViewModel>();
    final controller = vm.cameraController;
    if (controller == null || !controller.value.isInitialized) {
      return const SizedBox.shrink();
    }
    return IgnorePointer(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          width: 140,
          child: HandPreview(
            controller: controller,
            frame: vm.frame,
            espelhar: vm.isFrontal,
          ),
        ),
      ),
    );
  }
}

class _FundoCamera extends StatelessWidget {
  const _FundoCamera();

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<HandTrackingViewModel>();
    final controller = vm.cameraController;
    if (controller == null || !controller.value.isInitialized) {
      return const ColoredBox(color: Colors.black);
    }
    return CameraFundo(
      controller: controller,
      frame: vm.frame,
      espelhar: vm.isFrontal,
    );
  }
}
