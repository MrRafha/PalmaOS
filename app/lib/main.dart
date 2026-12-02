import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'viewmodels/collection_viewmodel.dart';
import 'viewmodels/gesture_viewmodel.dart';
import 'viewmodels/hand_tracking_viewmodel.dart';
import 'viewmodels/lab_viewmodel.dart';
import 'views/apps/coleta_view.dart';
import 'views/apps/laboratorio_view.dart';
import 'views/debug/landmarks_debug_view.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Retrato por enquanto; o modo óculos (etapa 8) trata paisagem.
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const PalmaOSApp());
}

/// Raiz do app. Por enquanto, uma tela inicial com atalhos para a coleta de
/// dados e o debug.
class PalmaOSApp extends StatelessWidget {
  const PalmaOSApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PalmaOS',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.teal,
          brightness: Brightness.dark,
        ),
      ),
      home: const _TelaInicial(),
    );
  }
}

class _TelaInicial extends StatelessWidget {
  const _TelaInicial();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('✋', style: TextStyle(fontSize: 64)),
            const SizedBox(height: 16),
            const Text('PalmaOS', style: TextStyle(fontSize: 32)),
            const SizedBox(height: 8),
            const Text('Em construção'),
            const SizedBox(height: 32),
            FilledButton.icon(
              icon: const Icon(Icons.dataset),
              label: const Text('Coleta de dados'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => MultiProvider(
                    providers: [
                      ChangeNotifierProvider(
                        create: (_) => HandTrackingViewModel(),
                      ),
                      ChangeNotifierProvider(
                        create: (ctx) => CollectionViewModel(
                          ctx.read<HandTrackingViewModel>(),
                        ),
                      ),
                    ],
                    child: const ColetaView(),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.tonalIcon(
              icon: const Icon(Icons.science),
              label: const Text('Laboratório'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ChangeNotifierProvider(
                    create: (_) => LabViewModel(),
                    child: const LaboratorioView(),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              icon: const Icon(Icons.back_hand),
              label: const Text('Debug: pontos da mão'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  // O viewmodel vive só enquanto a tela de debug está aberta,
                  // assim a câmera é liberada ao voltar.
                  builder: (_) => MultiProvider(
                    providers: [
                      ChangeNotifierProvider(
                        create: (_) => HandTrackingViewModel(),
                      ),
                      ChangeNotifierProvider(
                        create: (ctx) => GestureViewModel(
                          ctx.read<HandTrackingViewModel>(),
                        ),
                      ),
                    ],
                    child: const LandmarksDebugView(),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
