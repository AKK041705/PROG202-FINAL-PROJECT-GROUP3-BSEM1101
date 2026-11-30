import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:salone_transport_hub/widgets/place_picker_field.dart';

void main() {
  testWidgets(
      'custom location requires a name and listed anchor, and rejects duplicates',
      (WidgetTester tester) async {
    final formKey = GlobalKey<FormState>();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Form(
            key: formKey,
            child: RouteLocationPickerField(
              label: 'Pickup',
              value: null,
              onChanged: (_) {},
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text("Can't find it? Enter a custom place"));
    await tester.pumpAndSettle();

    expect(formKey.currentState!.validate(), isFalse);
    await tester.pump();
    expect(find.text('Enter a custom place name'), findsOneWidget);
    expect(find.text('Choose a place'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, 'Lumley');
    expect(formKey.currentState!.validate(), isFalse);
    await tester.pump();
    expect(
      find.text(
        'This place is already listed. Choose it from the place list instead.',
      ),
      findsOneWidget,
    );
  });
}
