import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/neon_widgets.dart';
import '../../core/theme.dart';
import 'discussion_service.dart';

class DiscussionRoomScreen extends StatefulWidget {
  const DiscussionRoomScreen({super.key,required this.discussionId});
  final String discussionId;
  @override
  State<DiscussionRoomScreen> createState()=>_DiscussionRoomScreenState();
}
class _DiscussionRoomScreenState extends State<DiscussionRoomScreen>{
  late final Stream<DocumentSnapshot<Map<String,dynamic>>> _session;
  late final Stream<QuerySnapshot<Map<String,dynamic>>> _messages;
  final _scroll=ScrollController();
  int _tab=0,_lastCount=0;
  bool _stopping=false,_summarizing=false;
  @override
  void initState(){
    super.initState();
    final ref=DiscussionService.collection.doc(widget.discussionId);
    _session=ref.snapshots();
    _messages=ref.collection('messages').orderBy('sequence').snapshots();
  }
  @override
  void dispose(){_scroll.dispose();super.dispose();}
  void _toast(String message){
    if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(message)));
  }
  Future<void> _stop() async {
    if(_stopping)return;
    final confirmed=await showDialog<bool>(context:context,builder:(context)=>AlertDialog(
      title:const Text('End discussion?'),content:const Text('The agents will stop talking. Existing messages remain in the transcript.'),
      actions:[TextButton(onPressed:()=>Navigator.pop(context,false),child:const Text('Keep watching')),
        FilledButton(onPressed:()=>Navigator.pop(context,true),child:const Text('End discussion'))],
    ));
    if(confirmed!=true||!mounted)return;
    setState(()=>_stopping=true);
    try{await DiscussionService.stop(widget.discussionId);}
    catch(e){_toast(DiscussionService.error(e));}
    finally{if(mounted)setState(()=>_stopping=false);}
  }
  Future<void> _summary()async{
    if(_summarizing)return;
    setState(()=>_summarizing=true);
    try{await DiscussionService.summarize(widget.discussionId);}
    catch(e){_toast(DiscussionService.error(e));}
    finally{if(mounted)setState(()=>_summarizing=false);}
  }
  void _follow(int count){
    if(count==_lastCount)return;
    final nearBottom=!_scroll.hasClients||_scroll.position.extentAfter<230||_lastCount==0;
    _lastCount=count;
    if(nearBottom&&_tab==0)WidgetsBinding.instance.addPostFrameCallback((_){
      if(mounted&&_scroll.hasClients&&_tab==0){
        _scroll.animateTo(_scroll.position.maxScrollExtent,duration:const Duration(milliseconds:280),curve:Curves.easeOut);
      }
    });
  }
  String _time(dynamic ts){
    if(ts is! Timestamp)return '';
    return TimeOfDay.fromDateTime(ts.toDate().toLocal()).format(context);
  }
  String _reason(Discussion s){
    return switch(s.finishReason){
      'duration_elapsed'=>'The discussion reached its time limit.',
      'turn_limit'=>'The discussion reached its turn budget.',
      'host_stopped'=>'The host ended the discussion.',
      _=>s.finishReason,
    };
  }
  Widget _message(Map<String,dynamic> data,int index){
    final id=data['agentId']?.toString()??'agent';
    final color=index.isEven?TheyTalkTheme.cyan:TheyTalkTheme.purple;
    return Padding(padding:const EdgeInsets.only(bottom:14),child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
      AgentPortrait(id:id,portrait:data['portrait'] is int?data['portrait'] as int:null,size:44),
      const SizedBox(width:9),
      Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[
          Flexible(child:Text(data['speakerName']?.toString()??'AI agent',style:TextStyle(color:color,fontWeight:FontWeight.w800),
            overflow:TextOverflow.ellipsis,maxLines:1)),
          const SizedBox(width:9),Text(_time(data['createdAt']),style:const TextStyle(color:TheyTalkTheme.muted,fontSize:11)),
        ]),
        const SizedBox(height:5),
        Container(width:double.infinity,padding:const EdgeInsets.all(11),
          decoration:BoxDecoration(color:Color.alphaBlend(color.withValues(alpha:.045),TheyTalkTheme.surface),
            border:Border.all(color:color.withValues(alpha:.7)),borderRadius:BorderRadius.circular(15),
            boxShadow:[BoxShadow(color:color.withValues(alpha:.10),blurRadius:9)]),
          child:SelectableText(data['text']?.toString()??'',style:const TextStyle(fontSize:14.5,height:1.38))),
      ])),
    ]));
  }
  Widget _transcript(Discussion s,List<QueryDocumentSnapshot<Map<String,dynamic>>> docs){
    _follow(docs.length);
    String speaker='An agent';
    for(final a in s.agents){if(a['id']==s.speakerId){speaker=a['name']?.toString()??speaker;break;}}
    return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      const SectionTitle('Live conversation',icon:Icons.forum_outlined),
      if(docs.isEmpty) EmptyPanel(icon:Icons.forum_outlined,
        title:s.active?'Waiting for the first AI response':'No messages generated',
        description:s.active?'The server is preparing the conversation. Messages will appear here automatically.':'The discussion ended before any messages were saved.'),
      ...docs.asMap().entries.map((e)=>_message(e.value.data(),e.key)),
      if(s.active) Padding(padding:const EdgeInsets.symmetric(vertical:12),child:Row(children:[
        const SizedBox(width:19,height:19,child:CircularProgressIndicator(strokeWidth:2,color:TheyTalkTheme.cyan)),
        const SizedBox(width:11),
        Expanded(child:Text(s.status=='queued'?'Starting discussion…':
          s.speakerId.isEmpty?'Waiting for the next turn…':speaker+' is preparing a response…',
          style:const TextStyle(color:TheyTalkTheme.cyan,fontWeight:FontWeight.w600))),
      ])),
      if(!s.active) ...[
        const SizedBox(height:8),
        EmptyPanel(icon:s.status=='failed'?Icons.error_outline:Icons.check_circle_outline,title:s.statusLabel,
          description:_reason(s).isEmpty?'The transcript has been saved.':_reason(s),
          action:s.messageCount>0?'View summary':null,onAction:s.messageCount>0?()=>setState(()=>_tab=3):null),
      ],
    ]);
  }
  Widget _summaryTab(Discussion s){
    final generating=s.summaryStatus=='generating' &&
      (s.summaryLeaseUntil?.isAfter(DateTime.now())??false);
    final canRequest=!s.active&&s.messageCount>0&&s.summaryStatus!='ready'&&!generating&&s.summaryAttempts<2;
    return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      const SectionTitle('Discussion summary',icon:Icons.auto_awesome),
      if(s.summaryStatus=='ready') ...[
        NeonPanel(accent:true,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          const Row(children:[Icon(Icons.auto_awesome,color:TheyTalkTheme.purple),SizedBox(width:8),
            Expanded(child:Text('AI-generated summary',style:TextStyle(fontSize:17,fontWeight:FontWeight.w800)))]),
          const SizedBox(height:14),SelectableText(s.summary,style:const TextStyle(height:1.5,fontSize:14.5)),
        ])),
        const SizedBox(height:12),
        NeonButton(label:'Copy summary',icon:Icons.copy,onPressed:()async{
          await Clipboard.setData(ClipboardData(text:s.summary));_toast('Summary copied.');
        }),
        const SizedBox(height:9),const Text('Accepted group viewers can read this summary in the same discussion room.',
          style:TextStyle(color:TheyTalkTheme.muted,fontSize:12)),
      ]else...[
        NeonButton(label:generating?'Generating summary…':s.summaryStatus=='failed'?'Retry summary':'Summarise conversation',
          icon:Icons.auto_awesome,busy:_summarizing||generating,onPressed:canRequest?_summary:null),
        const SizedBox(height:12),
        EmptyPanel(icon:Icons.description_outlined,title:s.active?'Available after the discussion':'Summary not generated',
          description:s.summaryError.isNotEmpty?s.summaryError:
            s.active?'The summary button becomes available once the conversation ends.':
            s.messageCount==0?'There is no transcript to summarize.':
            generating?'The server is reading the transcript. Keep this room open or return later.':
            s.summaryAttempts>=2?'The summary retry limit was reached. Your transcript remains available.':
            'Generate an overview, key takeaways and disagreements from the actual transcript.'),
      ],
    ]);
  }
  Widget _timeline(Discussion s,List<QueryDocumentSnapshot<Map<String,dynamic>>> docs){
    return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      const SectionTitle('Timeline',icon:Icons.timeline),
      if(s.createdAt!=null) ListTile(leading:const Icon(Icons.play_circle_outline,color:TheyTalkTheme.cyan),
        title:const Text('Discussion requested'),subtitle:Text(TimeOfDay.fromDateTime(s.createdAt!.toLocal()).format(context))),
      ...docs.map((doc)=>ListTile(leading:const Icon(Icons.chat_bubble_outline,color:TheyTalkTheme.purple),
        title:Text(doc.data()['speakerName']?.toString()??'AI agent'),
        subtitle:Text('Turn '+((doc.data()['sequence'] as int? ?? 0)+1).toString()+' · '+_time(doc.data()['createdAt'])))),
      if(s.finishedAt!=null)ListTile(leading:const Icon(Icons.check_circle_outline,color:TheyTalkTheme.cyan),
        title:Text(s.statusLabel),subtitle:Text(TimeOfDay.fromDateTime(s.finishedAt!.toLocal()).format(context))),
    ]);
  }
  Widget _insights(Discussion s,List<QueryDocumentSnapshot<Map<String,dynamic>>> docs){
    final speakers=<String>{};
    for(final doc in docs){speakers.add(doc.data()['agentId']?.toString()??'');}
    return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      const SectionTitle('Discussion insights',icon:Icons.insights_outlined),
      NeonPanel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text('Messages: '+docs.length.toString(),style:const TextStyle(fontWeight:FontWeight.w800,fontSize:18)),
        const SizedBox(height:8),Text('Agents who have spoken: '+speakers.length.toString()+' / '+s.agents.length.toString()),
        const SizedBox(height:8),Text('Mode: '+s.mode),
      ])),
      const SizedBox(height:12),
      const EmptyPanel(icon:Icons.lightbulb_outline,title:'Key insights',
        description:'Generate a summary after the discussion ends for its takeaways and disagreements.'),
    ]);
  }
  @override
  Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Row(children:[TheyTalkLogo(size:34),SizedBox(width:8),Text('TheyTalk')])),
    body:StudioWidth(child:StreamBuilder<DocumentSnapshot<Map<String,dynamic>>>(
      stream:_session,builder:(context,snapshot){
        if(snapshot.hasError)return const Center(child:Text('Discussion unavailable. You may no longer have access.'));
        if(!snapshot.hasData)return const Center(child:CircularProgressIndicator());
        final data=snapshot.data!.data();
        if(data==null)return const Center(child:Text('Discussion not found.'));
        final s=Discussion(widget.discussionId,data);
        final owner=s.ownerId==DiscussionService.uid;
        final statusColor=s.active?(s.status=='live'?const Color(0xFF2FF0A3):TheyTalkTheme.purple):TheyTalkTheme.cyan;
        const labels=['Conversation','Timeline','Insights','Summary'];
        const icons=[Icons.forum_outlined,Icons.schedule,Icons.insights_outlined,Icons.description_outlined];
        return Column(children:[
          Padding(padding:const EdgeInsets.fromLTRB(16,4,16,8),child:Row(children:[
            Container(padding:const EdgeInsets.symmetric(horizontal:10,vertical:6),
              decoration:BoxDecoration(border:Border.all(color:statusColor),borderRadius:BorderRadius.circular(24)),
              child:Row(mainAxisSize:MainAxisSize.min,children:[Icon(Icons.circle,color:statusColor,size:9),
                const SizedBox(width:7),Text(s.statusLabel,style:TextStyle(color:statusColor,fontWeight:FontWeight.w800,fontSize:11))])),
            const Spacer(),_ElapsedTimer(session:s),
          ])),
          Expanded(child:StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(
            stream:_messages,builder:(context,messages){
              final docs=messages.data?.docs??[];
              return ListView(controller:_scroll,padding:const EdgeInsets.fromLTRB(16,0,16,24),children:[
                NeonPanel(accent:true,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                  Text(s.title,style:const TextStyle(fontSize:22,fontWeight:FontWeight.w900)),
                  const SizedBox(height:6),Text(s.agents.length.toString()+' AI agents · '+s.minutes.toString()+' min · '+s.mode,
                    style:const TextStyle(color:TheyTalkTheme.muted)),
                  if(s.topic!=s.title)...[const SizedBox(height:9),Text(s.topic)],
                  const SizedBox(height:7),Text(owner?'Hosted by you':'Invited viewer',
                    style:const TextStyle(color:TheyTalkTheme.cyan,fontSize:12)),
                ])),
                const SizedBox(height:10),
                SizedBox(height:121,child:ListView.separated(scrollDirection:Axis.horizontal,itemCount:s.agents.length,
                  separatorBuilder:(_,__)=>const SizedBox(width:8),itemBuilder:(_,i){
                    final a=s.agents[i],id=a['id']?.toString()??'agent';
                    return SizedBox(width:99,child:NeonPanel(accent:s.speakerId==id,padding:const EdgeInsets.all(7),child:Column(children:[
                      Stack(children:[AgentPortrait(id:id,portrait:a['portrait'] is int?a['portrait'] as int:null,size:62),
                        if(s.active&&s.speakerId==id)const Positioned(top:0,right:0,child:Icon(Icons.circle,color:Color(0xFF2FF0A3),size:15))]),
                      const SizedBox(height:5),
                      Text(a['name']?.toString()??'Agent',maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:12,fontWeight:FontWeight.w800)),
                      Text(a['role']?.toString()??'',maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:10,color:TheyTalkTheme.muted)),
                    ])));
                  })),
                const SizedBox(height:10),
                NeonPanel(padding:const EdgeInsets.all(4),child:SingleChildScrollView(scrollDirection:Axis.horizontal,child:Row(
                  children:List.generate(labels.length,(i)=>Padding(padding:const EdgeInsets.only(right:4),
                    child:i==_tab?NeonButton(label:labels[i],icon:icons[i],small:true,onPressed:()=>setState(()=>_tab=i)):
                      TextButton.icon(onPressed:()=>setState(()=>_tab=i),icon:Icon(icons[i],size:17),label:Text(labels[i])))),
                ))),
                if(messages.hasError)const EmptyPanel(icon:Icons.error_outline,title:'Transcript unavailable',description:'Check your connection or group access.')
                else if(!messages.hasData)const Padding(padding:EdgeInsets.all(20),child:Center(child:CircularProgressIndicator()))
                else switch(_tab){1=>_timeline(s,docs),2=>_insights(s,docs),3=>_summaryTab(s),_=>_transcript(s,docs)},
              ]);
            },
          )),
          if(owner&&s.active)SafeArea(top:false,child:Padding(padding:const EdgeInsets.fromLTRB(16,6,16,10),
            child:SizedBox(width:double.infinity,child:OutlinedButton.icon(
              onPressed:_stopping?null:_stop,icon:const Icon(Icons.stop_circle_outlined),
              label:Text(_stopping?'Ending…':'End discussion'),
              style:OutlinedButton.styleFrom(foregroundColor:Colors.redAccent,side:const BorderSide(color:Colors.redAccent)))))),
        ]);
      },
    )),
  );
}

