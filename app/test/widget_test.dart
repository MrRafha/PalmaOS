import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:palmaos/models/app_interno.dart';
import 'package:palmaos/models/gesture_command.dart';
import 'package:palmaos/viewmodels/shell_viewmodel.dart';
import 'package:palmaos/views/shell/home_view.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('home mostra os apps e abre o app tocado', (tester) async {
    final shell = ShellViewModel();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: shell,
        child: const MaterialApp(home: HomeView()),
      ),
    );

    expect(find.text('PalmaOS'), findsOneWidget);
    expect(find.text('Galeria'), findsOneWidget);

    // O toque continua funcionando.
    await tester.tap(find.text('Galeria'));
    expect(shell.appAtual, AppInterno.galeria);
  });

  testWidgets('cursor em cima do ícone destaca e o clique abre', (
    tester,
  ) async {
    final shell = ShellViewModel();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: shell,
        child: const MaterialApp(home: HomeView()),
      ),
    );

    final centro = tester.getCenter(find.text('Câmera'));
    shell.atualizarCursor(centro);
    await tester.pump();
    expect(shell.emFoco, isNotNull);

    shell.atualizarCursor(const Offset(1, 1)); // canto: nenhum alvo
    expect(shell.emFoco, isNull);

    shell.atualizarCursor(centro);
    shell.receberComando(const Clicar());
    expect(shell.appAtual, AppInterno.camera);
  });
}
