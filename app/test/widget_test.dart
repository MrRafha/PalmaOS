import 'package:flutter_test/flutter_test.dart';

import 'package:palmaos/main.dart';

void main() {
  testWidgets('tela inicial mostra o nome do app', (tester) async {
    await tester.pumpWidget(const PalmaOSApp());

    expect(find.text('PalmaOS'), findsOneWidget);
  });
}
