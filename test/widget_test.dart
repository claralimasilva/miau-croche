import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:miau_croche/main.dart';

void main() {
  testWidgets('exibe a tela inicial do Miau Crochê', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MiauCrocheApp());
    await tester.pumpAndSettle();
    expect(find.text('Início'), findsOneWidget);
    expect(find.text('Um ponto de cada vez.'), findsOneWidget);
  });
}
