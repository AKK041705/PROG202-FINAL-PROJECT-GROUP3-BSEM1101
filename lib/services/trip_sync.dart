import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import '../core/session.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import 'auth_service.dart';

typedef Rows = List<Map<String, dynamic>>;

class TripSync extends WidgetsBindingObserver {
  static final instance = TripSync();
  final messages = GlobalKey<ScaffoldMessengerState>();
  Map<String, Rows> boards = {};
  String? account;
  String? error;
  bool _busy = false;
  Timer? _timer;
  bool _foreground = true;
  final _seen = <int>{};
  bool _firstInbox = true;
  String? _catalog;
  bool get faresLoaded => _catalog != null;
  int _fareGeneration = 0;

  void start() {
    WidgetsBinding.instance.addObserver(this);
    _timer ??= Timer.periodic(const Duration(seconds: 6), (_) => refresh());
    refresh();
  }

  void reset() {
    boards = {};
    account = null;
    error = null;
    _seen.clear();
    _firstInbox = true;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground) refresh();
  }

  Future<void> fares() async {
    final generation = ++_fareGeneration;
    final rows = await Session.auth.client.rpc('published_fares') as List;
    if (generation != _fareGeneration) return;
    final json = jsonEncode(rows);
    if (_catalog == json) return;
    final tariffs = rows.map((r) => Tariff(id: r['id'] as int, mode: r['mode'], from: r['origin'],
      to: r['destination'], type: r['kind'], source: r['source'], fare: (r['amount'] as num?)?.toDouble())).toList();
    AppState.instance.tariffs..clear()..addAll(tariffs);
    _catalog = json;
    AppState.instance.refresh();
  }

  Future<void> refresh() async {
    if (!_foreground || _busy || !AuthService.enabled) return;
    _busy = true;
    final failed=<String>[];
    try {
      final user = AppState.instance.currentUser;
      final uid = Session.auth.client.auth.currentUser?.id;
      if (uid != account) { reset(); account = uid; }
      if (uid != null && user != null) {
        final names = switch (user.role) {
          UserRole.driver => ['incoming','trips','verification','inbox'],
          UserRole.passenger => ['passenger','reports','inbox'],
          UserRole.administrator => ['overview','audit','reports','inbox'],
        };
        final data = await Future.wait(names.map((name) async {
          try {
          if (name=='verification') return await Session.auth.client.from('drivers').select('is_verified').eq('profile_id',uid);
          if (name=='overview') return [Map<String,dynamic>.from(await Session.auth.client.rpc('admin_overview') as Map)];
          if (name=='audit') return await Session.auth.client.from('audit_logs').select('log_id,created_at,action,table_name,record_id,actor_id,details,actor:profiles!audit_logs_actor_id_fkey(full_name)').order('log_id',ascending:false).limit(20);
          final result = switch(name) {
            'inbox'=>await Session.auth.client.rpc('trip_inbox'),
            'reports'=>await Session.auth.client.rpc('live_reports'),
            _=>await Session.auth.client.rpc('trip_board',params:{'board':name}),
          };
          return List<Map<String,dynamic>>.from(result as List);
          } catch (_) {
            failed.add(name);
            return boards[name] ?? <Map<String,dynamic>>[];
          }
        }));
        if (uid != Session.auth.client.auth.currentUser?.id || user != AppState.instance.currentUser) return;
        boards = Map.fromIterables(names, data);
        final verification = boards['verification'];
        if (verification != null && verification.isNotEmpty) user.verified = verification.first['is_verified'] == true;
        final fresh = data.last.where((n) => !_seen.contains(n['notification_id']) && n['is_read']==false);
        if (!failed.contains('inbox') && !_firstInbox && fresh.isNotEmpty) {
          messages.currentState?.showSnackBar(SnackBar(content: Text(fresh.first['message'] as String)));
        }
        _seen.addAll(data.last.map((n)=>n['notification_id'] as int));
        if(!failed.contains('inbox')) _firstInbox = false;
      }
      await fares();
      error = failed.isEmpty ? null : 'Could not refresh ${failed.join(', ')}. Tap to retry.';
    } catch (_) {
      error = 'Could not refresh live data. Check your connection and retry.';
    } finally {
      _busy = false;
      AppState.instance.refresh();
    }
  }

  int get unread => (boards['inbox'] ?? []).where((r) => r['is_read']==false).length;

  Future<void> writeFare({Tariff? original, required String mode,required String from,
    required String to,double? amount,bool remove=false}) async {
    if (_catalog == null || (original != null && original.id == null)) throw StateError('Refresh the fare list first.');
    await Session.auth.client.rpc('edit_published_fare',params:{'target':original?.id,'mode':mode,
      'origin':from,'destination':to,'amount':amount,'remove_row':remove});
    await fares();
  }
}