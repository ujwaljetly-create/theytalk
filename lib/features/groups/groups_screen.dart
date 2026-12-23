import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class GroupsScreen extends StatelessWidget {
  const GroupsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    return Scaffold(
      appBar: AppBar(title: const Text('Agent groups')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showDialog(context: context, builder: (_) => const _CreateGroupDialog()),
        icon: const Icon(Icons.add), label: const Text('New group')),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance.collection('agentGroups')
            .where('ownerId', isEqualTo: uid).snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) return Center(child: Text('Unable to load groups: ${snapshot.error}'));
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final docs = snapshot.data!.docs;
          if (docs.isEmpty) return const Center(child: Text('Create a group using two or more agents.'));
          return ListView.builder(itemCount: docs.length, padding: const EdgeInsets.all(16),
            itemBuilder: (context, i) {
              final data = docs[i].data();
              return Card(child: ListTile(
                leading: const Icon(Icons.groups_2_outlined),
                title: Text(data['name']?.toString() ?? ''),
                subtitle: Text('${(data['agentIds'] as List<dynamic>? ?? []).length} agents · Discussion feature coming soon'),
              ));
            },
          );
        },
      ),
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
  bool _busy = false;
  @override
  void dispose() { _name.dispose(); super.dispose(); }
  Future<void> _save() async {
    if (_name.text.trim().isEmpty || _selected.length < 2) return;
    setState(() => _busy = true);
    try {
      await FirebaseFirestore.instance.collection('agentGroups').add({
        'ownerId': FirebaseAuth.instance.currentUser!.uid,
        'name': _name.text.trim(),
        'agentIds': _selected.toList(),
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
                onChanged: (v) => setState(() =>
                  v == true ? _selected.add(doc.id) : _selected.remove(doc.id)))).toList());
          },
        )),
      ])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: _busy || _selected.length < 2 ? null : _save,
          child: Text(_busy ? 'Saving…' : 'Create')),
      ],
    );
  }
}