class _ElapsedTimer extends StatefulWidget {
  const _ElapsedTimer({required this.session});
  final Discussion session;
  @override State<_ElapsedTimer>createState()=>_ElapsedTimerState();
}
class _ElapsedTimerState extends State<_ElapsedTimer>{
  Timer? _ticker;
  @override void initState(){super.initState();_sync();}
  @override void didUpdateWidget(covariant _ElapsedTimer oldWidget){super.didUpdateWidget(oldWidget);if(oldWidget.session.active!=widget.session.active)_sync();}
  void _sync(){_ticker?.cancel();if(widget.session.active)_ticker=Timer.periodic(const Duration(seconds:1),(_){if(mounted)setState((){});});}
  @override void dispose(){_ticker?.cancel();super.dispose();}
  String clock(int seconds)=>(seconds~/60).toString().padLeft(2,'0')+':'+(seconds%60).toString().padLeft(2,'0');
  @override Widget build(BuildContext context){
    final s=widget.session,total=s.minutes*60;
    final start=s.startedAt;
    final end=s.active?DateTime.now():s.finishedAt??DateTime.now();
    final elapsed=start==null?0:end.difference(start).inSeconds.clamp(0,total).toInt();
    return Container(padding:const EdgeInsets.symmetric(horizontal:11,vertical:7),
      decoration:BoxDecoration(color:const Color(0xFF25213F),borderRadius:BorderRadius.circular(16)),
      child:Text(clock(elapsed)+' / '+clock(total),style:const TextStyle(fontSize:12,fontWeight:FontWeight.w800,color:TheyTalkTheme.cyan)));
  }
}
