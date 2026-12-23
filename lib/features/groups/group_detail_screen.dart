import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../social/social_service.dart';
import '../../core/neon_widgets.dart';
import '../scenes/create_scene_screen.dart';
import '../discussions/discussion_service.dart';
import '../discussions/discussion_list.dart';
import '../social/social_widgets.dart';

class GroupDetailScreen extends StatelessWidget {
  const GroupDetailScreen({super.key, required this.groupId});
  final String groupId;

  @override
  Widget build(BuildContext context) {
    final s = SocialService();
    return Scaffold(
      appBar: AppBar(title: const Text('Group details')),
      body: StreamBuilder<DocumentSnapshot<Map<String,dynamic>>>(
        stream: s.db.collection('agentGroups').doc(groupId).snapshots(),
        builder: (context,snapshot) {
          if (snapshot.hasError) return const Center(child: Text('This group is no longer available to you.'));
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final data = snapshot.data!.data();
          if (data == null) return const Center(child: Text('This group no longer exists.'));
          final owner = data['ownerId'] == s.uid;
          final names = (data['agentNames'] as List? ?? []).map((e) => e.toString()).toList();
          final count = (data['agentIds'] as List? ?? []).length;
          return ListView(padding: const EdgeInsets.all(18), children: [
            NeonPanel(accent: true, padding: const EdgeInsets.all(22), child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.groups_rounded, size: 40, color: Theme.of(context).colorScheme.primary),
                const SizedBox(height: 10),
                Text(data['name'].toString(), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
                Text('$count AI agents · ' + (owner ? 'You own this group' : 'Invited viewer')),
                if (names.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Wrap(spacing: 8, runSpacing: 8, children: names.map((n) =>
                    Chip(avatar: const Icon(Icons.smart_toy_outlined, size: 17), label: Text(n))).toList()),
                ],
              ],
            )),
            if (owner) ...[
              const SizedBox(height: 12),
              NeonButton(label: 'Create scene', icon: Icons.playlist_add,
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CreateSceneScreen(initialGroupId: groupId)))),
            ]
            else const Padding(padding: EdgeInsets.all(12),
              child: Text('You have read-only access. Watch live discussions or revisit completed conversations.')),
            const SectionTitle('Group discussions', icon: Icons.forum_outlined),
            DiscussionList(query: DiscussionService.group(groupId, data['ownerId'].toString()),
              emptyTitle: 'No discussions yet', emptyDescription: 'When the host starts a scene for this group, it will appear here.'),
            if (owner) _OwnerSharing(groupId: groupId, service: s),
          ]);
        },
      ),
    );
  }
}

class _OwnerSharing extends StatelessWidget {
  const _OwnerSharing({required this.groupId, required this.service});
  final String groupId;
  final SocialService service;

  @override
  Widget build(BuildContext context) => StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(
    stream: service.outgoingInvites.snapshots(),
    builder: (context,snapshot) {
      if (snapshot.hasError) return const Text('Could not load sharing settings.');
      if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
      final invites = snapshot.data!.docs.where((d) => d.data()['groupId'] == groupId).toList();
      final existing = invites.map((d) => d.data()['receiverId']).toSet();

      Widget friendTile(SocialDoc d) => SocialTile(
        key: ValueKey(d.id),
        title: service.otherName(d), subtitle: 'Friend',
        actions: [
          if (existing.contains(service.otherId(d)))
            const Padding(padding: EdgeInsets.all(8), child: Text('Invitation exists'))
          else
            SocialAction(label: 'Invite', primary: true,
              run: () => service.inviteFriend(groupId,d), success: 'Invitation sent.'),
        ],
      );
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        socialHeading('Invitations and viewers'),
        if (invites.isEmpty) const Text('Nobody invited yet.', style: TextStyle(color: Colors.white60)),
        ...invites.map((d) => SocialTile(
          key: ValueKey(d.id),
          title: d.data()['receiverName'].toString(),
          subtitle: d.data()['status'].toString() == 'accepted' ? 'Viewer · Access granted' :
            d.data()['status'].toString(),
          actions: [
            SocialAction(label: d.data()['status'] == 'accepted' ? 'Revoke access' : 'Cancel invitation',
              run: () async {
                if (await confirmSocial(context, 'Remove invitation?', 'This person will no longer have access to the group.')) {
                  await service.remove(d);
                }
              }),
          ],
        )),
        socialHeading('Invite friends'),
        const Text('Only accepted friends can be invited. They must accept before they can view the group.'),
        socialHeading('Friends who added you'),
        SocialList(query: service.incomingFriends, filter: (d) => d.data()['status'] == 'accepted',
          empty: 'No friends here yet.', builder: friendTile),
        socialHeading('Friends you added'),
        SocialList(query: service.outgoingFriends, filter: (d) => d.data()['status'] == 'accepted',
          empty: 'No friends here yet.', builder: friendTile),
      ]);
    },
  );
}
