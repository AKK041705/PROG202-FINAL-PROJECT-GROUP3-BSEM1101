import 'package:flutter_test/flutter_test.dart';

import 'package:salone_transport_hub/main.dart';
import 'package:salone_transport_hub/screens/splash_screen.dart';

void main() {
  testWidgets('Salone Transport Hub launches successfully', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const SaloneTransportHubApp());

    expect(find.byType(SplashScreen), findsOneWidget);
    await tester.tap(find.byType(SplashScreen));
    await tester.pumpAndSettle();

    expect(find.text('Salone Transport Hub'), findsOneWidget);
  });
}
