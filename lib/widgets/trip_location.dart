import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../core/session.dart';

/// The assigned driver explicitly starts foreground-only sharing for this ride.
class TripLocation extends StatefulWidget {
  const TripLocation({super.key,required this.ride});
  final int ride;
  @override
  State<TripLocation> createState()=>_TripLocationState();
}

class _TripLocationState extends State<TripLocation> with WidgetsBindingObserver {
  Timer? _timer;
  bool _working=false;
  int _generation=0;
  String? _message;
  @override
  void initState(){ super.initState(); WidgetsBinding.instance.addObserver(this); }
  void _stop(){ _generation++; _timer?.cancel(); _timer=null; }
  @override
  void didChangeAppLifecycleState(AppLifecycleState state){
    if (state==AppLifecycleState.paused && mounted) setState(_stop);
  }
  @override
  void dispose(){ _stop(); WidgetsBinding.instance.removeObserver(this); super.dispose(); }

  Future<void> _send(int generation) async {
    if (_working) return;
    setState(()=>_working=true);
    try {
      var permission=await Geolocator.checkPermission();
      if(permission==LocationPermission.denied) permission=await Geolocator.requestPermission();
      if(permission==LocationPermission.denied || permission==LocationPermission.deniedForever){
        throw StateError('Enable location permission in your phone settings to share.');
      }
      final position=await Geolocator.getCurrentPosition(locationSettings:const LocationSettings(
        accuracy:LocationAccuracy.high,timeLimit:Duration(seconds:20)));
      if(!mounted || generation!=_generation) return;
      await Session.auth.client.rpc('share_trip_position',params:{'ride':widget.ride,'latitude':position.latitude,'longitude':position.longitude});
      if(!mounted || generation!=_generation) return;
      _message='Sharing while the app is open';
      _timer ??= Timer.periodic(const Duration(seconds:20),(_)=>_send(generation));
    } catch(e){
      if(mounted && generation==_generation){
        _stop();
        _message=e is StateError ? e.message.toString() : 'Could not share. Check GPS and your connection.';
      }
    } finally { if(mounted) setState(()=>_working=false); }
  }

  @override
  Widget build(BuildContext context)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    TextButton.icon(icon:const Icon(Icons.my_location),label:Text(_timer==null?'Share my location':'Stop sharing'),
      onPressed:_timer!=null ? ()=>setState((){_stop();_message='Sharing stopped';})
      : _working ? null : ()=>_send(_generation)),
    if(_message!=null) Text(_message!),
  ]);
}
