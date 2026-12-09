import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salone_transport_hub/screens/common/fares_screen.dart';
import 'package:salone_transport_hub/screens/passenger/request_transport_screen.dart';
import 'package:salone_transport_hub/state/app_state.dart';
import 'package:salone_transport_hub/widgets/fare_tile.dart';

void main() {
  testWidgets('Passenger carries a compared route into a booking', (tester) async {
    final state = AppState.instance;
    state.login('amina', '1234');
    addTearDown(state.logout);
    await tester.pumpWidget(const MaterialApp(home: FaresScreen(startOnCompare: true)));
    final option = find.widgetWithText(CompareCard, 'Kekeh');
    await tester.ensureVisible(option);
    await tester.tap(option);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Request this ride'));
    await tester.pumpAndSettle();
    final form = tester.widget<RequestTransportScreen>(find.byType(RequestTransportScreen));
    expect(form.pickup?.name, 'Lumley');
    expect(form.destination?.name, 'Wilberforce');
    expect(form.initialMode, 'Kekeh');
  });

  test('Removing a route fare requires an administrator and preserves flat fares', () {
    final state = AppState.instance;
    final original = state.tariffs.firstWhere((t) => t.mode == 'Kekeh' && t.matches('Lumley', 'Wilberforce'));
    final index = state.tariffs.indexOf(original);
    addTearDown(() {
      if (!state.tariffs.contains(original)) state.tariffs.insert(index, original);
      state.logout();
    });
    state.login('amina', '1234');
    expect(state.removeRouteFare(original), isFalse);
    state.login('admin', 'admin123');
    expect(state.removeRouteFare(state.tariffs.firstWhere((t) => t.isFlat)), isFalse);
    expect(state.removeRouteFare(original), isTrue);
    expect(state.tariffs.contains(original), isFalse);
  });
}
