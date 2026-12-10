import '../../core/session.dart';

import 'dart:convert';

import 'package:flutter/material.dart';

class ActivityDetail extends StatelessWidget {
  const ActivityDetail({super.key, required this.entry});
  final Map<String, dynamic> entry;
  @override
  Widget build(BuildContext context) {
    final d = entry['details'] as Map? ?? {};
    final before = d['old_values'] as Map? ?? {};
    final after = d['new_values'] as Map? ?? {};
    final actor = entry['actor'] as Map?;
    final fields = {
      ...before.keys,
      ...after.keys,
    }.where((k) => jsonEncode(before[k]) != jsonEncode(after[k]));
    return Scaffold(
      appBar: AppBar(title: const Text('Activity details')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ListTile(
            title: Text("${entry['action']} · ${entry['table_name']}"),
            subtitle: Text("Record ${entry['record_id'] ?? 'unknown'}"),
          ),
          ListTile(
            title: const Text('Performed by'),
            subtitle: SelectableText(
              [
                actor?['full_name'],
                entry['actor_id'] ?? 'Actor unavailable',
              ].whereType<String>().join('\n'),
            ),
          ),
          ListTile(
            title: const Text('Time'),
            subtitle: Text(
              DateTime.parse(entry['created_at']).toLocal().toString(),
            ),
          ),
          const Divider(),
          for (final k in fields)
            ListTile(
              title: Text(k.toString()),
              subtitle: SelectableText(
                "${before[k] ?? '—'} → ${after[k] ?? '—'}",
              ),
            ),
          for (final e in d.entries.where(
            (e) => !['old_values', 'new_values'].contains(e.key),
          ))
            ListTile(
              title: Text(e.key.toString()),
              subtitle: SelectableText(e.value.toString()),
            ),
          if (d.isEmpty)
            const Text(
              'This historical entry contains no field-level details.',
            ),
        ],
      ),
    );
  }
}

class TransactionMonitor extends StatefulWidget {
  const TransactionMonitor({super.key});
  @override
  State<TransactionMonitor> createState() => _TransactionMonitorState();
}

class _TransactionMonitorState extends State<TransactionMonitor> {
  late Future<List<Map<String, dynamic>>> records = load();
  Future<List<Map<String, dynamic>>> load() async => await Session.auth.client
      .from('payments')
      .select(
        'payment_id,request_id,status,method,currency,amount,paid_at,confirmed_at',
      )
      .order('payment_id', ascending: false)
      .limit(100);
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Recent transactions'),
      actions: [
        IconButton(
          onPressed: () => setState(() => records = load()),
          icon: const Icon(Icons.refresh),
          tooltip: 'Refresh',
        ),
      ],
    ),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: records,
      builder: (context, s) {
        if (s.connectionState != ConnectionState.done)
          return const Center(child: CircularProgressIndicator());
        if (s.hasError)
          return const Center(
            child: Text('Could not load payments. Tap refresh to retry.'),
          );
        if (s.data!.isEmpty)
          return const Center(child: Text('No payment records yet.'));
        return ListView(
          children: [
            for (final r in s.data!)
              ListTile(
                leading: const Icon(Icons.receipt_long),
                title: Text(
                  "PAY-${r['payment_id']} · ${r['currency']} ${r['amount']}",
                ),
                subtitle: Text(
                  "REQ-${r['request_id']} · ${r['method']}\n${r['status']} · ${DateTime.parse(r['paid_at']).toLocal().toString().split('.').first}",
                ),
              ),
          ],
        );
      },
    ),
  );
}
