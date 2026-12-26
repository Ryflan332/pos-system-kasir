import 'package:flutter_test/flutter_test.dart';
import 'package:pos_mobile_kasir/main.dart';

void main() {
  testWidgets('PosKasirApp renders smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const PosKasirApp());
    expect(find.byType(PosKasirApp), findsOneWidget);
  });
}
