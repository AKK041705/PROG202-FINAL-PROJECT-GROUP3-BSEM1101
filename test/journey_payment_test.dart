import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salone_transport_hub/screens/common/journey_payment.dart';

void main() {
  final ride = <String, dynamic>{
    'id': 1,
    'code': 'REQ-1',
    'receipt_id': 7,
    'seats': 3,
    'mode': 'Kekeh',
    'passenger_name': 'Amina Kamara',
    'currency': 'NLe',
    'amount': 36,
    'pickup': 'Lumley',
    'destination': 'Wilberforce',
    'paid_at': '2026-12-08T02:09:00Z',
    'paid': 'Orange Money',
    'payment_status': 'reported; awaiting driver confirmation',
  };
  testWidgets('Passenger can select an external wallet for the recorded fare', (
    tester,
  ) async {
    await tester.pumpWidget(MaterialApp(home: JourneyPayment(ride: ride)));
    await tester.tap(find.text('Orange Money'));
    await tester.pump();
    expect(
      find.textContaining(
        'Transfer the fare to your driver using Orange Money',
      ),
      findsOneWidget,
    );
    expect(find.text('NLe 36'), findsOneWidget);
  });
  testWidgets('Pending payments do not display a confirmed receipt', (
    tester,
  ) async {
    await tester.pumpWidget(MaterialApp(home: JourneyReceipt(row: ride)));
    expect(find.text('Payment record'), findsOneWidget);
    expect(find.text('Total paid'), findsNothing);
    await tester.pumpWidget(
      MaterialApp(
        home: JourneyReceipt(row: {...ride, 'payment_status': 'confirmed'}),
      ),
    );
    expect(find.text('Payment receipt'), findsOneWidget);
    expect(find.text('Total paid'), findsOneWidget);
  });
}
