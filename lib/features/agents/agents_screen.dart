import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../core/neon_widgets.dart';
import '../../core/theme.dart';

class AgentsScreen extends StatelessWidget {
  const AgentsScreen({super.key});

  static Future<void> openEditor(BuildContext context,
      [DocumentSnapshot<Map<String, dynamic>>? agent]) async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => _AgentEditor(agent: agent)));
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    return Scaffold(
      appBar: AppBar(title: const Text('My agents'), actions: [
        IconButton(tooltip: 'Create agent', icon: const Icon(Icons.add_circle_outline, color: TheyTalkTheme.cyan),
          onPressed: () => openEditor(context)),
      ]),
      body: StudioWidth(child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance.collection('agents').where('ownerId', isEqualTo: uid).snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) return const Center(child: Text('Could not load agents.'));
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final docs = snapshot.data!.docs;
          return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 26), children: [
            const Text('Build your cast', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
            const SizedBox(height: 5),
            const Text('Create distinct personalities for your discussions.', style: TextStyle(color: TheyTalkTheme.muted)),
            const SizedBox(height: 16),
            NeonButton(label: 'Create agent', icon: Icons.add, onPressed: () => openEditor(context)),
            SectionTitle('Your characters (' + docs.length.toString() + ')', icon: Icons.smart_toy_outlined),
            if (docs.isEmpty)
              EmptyPanel(icon: Icons.smart_toy_outlined, title: 'No agents yet',
                description: 'Add a character with a role, personality and objective.',
                action: 'Create your first agent', onAction: () => openEditor(context))
            else LayoutBuilder(builder: (context, constraints) {
              final columns = constraints.maxWidth >= 600 ? 3 : 2;
              final width = (constraints.maxWidth - (columns - 1) * 10) / columns;
              return Wrap(spacing: 10, runSpacing: 10, children: docs.map((doc) {
                final data = doc.data();
                final name = data['name']?.toString() ?? 'AI agent';
                final role = data['characterType']?.toString() ?? 'Character';
                final portrait = data['portrait'] is int ? data['portrait'] as int : null;
                return SizedBox(width: width, child: NeonPanel(
                  onTap: () => openEditor(context, doc),
                  padding: const EdgeInsets.all(11),
                  child: Column(children: [
                    AgentPortrait(id: doc.id, portrait: portrait, size: 94),
                    const SizedBox(height: 9),
                    Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 3),
                    Text(role, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: TheyTalkTheme.cyan, fontSize: 12)),
                    const SizedBox(height: 8),
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: const [
                      Icon(Icons.edit_outlined, color: TheyTalkTheme.muted, size: 14),
                      SizedBox(width: 5), Text('Edit character', style: TextStyle(color: TheyTalkTheme.muted, fontSize: 12)),
                    ]),
                  ]),
                ));
              }).toList());
            }),
          ]);
        },
      )),
    );
  }
}

class _AgentEditor extends StatefulWidget {
  const _AgentEditor({this.agent});
  final DocumentSnapshot<Map<String, dynamic>>? agent;
  @override
  State<_AgentEditor> createState() => _AgentEditorState();
}
class _AgentEditorState extends State<_AgentEditor> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController(), _role = TextEditingController(),
    _personality = TextEditingController(), _expertise = TextEditingController(), _objective = TextEditingController();
  bool _busy = false;
  int _portrait = 0;
  @override
  void initState() {
    super.initState();
    final data = widget.agent?.data() ?? {};
    _name.text = data['name']?.toString() ?? '';
    _role.text = data['characterType']?.toString() ?? 'Scientist';
    _personality.text = data['personality']?.toString() ?? '';
    _expertise.text = data['expertise']?.toString() ?? '';
    _objective.text = data['objective']?.toString() ?? '';
    _portrait = data['portrait'] is int ? (data['portrait'] as int).clamp(0, 3).toInt()
      : AgentPortrait.preset(widget.agent?.id ?? 'new-agent');
  }
  @override
  void dispose() {
    _name.dispose(); _role.dispose(); _personality.dispose(); _expertise.dispose(); _objective.dispose();
    super.dispose();
  }
  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final data = <String, dynamic>{
        'name': _name.text.trim(), 'characterType': _role.text.trim(),
        'personality': _personality.text.trim(), 'expertise': _expertise.text.trim(),
        'objective': _objective.text.trim(), 'portrait': _portrait,
      };
      if (widget.agent != null) {
        await widget.agent!.reference.update(data);
      } else {
        await FirebaseFirestore.instance.collection('agents').add({
          ...data, 'ownerId': FirebaseAuth.instance.currentUser!.uid,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not save agent. Check your connection and rules.')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
  Future<void> _delete() async {
    if (_busy || widget.agent == null) return;
    final confirmed = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: const Text('Delete agent?'),
      content: const Text('This removes the character from your library. Existing group and draft snapshots remain.'),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete'))],
    ));
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await widget.agent!.reference.delete();
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Unable to delete agent.')));
    } finally { if (mounted) setState(() => _busy = false); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.agent == null ? 'Create AI agent' : 'Edit AI agent'), actions: [
      if (widget.agent != null) IconButton(onPressed: _busy ? null : _delete, tooltip: 'Delete agent', icon: const Icon(Icons.delete_outline)),
    ]),
    body: StudioWidth(child: Form(key: _form, child: ListView(padding: const EdgeInsets.all(16), children: [
      NeonPanel(accent: true, child: Column(children: [
        AgentPortrait(id: 'selected', portrait: _portrait, size: 104),
        const SizedBox(height: 12), const Text('Choose a portrait', style: TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        Wrap(spacing: 10, runSpacing: 10, children: List.generate(4, (i) => InkWell(
          onTap: _busy ? null : () => setState(() => _portrait = i),
          child: Stack(children: [
            AgentPortrait(id: 'preset', portrait: i, size: 60),
            if (i == _portrait) const Positioned(right: 0, bottom: 0,
              child: Icon(Icons.check_circle, color: TheyTalkTheme.cyan, size: 21)),
          ]),
        ))),
      ])),
      const SectionTitle('Character profile', icon: Icons.badge_outlined),
      TextFormField(controller: _name, maxLength: 80, enabled: !_busy,
        decoration: const InputDecoration(labelText: 'Agent name'),
        validator: (v) => (v ?? '').trim().isEmpty ? 'Enter a name' : null),
      const SizedBox(height: 8),
      TextFormField(controller: _role, maxLength: 80, enabled: !_busy,
        decoration: const InputDecoration(labelText: 'Character type', hintText: 'Scientist, philosopher, entrepreneur...'),
        validator: (v) => (v ?? '').trim().isEmpty ? 'Enter a character type' : null),
      const SizedBox(height: 8),
      TextFormField(controller: _personality, enabled: !_busy, maxLines: 3, maxLength: 500,
        decoration: const InputDecoration(labelText: 'Personality')),
      const SizedBox(height: 8),
      TextFormField(controller: _expertise, enabled: !_busy, maxLines: 2, maxLength: 500,
        decoration: const InputDecoration(labelText: 'Expertise')),
      const SizedBox(height: 8),
      TextFormField(controller: _objective, enabled: !_busy, maxLines: 3, maxLength: 500,
        decoration: const InputDecoration(labelText: 'Objective')),
      const SizedBox(height: 12),
      NeonButton(label: 'Save agent', icon: Icons.check, busy: _busy, onPressed: _save),
      const SizedBox(height: 20),
    ]))),
  );
}
