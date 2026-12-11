import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'models/app_interno.dart';
import 'services/oculos_service.dart';
import 'viewmodels/gesture_viewmodel.dart';
import 'viewmodels/hand_tracking_viewmodel.dart';
import 'viewmodels/shell_viewmodel.dart';
import 'views/shell/shell_view.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // O PalmaOS é sempre na horizontal (também travado no AndroidManifest):
  // é a posição do celular no VR Box e a da câmera traseira vendo a mão.
  SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft]);
  runApp(const PalmaOSApp());
}

/// Raiz do app. Câmera, motor de gestos e shell são únicos e vivem o app
/// inteiro: todos os apps internos usam a mesma câmera.
class PalmaOSApp extends StatelessWidget {
  const PalmaOSApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => HandTrackingViewModel()),
        ChangeNotifierProvider(
          create: (ctx) => GestureViewModel(ctx.read<HandTrackingViewModel>()),
        ),
        ChangeNotifierProvider(create: _criarShell),
      ],
      child: MaterialApp(
        title: 'PalmaOS',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: Colors.teal,
            brightness: Brightness.dark,
          ),
        ),
        home: const ShellView(),
      ),
    );
  }
}

/// Shell ligado ao motor de gestos. Entrar no modo óculos liga tela cheia,
/// tela sempre ligada e brilho máximo.
ShellViewModel _criarShell(BuildContext context) {
  late final ShellViewModel shell;
  final oculos = OculosService(aoApertarVolume: () => shell.sairDoModoOculos());
  shell = ShellViewModel(
    aoMudarModo: (modo) => oculos.ativar(modo == ModoShell.oculos),
  )..conectar(context.read<GestureViewModel>());
  return shell;
}
