import 'package:flutter/material.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide Session;

import '../../core/session.dart';
import '../../services/trip_sync.dart';

class JourneyPayment extends StatefulWidget {
  const JourneyPayment({super.key, required this.ride});
  final Map<String, dynamic> ride;
  @override
  State<JourneyPayment> createState() => _JourneyPaymentState();
}

class _JourneyPaymentState extends State<JourneyPayment> {
  String method = 'Cash to driver';
  final agreed = TextEditingController();
  bool saving = false;
  String? error;
  @override
  void dispose() {
    agreed.dispose();
    super.dispose();
  }

  Future<void> report() async {
    final r = widget.ride;
    final amount =
        (r['amount'] as num?)?.toDouble() ??
        double.tryParse(agreed.text.trim());
    if (amount == null || !amount.isFinite || amount <= 0) {
      setState(() => error = 'Enter the fare agreed with your driver.');
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await Session.auth.client.rpc(
        'record_trip_payment',
        params: {'ride': r['id'], 'choice': method, 'agreed': amount},
      );
      await TripSync.instance.refresh();
      if (mounted) Navigator.pop(context, true);
    } on PostgrestException catch (e) {
      if (mounted) setState(() => error = e.message);
    } catch (_) {
      if (mounted)
        setState(
          () => error =
              'Check your connection and refresh the trip before retrying.',
        );
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.ride;
    return Scaffold(
      appBar: AppBar(title: const Text('Trip payment')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            r['amount'] == null
                ? 'Agreed fare'
                : "${r['currency']} ${r['amount']}",
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          Text("${r['pickup']} → ${r['destination']} · ${r['code']}"),
          Text("${r['mode']} · ${r['seats']} travelling"),
          if (r['amount'] == null)
            TextField(
              controller: agreed,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: "Agreed fare (${r['currency']})",
              ),
            ),
          const SizedBox(height: 24),
          const Text('How did you pay?'),
          Wrap(
            spacing: 8,
            children: [
              for (final m in ['Cash to driver', 'Orange Money', 'Afrimoney'])
                ChoiceChip(
                  label: Text(m),
                  selected: m == method,
                  onSelected: saving ? null : (_) => setState(() => method = m),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              method == 'Cash to driver'
                  ? 'After handing the fare to your driver, report it below.'
                  : 'Transfer the fare to your driver using $method first, then report the transfer here.',
            ),
          ),
          if (error != null)
            Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          FilledButton.icon(
            onPressed: saving ? null : report,
            icon: const Icon(Icons.payments_outlined),
            label: Text(saving ? 'Saving…' : 'I paid · request confirmation'),
          ),
          const Text(
            'Your driver confirms receipt. The app does not charge a card or debit your wallet.',
          ),
        ],
      ),
    );
  }
}

class JourneyReceipt extends StatelessWidget {
  const JourneyReceipt({super.key, required this.row});
  final Map<String, dynamic> row;
  String date(dynamic raw) =>
      DateTime.tryParse(raw?.toString() ?? '')
          ?.toLocal()
          .toString()
          .split('.')
          .first ??
      'Unavailable';
  @override
  Widget build(BuildContext context) {
    final confirmed = row['payment_status'] == 'confirmed';
    final fields = <String, String>{
      'Record number': "PAY-${row['receipt_id']}",
      'Trip': "${row['code']}",
      'Amount':
          "${row['currency']} ${(row['amount'] as num).toStringAsFixed(2)}",
      'Status': "${row['payment_status']}",
      'Recorded on': date(row['paid_at']),
      if (row['confirmed_at'] != null)
        'Confirmed on': date(row['confirmed_at']),
      'Passenger': "${row['passenger_name'] ?? 'Unavailable'}",
      'From': "${row['pickup']}",
      'To': "${row['destination']}",
      'Transport': "${row['mode']}",
      'Payment method': "${row['paid']}",
    };
    final title = confirmed ? 'Payment receipt' : 'Payment record';
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('SALONE TRANSPORT HUB'),
                  Text(confirmed ? 'Total paid' : 'Amount recorded'),
                  Text(
                    fields['Amount']!,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const Divider(),
                  for (final field in fields.entries)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(field.key),
                      subtitle: SelectableText(field.value),
                    ),
                ],
              ),
            ),
          ),
          FilledButton.icon(
            icon: const Icon(Icons.ios_share),
            label: const Text('Export PDF'),
            onPressed: () async {
              try {
                final doc = pw.Document();
                doc.addPage(
                  pw.MultiPage(
                    build: (_) => [
                      pw.Header(text: 'Salone Transport Hub'),
                      pw.Text(title),
                      pw.SizedBox(height: 16),
                      for (final field in fields.entries)
                        pw.Padding(
                          padding: const pw.EdgeInsets.only(bottom: 7),
                          child: pw.Text('${field.key}: ${field.value}'),
                        ),
                    ],
                  ),
                );
                await Printing.sharePdf(
                  bytes: await doc.save(),
                  filename: "Salone-PAY-${row['receipt_id']}.pdf",
                );
              } catch (_) {
                if (context.mounted)
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Could not export the PDF. Please retry.'),
                    ),
                  );
              }
            },
          ),
        ],
      ),
    );
  }
}
