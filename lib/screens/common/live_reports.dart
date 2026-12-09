import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../core/session.dart';
import '../../services/trip_sync.dart';

class LiveReports extends StatelessWidget {
  const LiveReports({super.key,this.admin=false});
  final bool admin;
  Future<void> _answer(BuildContext context,int id) async {
    var response='';
    final answer=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(title:Text('Reply to report #$id'),
      content:TextField(maxLength:500,onChanged:(v)=>response=v,decoration:const InputDecoration(labelText:'Response')),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancel')),
        TextButton(onPressed:()=>Navigator.pop(ctx,response.trim()),child:const Text('Close report'))]));
    if(answer==null || !context.mounted) return;
    try {
      await Session.auth.client.rpc('answer_report',params:{'report':id,'response':answer});
      await TripSync.instance.refresh();
    } catch (_) {if(context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Enter a response and check that the report is still open.')));}
  }
  @override
  Widget build(BuildContext context)=>ListenableBuilder(listenable:AppState.instance,builder:(context,_){
    final sync=TripSync.instance;
    final reports=sync.boards['reports'];
    if(reports==null && sync.error==null) return const Center(child:CircularProgressIndicator());
    return RefreshIndicator(onRefresh:sync.refresh,child:ListView(physics:const AlwaysScrollableScrollPhysics(),padding:const EdgeInsets.all(16),children:[
      if(sync.error!=null) TextButton(onPressed:sync.refresh,child:Text(sync.error!)),
      if(reports?.isEmpty==true) const Text('No fare reports yet.'),
      for(final r in reports ?? <Map<String,dynamic>>[]) Card(child:ListTile(
        title:Text("${r['origin']} → ${r['destination']}"),
        subtitle:Text("#${r['id']} · ${r['mode']} · NLe ${r['amount']}\n${r['status']}\n${r['note']??''}\n${r['response']??''}"),
        trailing:admin && r['status']!='closed' ? IconButton(onPressed:()=>_answer(context,r['id']),icon:const Icon(Icons.reply)):null)),
    ]));
  });
}
