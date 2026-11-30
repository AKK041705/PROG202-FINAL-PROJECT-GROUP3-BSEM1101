import 'package:flutter_test/flutter_test.dart';

import 'package:salone_transport_hub/data/fare_service.dart';
import 'package:salone_transport_hub/data/tariff_data.dart';

void main() {
  final tariffs = TariffData.seed();

  test('custom destination adds 3 km and skips a published route fare', () {
    final quote = FareService.quoteWithCustomEndpoints(
      'Kekeh',
      'Lumley',
      'Wilberforce',
      customPickup: false,
      customDestination: true,
    );

    expect(quote.amount, 13.0);
    expect(quote.source, 'Approximate simulated estimate');
    expect(FareService.requestTotal(quote, 'Kekeh', 2, 1), 39.0);
  });

  test('custom pickup adds 3 km and skips a published route fare', () {
    final quote = FareService.quoteWithCustomEndpoints(
      'Kekeh',
      'Lumley',
      'Wilberforce',
      customPickup: true,
      customDestination: false,
    );

    expect(quote.amount, 13.0);
    expect(quote.source, 'Approximate simulated estimate');
  });

  test('two custom endpoints each add 3 km', () {
    final quote = FareService.quoteWithCustomEndpoints(
      'Kekeh',
      'Lumley',
      'Wilberforce',
      customPickup: true,
      customDestination: true,
    );

    expect(quote.amount, 16.5);
    expect(quote.source, 'Approximate simulated estimate');
  });

  test('listed routes continue to use their existing published fare', () {
    final quote = FareService.quote(tariffs, 'Kekeh', 'Lumley', 'Wilberforce');

    expect(quote.amount, 12.0);
    expect(quote.source, 'Official price list');
    expect(quote.isSimulated, isFalse);
  });
}
