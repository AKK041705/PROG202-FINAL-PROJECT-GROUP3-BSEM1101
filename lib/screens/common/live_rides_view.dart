import '../../widgets/driver_portrait.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../widgets/trip_location.dart';
import '../../services/trip_sync.dart';
import '../../state/app_state.dart';
import '../../core/app_routes.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../core/session.dart';
import '../../core/ui_helpers.dart';
import '../../widgets/app_card.dart';
import '../../widgets/trip_stepper.dart';
import '../../models/models.dart';
import '../passenger/review_screen.dart';

/// Passenger history, matching incoming requests, or the driver's assigned trips.
class LiveRidesView extends StatefulWidget {
  const LiveRidesView({super.key, required this.board, this.selectedId});
  final int? selectedId;
  final String board;

  @override
  State<LiveRidesView> createState() => _LiveRidesViewState();
}

class _LiveRidesViewState extends State<LiveRidesView> {
  final _busy = <int>{};
  bool _filtered = false;

  Future<void> _refresh() => TripSync.instance.refresh();

  Future<void> _open(Uri uri) async {
    try {
      if (await launchUrl(uri,mode:LaunchMode.externalApplication)) return;
    } catch (_) {}
    if (mounted) showMessage(context,'No app could open this action.',error:true);
  }

  Future<void> _pay(int id,Map<String,dynamic> row) async {
    double? agreed;
    if(row['amount']==null) {
      var input='';
      final value=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(
        title:Text("Agreed fare in ${row['currency']}"),
        content:TextField(keyboardType:const TextInputType.numberWithOptions(decimal:true),onChanged:(v)=>input=v),
        actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancel')),
          TextButton(onPressed:()=>Navigator.pop(ctx,input),child:const Text('Continue'))]));
      if(value==null || !mounted) return;
      agreed=double.tryParse(value);
      if(agreed==null || !agreed.isFinite || agreed<=0) {
        showMessage(context,'Enter the positive amount agreed with the driver.',error:true); return;
      }
    }
    final method = await showDialog<String>(context:context,builder:(ctx)=>SimpleDialog(
      title:const Text('Record payment'),children:[
        for(final choice in ['Cash to driver','Mobile money (demo)','Card (demo)'])
          SimpleDialogOption(onPressed:()=>Navigator.pop(ctx,choice),child:Text(choice)),
      ]));
    if(method==null || !mounted) return;
    final confirmed=await confirmAction(context,title:'Confirm payment record',message:method=='Cash to driver'
      ? 'Confirm that you handed the driver the fare in cash.' : 'Save a demonstration receipt? No money will move.',confirmLabel:'Record');
    if(!confirmed || !mounted || _busy.contains(id)) return;
    setState(()=>_busy.add(id));
    try {
      await Session.auth.client.rpc('record_trip_payment',params:{'ride':id,'choice':method,'agreed':agreed});
      if(mounted) showMessage(context,method=='Card (demo)'
        ? 'Demo payment record saved. No charge was made.'
        : 'Payment reported. It will show as confirmed after your driver verifies receipt.');
    } catch (_) {
      if(mounted) showMessage(context,'Could not confirm payment. Refresh the trip before retrying.',error:true);
    } finally { if(mounted) setState(()=>_busy.remove(id)); await _refresh(); }
  }

  Future<void> _act(int id, String action) async {
    if (_busy.contains(id)) return;
    setState(() => _busy.add(id));
    try {
      if(action=='start') {
        await Session.auth.client.rpc('start_trip',params:{'ride':id});
      } else {
        await Session.auth.client.rpc('change_ride', params: {'ride': id, 'action': action});
      }
      if(mounted) showMessage(context,'Ride updated.');
    } on PostgrestException catch (e) {
      if (mounted) showMessage(context, e.message, error: true);
    } catch (_) {
      if (mounted) showMessage(context, 'Check the refreshed ride status before retrying.');
    } finally {
      if (mounted) {
        setState(() => _busy.remove(id));
        await _refresh();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final incoming = widget.board == 'incoming';
    return ListenableBuilder(
      listenable:AppState.instance,builder:(context,_) {
        final sync=TripSync.instance;
        final board=sync.boards[widget.board];
        if(board==null && sync.error==null) return const Center(child:CircularProgressIndicator());
        final rows=(board ?? <Map<String,dynamic>>[]).where((r){
          if(widget.selectedId!=null) return r['id']==widget.selectedId;
          if (incoming) return !_filtered || r['scheduled_at'] == null;
          final closed = r['status'] == 'completed' || r['status'] == 'cancelled' || r['expired']==true;
          return closed == _filtered;
        }).toList();
        return RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(padding: const EdgeInsets.all(16), physics: const AlwaysScrollableScrollPhysics(), children: [
            if(sync.error!=null) TextButton(onPressed:_refresh,child:Text(sync.error!)),
            if(widget.selectedId==null) Row(children: [
              Expanded(child: Align(alignment: Alignment.centerLeft, child: FilterChip(
                label: Text(incoming ? 'Immediate pickups only' : 'Show history'),
                selected: _filtered, onSelected: (v) => setState(() => _filtered = v),
              ))),
              IconButton(tooltip: 'Refresh rides', onPressed: _refresh, icon: const Icon(Icons.refresh)),
            ]),
            if (rows.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 32), child: Center(child: Text('No rides here yet.'))),
            for (final row in rows) _card(row),
          ]),
        );
      },
    );
  }

  Widget _card(Map<String, dynamic> row) {
    final id = row['id'] as int;
    final status = row['expired']==true ? 'expired' : row['status'] as String;
    final scheduled = DateTime.tryParse(row['scheduled_at']?.toString() ?? '')?.toLocal();
    final actions = <String, String>{};
    if (widget.board == 'incoming') actions.addAll({'accept': 'Accept ride', 'decline': 'Decline'});
    if (widget.board == 'passenger') {
      if (status == 'awaiting_passenger') actions['confirm'] = 'Confirm driver';
      if (status == 'pending' || status == 'awaiting_passenger') actions['cancel'] = 'Cancel request';
    }
    if (widget.board == 'trips' && status == 'confirmed') {
      if(row['started_at']==null) { actions['start']='Start trip'; }
      else { actions['complete']='Complete trip'; }
    }
    final labels = {'expired':'Pickup window expired', 'pending': 'Waiting for driver', 'awaiting_passenger': 'Waiting for passenger confirmation',
      'confirmed': 'Confirmed', 'completed': 'Completed', 'cancelled': 'Cancelled'};
    final local = MaterialLocalizations.of(context);
    return AppCard(key: ValueKey(id), margin: const EdgeInsets.only(top: 12), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text("${row['pickup']} → ${row['destination']}", style: Theme.of(context).textTheme.titleMedium),
        Text("${row['code']} · ${labels[status] ?? status}"),
        if (status == 'completed') const Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: TripStepper(status: RequestStatus.completed),
        ),
        if (widget.board == 'passenger' && status == 'completed')
          TextButton.icon(
            icon: const Icon(Icons.star_outline),
            label: const Text('Rate driver / view review'),
            onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) =>
              ReviewScreen.live(requestId: row['code'] as String, rideId: id,
                driverName: row['contact_name'] as String? ?? 'Your driver',
                route: "${row['pickup']} to ${row['destination']}"))),
          ),
        if(row['started_at']!=null && status=='confirmed') const Text('Trip in progress'),
        if(widget.board=='passenger' && row['driver_handle']!=null)
          TextButton.icon(icon:const Icon(Icons.badge_outlined),label:const Text('Driver profile and reviews'),
            onPressed:()=>Navigator.pushNamed(context,AppRoutes.driverProfile,arguments:row['driver_handle'])),
        if(row['phone']!=null) Wrap(children:[
          TextButton.icon(icon:const Icon(Icons.phone),label:Text(row['phone'] as String),onPressed:()=>_open(Uri(scheme:'tel',path:row['phone']))),
          TextButton.icon(icon:const Icon(Icons.sms_outlined),label:const Text('Message'),onPressed:()=>_open(Uri(scheme:'sms',path:row['phone']))),
        ]),
        if(widget.board=='trips' && status=='confirmed') TripLocation(key:ValueKey(id),ride:id),
        if(status=='confirmed' && widget.board=='passenger' && row['lat']==null) const Text('Waiting for the driver to share a location.'),
        if(row['lat']!=null) TextButton.icon(icon:const Icon(Icons.map_outlined),
          label:Text('Last shared position · ${DateTime.parse(row['observed_at']).toLocal().toString().split('.').first}'),
          onPressed:()=>_open(Uri.https('www.google.com','/maps/search/',{'api':'1','query':"${row['lat']},${row['lng']}"}))),
        if(status=='completed' && widget.board=='passenger' && row['paid']!=null) ListTile(
          leading:const Icon(Icons.receipt_long),title:Text('Payment · ${row['code']}'),
          subtitle:Text("${row['payment_status'] ?? 'status unavailable'} · ${row['paid']} · ${row['currency']} ${row['amount']}")),
        if(status=='completed' && widget.board=='trips' && row['paid']!=null && row['payment_status']=='reported; awaiting driver confirmation')
          TextButton.icon(icon:const Icon(Icons.verified_outlined),label:const Text('Confirm payment received'),
            onPressed:_busy.contains(id) ? null : ()=>_confirmPayment(id)),
        if(status=='completed' && widget.board=='passenger' && row['paid']==null)
          TextButton.icon(icon:const Icon(Icons.payments_outlined),label:Text(row['amount']==null ? 'Record agreed fare' : "Record payment · ${row['currency']} ${row['amount']}"),
            onPressed:_busy.contains(id) ? null : ()=>_pay(id,row)),
        if(widget.board=='trips' && row['passenger_handle']!=null && ['confirmed','awaiting_passenger'].contains(status))
          DriverPortrait(AppUser(username:row['passenger_handle'],password:'',role:UserRole.passenger,name:row['contact_name']??'Passenger',phone:''),radius:24),
        if (row['contact_name'] != null) Text("${widget.board == 'passenger' ? 'Driver' : 'Passenger'} · ${row['contact_name']}"),
        Text("${row['mode']} · ${row['seats']} travelling · ${row['free_seats']} extra seats"),
        Text(scheduled == null ? 'Pickup now' : '${local.formatShortDate(scheduled)} · ${TimeOfDay.fromDateTime(scheduled).format(context)}'),
        if (row['fare'] != null) Text(row['fare'] as String),
        if ((row['note'] as String? ?? '').isNotEmpty) Text(row['note'] as String),
        Wrap(children: [for (final action in actions.entries)
          TextButton(onPressed: _busy.contains(id) ? null : () async {
            if (action.key == 'cancel' || action.key == 'complete') {
              final confirmed = await confirmAction(
                context,
                title: action.value,
                message: 'Apply this to ${row['code']}?',
                confirmLabel: action.value,
              );
              if (!confirmed || !mounted) return;
            }
            await _act(id, action.key);
          }, child: Text(action.value))]),
      ],
    ));
  }

  Future<void> _confirmPayment(int id) async {
    final okay=await confirmAction(context,title:'Confirm payment received',
      message:'Confirm that you received the reported fare from this passenger.',confirmLabel:'Confirm receipt');
    if(!okay || !mounted || _busy.contains(id)) return;
    setState(()=>_busy.add(id));
    try {
      await Session.auth.client.rpc('confirm_trip_payment',params:{'ride':id});
      if(mounted) showMessage(context,'Payment receipt confirmed.');
    } on PostgrestException catch(e) {
      if(mounted) showMessage(context,e.message,error:true);
    } catch (_) {
      if(mounted) showMessage(context,'Could not confirm payment. Refresh the trip before retrying.',error:true);
    } finally { if(mounted) setState(()=>_busy.remove(id)); await _refresh(); }
  }
}
