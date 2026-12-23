import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class AgentsScreen extends StatelessWidget {
  const AgentsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    return Scaffold(
      appBar: AppBar(title: const Text('Your agents')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showDialog(context: context, builder: (_) => const _AddAgentDialog()),
        icon: const Icon(Icons.add), label: const Text('New agent')),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance.collection('agents')
            .where('ownerId', isEqualTo: uid).snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) return Center(child: Text('Could not load agents: ${snapshot.error}'));
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final docs = snapshot.data!.docs;
          if (docs.isEmpty) return const Center(child: Text('Create your first AI character.'));
          return ListView.builder(padding: const EdgeInsets.all(16), itemCount: docs.length,
            itemBuilder: (context, i) {
              final doc = docs[i], data = doc.data();
              return Card(child: ListTile(
                leading: const CircleAvatar(child: Icon(Icons.smart_toy_outlined)),
                title: Text(data['name']?.toString() ?? ''),
                subtitle: Text('${data['characterType'] ?? ''} · ${data['personality'] ?? ''}'),
                trailing: IconButton(icon: const Icon(Icons.delete_outline),
                  tooltip: 'Delete agent',
                  onPressed: () => showDialog(context: context, builder: (dialogContext) =>
                    AlertDialog(title: const Text('Delete agent?'),
                      content: const Text('This removes this agent from your library.'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
                        TextButton(onPressed: () async {
                          Navigator.pop(dialogContext);
                          await doc.reference.delete();
                        }, child: const Text('Delete')),
                      ]))),
              ));
            });
        },
      ),
    );
  }
}

class _AddAgentDialog extends StatefulWidget {
  const _AddAgentDialog();
  @override
  State<_AddAgentDialog> createState() => _AddAgentDialogState();
}
class _AddAgentDialogState extends State<_AddAgentDialog> {
  final _name = TextEditingController(), _personality = TextEditingController(),
    _expertise = TextEditingController(), _objective = TextEditingController();
  String _type = 'Scientist';
  bool _busy = false;
  @override
  void dispose() {
    _name.dispose(); _personality.dispose(); _expertise.dispose(); _objective.dispose();
    super.dispose();
  }
  Future<void> _save() async {
    if (_name.text.trim().isEmpty || _busy) return;
    setState(() => _busy = true);
    try {
      await FirebaseFirestore.instance.collection('agents').add({
        'ownerId': FirebaseAuth.instance.currentUser!.uid,
        'name': _name.text.trim(),
        'characterType': _type,
        'personality': _personality.text.trim(),
        'expertise': _expertise.text.trim(),
        'objective': _objective.text.trim(),
        'createdAt': FieldValue.serverTimestamp(),
      });
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to save agent: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Create an AI agent'),
    content: SizedBox(width: 420, child: SingleChildScrollView(child: Column(
      mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: _name, decoration: const InputDecoration(labelText: 'Name')),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(initialValue: _type,
          decoration: const InputDecoration(labelText: 'Character type'),
          items: ['Scientist','Philosopher','Entrepreneur','Artist','Detective','Teacher','Custom']
            .map((x) => DropdownMenuItem(value: x, child: Text(x))).toList(),
          onChanged: (v) => setState(() => _type = v ?? 'Custom')),
        const SizedBox(height: 12),
        TextField(controller: _personality, decoration: const InputDecoration(labelText: 'Personality')),
        const SizedBox(height: 12),
        TextField(controller: _expertise, decoration: const InputDecoration(labelText: 'Expertise')),
        const SizedBox(height: 12),
        TextField(controller: _objective, decoration: const InputDecoration(labelText: 'Objective')),
      ],
    ))),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
      FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Saving…' : 'Create')),
    ],
  );
}
