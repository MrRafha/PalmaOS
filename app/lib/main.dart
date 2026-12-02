import 'package:material_ui/material_ui.dart';

void main() {
  runApp(const PalmaOSApp());
}

/// Raiz do app. Por enquanto só uma tela inicial vazia (etapa 0).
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
      home: const Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('✋', style: TextStyle(fontSize: 64)),
              SizedBox(height: 16),
              Text('PalmaOS', style: TextStyle(fontSize: 32)),
              SizedBox(height: 8),
              Text('Em construção'),
            ],
          ),
        ),
      ),
    );
  }
}
