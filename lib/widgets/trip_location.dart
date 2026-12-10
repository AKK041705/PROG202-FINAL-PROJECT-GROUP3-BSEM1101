import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide Session;

import '../services/trip_sync.dart';
import '../core/session.dart';

/// Coordinates are published only after a participant opts in for this ride.
class TripLocation extends StatefulWidget {
  const TripLocation({
    super.key,
    required this.ride,
    required this.peer,
    required this.row,
  });
  final int ride;
  final String peer;
  final Map<String, dynamic> row;
  @override
  State<TripLocation> createState() => _TripLocationState();
}

class _TripLocationState extends State<TripLocation>
    with WidgetsBindingObserver {
  Timer? timer;
  int generation = 0;
  bool sharing = false, sending = false;
  LatLng? own;
  String? message;
  late final RealtimeChannel channel;
  static int instanceNumber = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    channel = Session.auth.client.channel(
      'journey-${widget.ride}-${++instanceNumber}',
    );
    for (final event in [
      PostgresChangeEvent.insert,
      PostgresChangeEvent.update,
    ]) {
      channel.onPostgresChanges(
        event: event,
        schema: 'public',
        table: 'journey_fixes',
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'request_id',
          value: widget.ride,
        ),
        callback: (payload) {
          if (mounted &&
              payload.newRecord['owner_id'] !=
                  Session.auth.client.auth.currentUser?.id)
            TripSync.instance.refresh();
        },
      );
    }
    channel.subscribe();
  }

  Future<void> withdraw(int ride) async {
    try {
      await Session.auth.client.rpc(
        'withdraw_journey_fix',
        params: {'ride': ride},
      );
    } catch (_) {
      /* Server expires visibility after 45 seconds. */
    }
  }

  void stop() {
    generation++;
    timer?.cancel();
    if (sharing) unawaited(withdraw(widget.ride));
    sharing = false;
    own = null;
  }

  @override
  void dispose() {
    Session.auth.client.removeChannel(channel);
    stop();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if ((state == AppLifecycleState.paused ||
            state == AppLifecycleState.hidden ||
            state == AppLifecycleState.detached) &&
        sharing &&
        mounted) {
      setState(() {
        stop();
        message = 'Sharing paused. Tap Share to resume.';
      });
    }
  }

  Future<void> send(int ticket) async {
    if (sending || !mounted || ticket != generation) return;
    sending = true;
    try {
      if (!await Geolocator.isLocationServiceEnabled())
        throw StateError('Turn on location services on your phone.');
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied)
        perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever)
        throw StateError(
          'Location permission is required to share. Check your phone settings.',
        );
      final fix = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 18),
        ),
      );
      if (!mounted || generation != ticket) return;
      final ride = widget.ride;
      await Session.auth.client.rpc(
        'publish_journey_fix',
        params: {
          'ride': ride,
          'latitude': fix.latitude,
          'longitude': fix.longitude,
        },
      );
      if (!mounted || generation != ticket) {
        await withdraw(ride);
        return;
      }
      setState(() {
        own = LatLng(fix.latitude, fix.longitude);
        message = 'Sharing while this trip is open';
      });
    } catch (e) {
      if (mounted && ticket == generation)
        setState(() {
          stop();
          message = e is StateError
              ? e.message.toString()
              : 'Could not share. Check GPS and the connection, then retry.';
        });
    } finally {
      sending = false;
    }
  }

  void toggle() {
    if (sharing) {
      setState(() {
        stop();
        message = 'Sharing stopped';
      });
      return;
    }
    setState(() {
      sharing = true;
      message = 'Finding your location…';
    });
    final ticket = ++generation;
    unawaited(send(ticket));
    timer = Timer.periodic(const Duration(seconds: 8), (_) => send(ticket));
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.row;
    final observed = DateTime.tryParse(r['observed_at']?.toString() ?? '');
    final fresh =
        observed != null && DateTime.now().difference(observed).inSeconds < 45;
    final peer = fresh && r['lat'] is num && r['lng'] is num
        ? LatLng((r['lat'] as num).toDouble(), (r['lng'] as num).toDouble())
        : null;
    final center = peer ?? own;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextButton.icon(
          onPressed: toggle,
          icon: Icon(sharing ? Icons.location_off : Icons.my_location),
          label: Text(
            sharing
                ? 'Stop sharing'
                : 'Share my location with my ${widget.peer.toLowerCase()}',
          ),
        ),
        if (message != null) Text(message!),
        Text(
          peer == null
              ? 'Waiting for a recent location from your ${widget.peer.toLowerCase()}.'
              : '${widget.peer} updated at ${observed!.toLocal().toString().split(".").first}',
        ),
        if (center != null)
          SizedBox(
            height: 190,
            child: FlutterMap(
              key: ValueKey('${center.latitude},${center.longitude}'),
              options: MapOptions(initialCenter: center, initialZoom: 15),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.example.salone_transport_hub',
                ),
                MarkerLayer(
                  markers: [
                    if (own != null)
                      Marker(
                        point: own!,
                        child: const Icon(
                          Icons.my_location,
                          color: Colors.blue,
                        ),
                      ),
                    if (peer != null)
                      Marker(
                        point: peer,
                        child: Icon(
                          widget.peer == 'Driver'
                              ? Icons.local_taxi
                              : Icons.person_pin,
                          color: Colors.deepOrange,
                        ),
                      ),
                  ],
                ),
                RichAttributionWidget(
                  attributions: [
                    TextSourceAttribution(
                      'OpenStreetMap contributors',
                      onTap: () => launchUrl(
                        Uri.parse('https://www.openstreetmap.org/copyright'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        if (peer != null && own != null)
          Text(
            'Distance between you: ${(Geolocator.distanceBetween(own!.latitude, own!.longitude, peer.latitude, peer.longitude) / 1000).toStringAsFixed(2)} km',
          ),
        if (peer != null)
          TextButton(
            onPressed: () => launchUrl(
              Uri.https('www.google.com', '/maps/dir/', {
                'api': '1',
                'destination': '${peer.latitude},${peer.longitude}',
              }),
            ),
            child: Text('Directions to ${widget.peer.toLowerCase()}'),
          ),
      ],
    );
  }
}