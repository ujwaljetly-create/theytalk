import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../../core/neon_widgets.dart';
import '../../core/theme.dart';
import 'create_scene_screen.dart';
import 'scene_draft.dart';
import '../discussions/discussion_service.dart';
import '../discussions/discussion_room_screen.dart';

class DraftRoomScreen extends StatefulWidget {
  const DraftRoomScreen({super.key, required this.draftId});
  final String draftId;
  @override
  State<DraftRoomScreen> createState() => _DraftRoomScreenState();
}
class _DraftRoomScreenState extends State<DraftRoomScreen> {
  int _tab = 0;
  bool _deleting = false;
  bool _starting = false;
  late final String _requestId = DiscussionService.newRequestId();
  Future<void> _start() async {
    if (_starting || _deleting) return;
    setState(() => _starting = true);
    try {
      final id = await DiscussionService.start(widget.draftId, _requestId);
      if (mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => DiscussionRoomScreen(discussionId: id)));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(DiscussionService.error(e))));
    } finally { if (mounted) setState(() => _starting = false); }
  }
  Future<void> _delete() async {
    if (_deleting) return;
    final confirmed = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: const Text('Delete this draft?'),
      content: const Text('Your saved scene will be removed. Your agents and groups will stay unchanged.'),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete'))],
    ));
    if (confirmed != true || !mounted) return;
    setState(() => _deleting = true);
    try {
      await SceneDraft.collection.doc(widget.draftId).delete();
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Unable to delete draft.')));
    } finally { if (mounted) setState(() => _deleting = false); }
  }

  String _role(SceneDraft draft, int index) => index < draft.agentRoles.length ? draft.agentRoles[index] : 'AI agent';
  int? _portrait(SceneDraft draft, int index) => index < draft.portraits.length ? draft.portraits[index] : null;

  Widget _tabContent(SceneDraft draft) {
    switch (_tab) {
      case 1:
        final date = draft.updatedAt?.toDate().toLocal();
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SectionTitle('Timeline', icon: Icons.timeline),
          NeonPanel(child: Row(children: [
            const Icon(Icons.check_circle_outline, color: TheyTalkTheme.cyan, size: 29),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Scene saved', style: TextStyle(fontWeight: FontWeight.w800)),
              Text(date == null ? 'Syncing with Firestore' :
                MaterialLocalizations.of(context).formatMediumDate(date) + ' · ' +
                TimeOfDay.fromDateTime(date).format(context), style: const TextStyle(color: TheyTalkTheme.muted)),
            ])),
          ])),
          const SizedBox(height: 10),
          const EmptyPanel(icon: Icons.schedule, title: 'Discussion not started',
            description: 'Start a discussion to see its events in the live room.'),
        ]);
      case 2:
        return const Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SectionTitle('Discussion insights', icon: Icons.insights_outlined),
          EmptyPanel(icon: Icons.lightbulb_outline, title: 'No insights yet',
            description: 'Analysis will be based on the actual discussion transcript, not a sample conversation.'),
        ]);
      case 3:
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SectionTitle('Discussion summary', icon: Icons.auto_awesome),
          const NeonButton(label: 'Summarise conversation', icon: Icons.auto_awesome, onPressed: null),
          const SizedBox(height: 12),
          const NeonPanel(accent: true, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [Icon(Icons.auto_awesome, color: TheyTalkTheme.purple), SizedBox(width: 8),
              Expanded(child: Text('AI-generated summary', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)))]),
            SizedBox(height: 12),
            Text('Start this scene and open the live discussion room. Summaries are generated there after the discussion ends.', style: TextStyle(color: TheyTalkTheme.muted)),
          ])),
          const SizedBox(height: 12),
          const EmptyPanel(icon: Icons.check_circle_outline, title: 'Key takeaways',
            description: 'Key decisions and points of disagreement will appear here.'),
          const SizedBox(height: 12),
          const NeonButton(label: 'Share summary with friends', icon: Icons.groups_outlined, onPressed: null),
        ]);
      default:
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SectionTitle('Conversation', icon: Icons.forum_outlined),
          const EmptyPanel(icon: Icons.chat_bubble_outline, title: 'Ready for the first turn',
            description: 'This scene is a saved draft. No AI messages have been generated.'),
          const SizedBox(height: 14),
          NeonButton(label: 'Edit scene', icon: Icons.edit_outlined,
            onPressed: _starting ? null : () => Navigator.push(context, MaterialPageRoute(builder: (_) => CreateSceneScreen(draft: draft)))),
          const SizedBox(height: 12),
          NeonButton(label: 'Start discussion', icon: Icons.play_arrow_rounded, busy: _starting, onPressed: _deleting ? null : _start),
          const Padding(padding: EdgeInsets.only(top: 8), child: Text(
            'Agents will take turns automatically. AI usage is billed to the server account.', textAlign: TextAlign.center,
            style: TextStyle(color: TheyTalkTheme.muted, fontSize: 12))),
        ]);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Row(children: [TheyTalkLogo(size: 34), SizedBox(width: 7), Text('TheyTalk')]),
      actions: [
        IconButton(onPressed: _deleting || _starting ? null : _delete, tooltip: 'Delete draft', icon: const Icon(Icons.delete_outline)),
      ]),
    body: StudioWidth(child: StreamBuilder<DocumentSnapshot<Map<String,dynamic>>>(
      stream: SceneDraft.collection.doc(widget.draftId).snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) return const Center(child: Text('This scene is unavailable.'));
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final data = snapshot.data!.data();
        if (data == null) return const Center(child: Text('Scene draft not found.'));
        final draft = SceneDraft(widget.draftId, data);
        const labels = ['Conversation','Timeline','Insights','Summary'];
        const icons = [Icons.forum_outlined, Icons.schedule, Icons.insights_outlined, Icons.description_outlined];
        return ListView(padding: const EdgeInsets.fromLTRB(16, 5, 16, 28), children: [
          NeonPanel(accent: true, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 9, runSpacing: 8, children: [
              Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), border: Border.all(color: TheyTalkTheme.purple)),
                child: const Text('DRAFT · NOT STARTED', style: TextStyle(color: TheyTalkTheme.purple, fontWeight: FontWeight.w800, fontSize: 11))),
              Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), color: const Color(0xFF25213F)),
                child: Text('00:00 / ' + draft.minutes.toString().padLeft(2, '0') + ':00',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: TheyTalkTheme.cyan))),
            ]),
            const SizedBox(height: 13),
            Text(draft.title, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w900)),
            const SizedBox(height: 6),
            Text(draft.agentIds.length.toString() + ' AI agents · ' + draft.mode, style: const TextStyle(color: TheyTalkTheme.muted)),
            if (draft.topic != draft.title) ...[const SizedBox(height: 9), Text(draft.topic)],
          ])),
          const SizedBox(height: 12),
          SizedBox(height: 121, child: ListView.separated(scrollDirection: Axis.horizontal,
            itemCount: draft.agentNames.length, separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) => SizedBox(width: 99, child: NeonPanel(accent: true,
              padding: const EdgeInsets.all(7), child: Column(children: [
                AgentPortrait(id: i < draft.agentIds.length ? draft.agentIds[i] : draft.agentNames[i],
                  portrait: _portrait(draft, i), size: 62),
                const SizedBox(height: 5),
                Text(draft.agentNames[i], maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                Text(_role(draft, i), maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10, color: TheyTalkTheme.muted)),
              ]),
            )),
          )),
          const SizedBox(height: 12),
          NeonPanel(padding: const EdgeInsets.all(4), child: SingleChildScrollView(scrollDirection: Axis.horizontal,
            child: Row(children: List.generate(labels.length, (i) => Padding(
              padding: const EdgeInsets.only(right: 5),
              child: i == _tab
                ? NeonButton(label: labels[i], icon: icons[i], small: true, onPressed: () => setState(() => _tab = i))
                : TextButton.icon(onPressed: () => setState(() => _tab = i), icon: Icon(icons[i], size: 17),
                    label: Text(labels[i])),
            ))),
          )),
          _tabContent(draft),
        ]);
      },
    )),
  );
}
