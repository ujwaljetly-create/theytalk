import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../social/social_service.dart';
import '../../core/neon_widgets.dart';
import '../../core/theme.dart';
import '../social/social_widgets.dart';
import '../social/inbox_screen.dart';
import 'group_detail_screen.dart';

class GroupsScreen extends StatelessWidget {
  const GroupsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final s = SocialService();
    void open(String groupId) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => GroupDetailScreen(groupId: groupId)));
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Agent groups'), actions: const [InboxButton()]),
      body: StudioWidth(child: ListView(padding: const EdgeInsets.fromLTRB(16,8,16,28), children: [
        const Text('Your circles', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
        const SizedBox(height: 5),
        const Text('Create a cast of agents and invite friends to watch.', style: TextStyle(color: TheyTalkTheme.muted)),
        const SizedBox(height: 16),
        NeonButton(label: 'New group', icon: Icons.add, onPressed: () => showDialog(context: context, builder: (_) => const _CreateGroupDialog())),
        socialHeading('Created by you'),
        SocialList(
          query: s.db.collection('agentGroups').where('ownerId', isEqualTo: s.uid),
          empty: 'Create a group using at least two agents.',
          builder: (d) => SocialTile(
            key: ValueKey(d.id),
            title: d.data()['name'].toString(), icon: Icons.groups_2_outlined,
            subtitle: (d.data()['agentIds'] as List? ?? []).length.toString() + ' agents · Owner',
            onTap: () => open(d.id),
          ),
        ),
        socialHeading('Invited groups'),
        SocialList(query: s.incomingInvites,
          empty: 'Accepted group invitations appear here.',
          filter: (d) => d.data()['status'] == 'accepted',
          builder: (d) => SocialTile(
            key: ValueKey(d.id),
            title: d.data()['groupName'].toString(),
            subtitle: 'Hosted by ' + d.data()['senderName'].toString() + ' · Viewer',
            icon: Icons.groups_outlined,
            onTap: () => open(d.data()['groupId'].toString()),
            actions: [
              SocialAction(label: 'Leave group', run: () async {
                if (await confirmSocial(context, 'Leave group?', 'You will lose access to this group.')) {
                  await s.remove(d);
                }
              }),
            ],
          ),
        ),
      ])),
    );
  }
}

class _CreateGroupDialog extends StatefulWidget {
  const _CreateGroupDialog();
  @override
  State<_CreateGroupDialog> createState() => _CreateGroupDialogState();
}

class _CreateGroupDialogState extends State<_CreateGroupDialog> {
  final _name = TextEditingController();
  final Set<String> _selected = {};
  final Map<String, String> _names = {};
  bool _busy = false;
  @override
  void dispose() { _name.dispose(); super.dispose(); }
  Future<void> _save() async {
    if (_busy || _selected.length < 2) return;
    if (_name.text.trim().isEmpty || _name.text.trim().length > 100) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter a group name (1–100 characters).')));
      return;
    }
    setState(() => _busy = true);
    try {
      await FirebaseFirestore.instance.collection('agentGroups').add({
        'ownerId': FirebaseAuth.instance.currentUser!.uid,
        'name': _name.text.trim(),
        'agentIds': _selected.toList(),
        'agentNames': _selected.map((id) => _names[id] ?? 'AI agent').toList(),
        'createdAt': FieldValue.serverTimestamp(),
      });
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to save group: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    return AlertDialog(
      title: const Text('Create an agent group'),
      content: SizedBox(width: 420, height: 360, child: Column(children: [
        TextField(controller: _name, decoration: const InputDecoration(labelText: 'Group name')),
        const SizedBox(height: 12),
        const Align(alignment: Alignment.centerLeft, child: Text('Select at least two agents')),
        Expanded(child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance.collection('agents')
              .where('ownerId', isEqualTo: uid).snapshots(),
          builder: (context, snapshot) {
            if (snapshot.hasError) return const Text('Could not load agents.');
            if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
            return ListView(children: snapshot.data!.docs.map((doc) =>
              CheckboxListTile(title: Text(doc.data()['name']?.toString() ?? ''),
                value: _selected.contains(doc.id),
                onChanged: (v) => setState(() {
                  _names[doc.id] = doc.data()['name']?.toString() ?? 'AI agent';
                  if (v == true) {
                    _selected.add(doc.id);
                  } else {
                    _selected.remove(doc.id);
                  }
                }))).toList());
          },
        )),
      ])),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: _busy || _selected.length < 2 ? null : _save,
          child: Text(_busy ? 'Saving…' : 'Create')),
      ],
    );
  }
}
