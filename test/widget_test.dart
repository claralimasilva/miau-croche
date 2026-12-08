import 'package:flutter_test/flutter_test.dart';
import 'package:miau_croche/main.dart';

void main() {
  testWidgets('exibe a tela inicial do Miau Crochê', (tester) async {
    await tester.pumpWidget(const MiauCrocheApp());
    await tester.pumpAndSettle();
    expect(find.text('Miau Crochê'), findsOneWidget);
    expect(find.text('Um ponto de cada vez.'), findsOneWidget);
  });
}
