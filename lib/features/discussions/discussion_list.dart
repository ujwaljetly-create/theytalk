import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../../core/neon_widgets.dart';
import '../../core/theme.dart';
import 'discussion_service.dart';
import 'discussion_room_screen.dart';

class DiscussionCard extends StatelessWidget{
  const DiscussionCard({super.key,required this.session});
  final Discussion session;
  @override Widget build(BuildContext context){
    final a=session.agents.isEmpty?<String,dynamic>{}:session.agents.first;
    final color=session.status=='live'?const Color(0xFF2FF0A3):session.status=='queued'?TheyTalkTheme.purple:TheyTalkTheme.cyan;
    return Padding(padding:const EdgeInsets.only(bottom:10),child:NeonPanel(accent:session.active,
      onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>DiscussionRoomScreen(discussionId:session.id))),
      padding:const EdgeInsets.all(12),child:Row(children:[
        AgentPortrait(id:a['id']?.toString()??session.id,portrait:a['portrait'] is int?a['portrait'] as int:null,size:64),
        const SizedBox(width:11),
        Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(session.title,maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:15,fontWeight:FontWeight.w800)),
          const SizedBox(height:4),
          Text(session.agents.length.toString()+' agents · '+session.messageCount.toString()+' messages · '+session.minutes.toString()+' min',
            style:const TextStyle(fontSize:12,color:TheyTalkTheme.muted)),
          const SizedBox(height:5),
          Text(session.statusLabel,style:TextStyle(fontSize:11,fontWeight:FontWeight.w800,color:color)),
        ])),
        const SizedBox(width:6),Icon(session.active?Icons.play_circle_outline:Icons.chevron_right,color:color),
      ]),
    ));
  }
}

class DiscussionList extends StatelessWidget{
  const DiscussionList({super.key,this.query,this.activeOnly,this.limit,this.emptyTitle,this.emptyDescription});
  final Query<Map<String,dynamic>>? query;
  final bool? activeOnly;
  final int? limit;
  final String? emptyTitle,emptyDescription;
  @override Widget build(BuildContext context)=>StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(
    stream:(query??DiscussionService.mine).snapshots(),
    builder:(context,snapshot){
      if(snapshot.hasError)return const EmptyPanel(icon:Icons.error_outline,title:'Could not load discussions',
        description:'Check your connection and deploy the new Firestore rules.');
      if(!snapshot.hasData)return const Center(child:Padding(padding:EdgeInsets.all(14),child:CircularProgressIndicator()));
      final items=Discussion.sorted(snapshot.data!).where((s)=>activeOnly==null||s.active==activeOnly).toList();
      if(items.isEmpty)return EmptyPanel(icon:activeOnly==true?Icons.sensors:Icons.history,
        title:emptyTitle??(activeOnly==true?'No live discussions':'No completed discussions'),
        description:emptyDescription??(activeOnly==true?'Start a saved scene to watch the agents talk.':'Finished conversations will appear here.'));
      return Column(children:items.take(limit??items.length).map((s)=>DiscussionCard(key:ValueKey(s.id),session:s)).toList());
    },
  );
}
