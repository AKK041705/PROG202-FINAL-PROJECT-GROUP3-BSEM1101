import 'package:flutter/material.dart';
import '../../core/session.dart';
import '../../widgets/app_top_bar.dart';

class LiveAdminList extends StatefulWidget {
  const LiveAdminList({super.key, this.passengers=false, this.initialFilter});
  final bool passengers;
  final String? initialFilter;
  @override
  State<LiveAdminList> createState()=>_LiveAdminListState();
}

class _LiveAdminListState extends State<LiveAdminList> {
  late Future<List<Map<String,dynamic>>> _rows=_load();
  late String _status=(widget.initialFilter??'All').toLowerCase().replaceAll(' ','_');
  String _search='';

  Future<List<Map<String,dynamic>>> _load() async {
    final client=Session.auth.client;
    if(widget.passengers) {
      return await client.from('profiles').select('username,full_name,phone,is_suspended')
        .eq('role','passenger').order('full_name');
    }
    return await client.from('transport_requests').select(
      'request_code,pickup_label,destination_label,mode_name,status,people,fare_text,scheduled_at,'
      'origin:places!transport_requests_pickup_place_id_fkey(name),'
      'destination:places!transport_requests_destination_place_id_fkey(name)').order('created_at',ascending:false);
  }

  Future<void> _reload() async {
    final rows=_load();
    setState(()=>_rows=rows);
    try {await rows;} catch (_) {}
  }

  @override
  Widget build(BuildContext context)=>Scaffold(
    appBar:AppTopBar(title:widget.passengers?'Passengers':'Ride register'),
    body:FutureBuilder<List<Map<String,dynamic>>>(future:_rows,builder:(context,snapshot){
      if(snapshot.hasError) return Center(child:TextButton(onPressed:_reload,child:const Text('Could not load records. Retry')));
      if(!snapshot.hasData) return const Center(child:CircularProgressIndicator());
      final records=snapshot.data!.where((r)=>(_status=='all' || r['status']==_status)
        && r.values.join(' ').toLowerCase().contains(_search.toLowerCase()));
      return RefreshIndicator(onRefresh:_reload,child:ListView(physics:const AlwaysScrollableScrollPhysics(),
        padding:const EdgeInsets.all(16),children:[
          TextField(decoration:const InputDecoration(labelText:'Search records',prefixIcon:Icon(Icons.search)),
            onChanged:(v)=>setState(()=>_search=v.trim())),
          if(!widget.passengers) DropdownButton<String>(value:_status,items:[
            for(final key in ['all','pending','awaiting_passenger','confirmed','completed','cancelled'])
              DropdownMenuItem(value:key,child:Text(key.replaceAll('_',' ')))],
              onChanged:(v){if(v!=null) setState(()=>_status=v);}),
          if(records.isEmpty) const ListTile(title:Text('No matching records')),
          for(final r in records) Card(child:widget.passengers
            ? ListTile(title:Text(r['full_name']),subtitle:Text("${r['username']} · ${r['phone']}"))
            : ExpansionTile(title:Text("${r['request_code']} · ${r['status']}"),
                subtitle:Text("${r['pickup_label']??r['origin']?['name']} → ${r['destination_label']??r['destination']?['name']}"),
                children:[ListTile(title:Text(r['mode_name']),subtitle:Text("${r['people']} travelling · ${r['fare_text']??'Fare unavailable'}"))])),
        ]));
    }));
}
