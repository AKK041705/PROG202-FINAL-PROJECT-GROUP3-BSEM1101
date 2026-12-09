import 'package:flutter/material.dart';
import '../../core/session.dart';
import '../../models/models.dart';
import '../../widgets/driver_portrait.dart';
import '../../widgets/rating_widgets.dart';

class LiveDriverDirectory extends StatefulWidget {
  const LiveDriverDirectory({super.key,this.handle});
  final String? handle;
  @override
  State<LiveDriverDirectory> createState()=>_LiveDriverDirectoryState();
}

class _LiveDriverDirectoryState extends State<LiveDriverDirectory> {
  late Future<List<dynamic>> _rows=_load();
  String _query='';
  String? _type;
  Future<List<dynamic>> _load() async =>
    await Session.auth.client.rpc('driver_directory',params:{'handle':widget.handle}) as List;
  Future<void> _reload() async {
    final rows=_load();
    setState(()=>_rows=rows);
    try {await rows;} catch (_) {}
  }

  @override
  Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:Text(widget.handle==null?'Find drivers':'Driver profile and reviews')),
    body:FutureBuilder<List<dynamic>>(future:_rows,builder:(context,s){
      if(s.hasError) return Center(child:TextButton(onPressed:_reload,child:const Text('Could not load drivers. Retry')));
      if(!s.hasData) return const Center(child:CircularProgressIndicator());
      final all=s.data!;
      final rows=all.where((r)=>(_type==null || r['driver_type']==_type) &&
        [r['full_name'],r['plate'],r['vehicle']].join(' ').toLowerCase().contains(_query.toLowerCase())).toList();
      return RefreshIndicator(onRefresh:_reload,child:ListView(padding:const EdgeInsets.all(16),
        physics:const AlwaysScrollableScrollPhysics(),children:[
        if(widget.handle==null)...[
          TextField(decoration:const InputDecoration(labelText:'Search name, vehicle or plate',prefixIcon:Icon(Icons.search)),
            onChanged:(v)=>setState(()=>_query=v.trim())),
          Wrap(spacing:6,children:[for(final type in all.map((r)=>r['driver_type'] as String).toSet())
            FilterChip(label:Text(type),selected:_type==type,onSelected:(v)=>setState(()=>_type=v?type:null))]),
        ],
        if(rows.isEmpty) const ListTile(title:Text('No matching driver')),
        for(final r in rows) Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(
          crossAxisAlignment:CrossAxisAlignment.start,children:[
          ListTile(contentPadding:EdgeInsets.zero,
            leading:DriverPortrait(AppUser(username:r['username'],name:r['full_name'],password:'',phone:'',role:UserRole.driver),radius:24),
            title:Text(r['full_name']),subtitle:Text("${r['driver_type']} · ${r['vehicle']}\n${r['plate']}"),
            trailing:widget.handle==null?const Icon(Icons.chevron_right):null,
            onTap:widget.handle!=null?null:()=>Navigator.push(context,MaterialPageRoute<void>(builder:(_)=>LiveDriverDirectory(handle:r['username'])))),
          Text(r['verified']==true?'Verified driver':'Awaiting verification'),
          if(r['rating']!=null) RatingStars(rating:(r['rating'] as num).toDouble()) else const Text('No ratings yet'),
          if(widget.handle!=null) for(final review in r['reviews']) ListTile(
            title:RatingStars(rating:(review['rating'] as num).toDouble()),subtitle:Text(review['comment']??'')),
        ]))),
      ]));
    }));
}
