import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../../core/neon_widgets.dart';
import '../../core/theme.dart';
import 'create_scene_screen.dart';
import 'draft_room_screen.dart';
import 'scene_draft.dart';
import '../discussions/discussion_list.dart';

class DraftCard extends StatelessWidget {
  const DraftCard({super.key, required this.draft});
  final SceneDraft draft;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: NeonPanel(onTap: () => Navigator.push(context, MaterialPageRoute(
      builder: (_) => DraftRoomScreen(draftId: draft.id))), padding: const EdgeInsets.all(12),
      child: Row(children: [
        AgentPortrait(id: draft.agentIds.isEmpty ? draft.id : draft.agentIds.first,
          portrait: draft.portraits.isEmpty ? null : draft.portraits.first, size: 62),
        const SizedBox(width: 11),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(draft.title, maxLines: 2, overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          const SizedBox(height: 5),
          Text(draft.agentIds.length.toString() + ' agents · ' + draft.minutes.toString() + ' min · Draft',
            style: const TextStyle(color: TheyTalkTheme.muted, fontSize: 12)),
        ])),
        const SizedBox(width: 6),
        const Icon(Icons.chevron_right_rounded, color: TheyTalkTheme.cyan),
      ]),
    ),
  );
}

class DraftList extends StatelessWidget {
  const DraftList({super.key, this.limit, this.onCreate});
  final int? limit;
  final VoidCallback? onCreate;
  @override
  Widget build(BuildContext context) => StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(
    stream: SceneDraft.mine.snapshots(),
    builder: (context, snapshot) {
      if (snapshot.hasError) return const Text('Could not load drafts. Deploy the updated Firestore rules.');
      if (!snapshot.hasData) return const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()));
      final docs = SceneDraft.sorted(snapshot.data!);
      if (docs.isEmpty) return EmptyPanel(icon: Icons.movie_creation_outlined, title: 'No saved scenes',
        description: 'Your scene drafts will appear here.', action: 'Create a scene', onAction: onCreate);
      return Column(children: docs.take(limit ?? docs.length).map((d) => DraftCard(key: ValueKey(d.id), draft: d)).toList());
    },
  );
}

class LibraryScreen extends StatelessWidget {
  const LibraryScreen({super.key});
  @override
  Widget build(BuildContext context) {
    void create() { Navigator.push(context, MaterialPageRoute(builder: (_) => const CreateSceneScreen())); }
    return Scaffold(appBar: AppBar(title: const Text('Library')),
      body: StudioWidth(child: ListView(padding: const EdgeInsets.fromLTRB(16, 5, 16, 26), children: [
        const Text('Your discussions', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
        const SizedBox(height: 5), const Text('Revisit saved scenes, ongoing conversations and finished discussions.',
          style: TextStyle(color: TheyTalkTheme.muted)),
        const SectionTitle('Live now', icon: Icons.sensors),
        const DiscussionList(activeOnly: true),
        const SectionTitle('Scene drafts', icon: Icons.edit_note),
        DraftList(onCreate: create),
        const SectionTitle('Completed discussions', icon: Icons.play_circle_outline),
        const DiscussionList(activeOnly: false),
      ])),
    );
  }
}
