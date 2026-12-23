import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../core/neon_widgets.dart';
import '../../core/theme.dart';
import '../agents/agents_screen.dart';
import '../groups/group_detail_screen.dart';
import '../social/social_service.dart';
import 'scene_draft.dart';
import 'draft_room_screen.dart';

class CreateSceneScreen extends StatefulWidget {
  const CreateSceneScreen({super.key, this.draft, this.initialGroupId});
  final SceneDraft? draft;
  final String? initialGroupId;
  @override
  State<CreateSceneScreen> createState() => _CreateSceneScreenState();
}

class _CreateSceneScreenState extends State<CreateSceneScreen> {
  static const modes = ['Structured debate', 'Open discussion', 'Round robin', 'Roleplay'];
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController(), _topic = TextEditingController(), _custom = TextEditingController();
  final Set<String> _chosen = {};
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _agents;
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _groups;
  String _groupId = '';
  String _mode = modes.first;
  int _duration = 30;
  bool _customDuration = false, _saving = false, _loadingGroup = false;
  String? _message;
  String get _uid => FirebaseAuth.instance.currentUser!.uid;

  @override
  void initState() {
    super.initState();
    final db = FirebaseFirestore.instance;
    _agents = db.collection('agents').where('ownerId', isEqualTo: _uid).snapshots();
    _groups = db.collection('agentGroups').where('ownerId', isEqualTo: _uid).snapshots();
    final draft = widget.draft;
    if (draft != null) {
      _title.text = draft.title; _topic.text = draft.topic;
      _chosen.addAll(draft.agentIds); _groupId = draft.groupId;
      _mode = modes.contains(draft.mode) ? draft.mode : modes.first;
      _duration = draft.minutes;
      _customDuration = ![5, 10, 30, 60].contains(_duration);
      if (_customDuration) _custom.text = _duration.toString();
    } else if (widget.initialGroupId != null) {
      _loadingGroup = true;
      _loadInitialGroup(widget.initialGroupId!);
    }
  }
  Future<void> _loadInitialGroup(String id) async {
    try {
      final group = await FirebaseFirestore.instance.collection('agentGroups').doc(id).get();
      if (!mounted) return;
      if (group.exists && group.data()?['ownerId'] == _uid) {
        setState(() {
          _groupId = id; _chosen.addAll((group.data()?['agentIds'] as List? ?? []).map((e) => e.toString()));
        });
      } else {
        setState(() => _message = 'This group is unavailable. Select your own agents.');
      }
    } catch (_) {
      if (mounted) setState(() => _message = 'Could not load the group. Try selecting it again.');
    } finally { if (mounted) setState(() => _loadingGroup = false); }
  }
  @override
  void dispose() { _title.dispose(); _topic.dispose(); _custom.dispose(); super.dispose(); }

  Future<void> _save(List<QueryDocumentSnapshot<Map<String,dynamic>>> agents) async {
    if (_saving || !_form.currentState!.validate()) return;
    final selected = agents.where((a) => _chosen.contains(a.id)).toList();
    if (selected.length != _chosen.length || selected.length < 2 || selected.length > 8) {
      setState(() => _message = 'Choose 2–8 available AI agents. Remove any deleted characters.');
      return;
    }
    final duration = _customDuration ? int.tryParse(_custom.text.trim()) : _duration;
    if (duration == null || duration < 1 || duration > 60) {
      setState(() => _message = 'Choose a duration between 1 and 60 minutes.');
      return;
    }
    setState(() { _saving = true; _message = null; });
    try {
      final topic = _topic.text.trim();
      final name = _title.text.trim();
      final payload = <String, dynamic>{
        'title': name.isNotEmpty ? name : (topic.length <= 100 ? topic : topic.substring(0, 100)),
        'topic': topic, 'groupId': _groupId, 'durationMinutes': duration, 'mode': _mode,
        'agentIds': selected.map((a) => a.id).toList(),
        'agentNames': selected.map((a) => a.data()['name']?.toString() ?? 'AI agent').toList(),
        'agentRoles': selected.map((a) => a.data()['characterType']?.toString() ?? 'Character').toList(),
        'portraits': selected.map((a) => a.data()['portrait'] is int ? (a.data()['portrait'] as int).clamp(0, 3).toInt() : AgentPortrait.preset(a.id)).toList(),
        'status': 'draft', 'updatedAt': FieldValue.serverTimestamp(),
      };
      final existing = widget.draft;
      if (existing != null) {
        await SceneDraft.collection.doc(existing.id).update(payload);
        if (mounted) Navigator.pop(context);
      } else {
        final ref = await SceneDraft.collection.add({
          ...payload, 'ownerId': _uid, 'createdAt': FieldValue.serverTimestamp(),
        });
        if (mounted) Navigator.pushReplacement(context, MaterialPageRoute(
          builder: (_) => DraftRoomScreen(draftId: ref.id)));
      }
    } catch (_) {
      if (mounted) setState(() => _message = 'Unable to save scene. Check your connection and Firestore rules.');
    } finally { if (mounted) setState(() => _saving = false); }
  }

  Widget _friendAccess() {
    if (_groupId.isEmpty) {
      return EmptyPanel(icon: Icons.group_add_outlined, title: 'Invite friends',
        description: 'Select a saved agent group above to manage its viewer invitations.');
    }
    final service = SocialService();
    return NeonPanel(accent: true, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(
        stream: service.outgoingInvites.snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) return const Text('Could not load invitations.');
          if (!snapshot.hasData) return const LinearProgressIndicator();
          final invites = snapshot.data!.docs.where((d) => d.data()['groupId'] == _groupId &&
            ['accepted','pending'].contains(d.data()['status'])).toList();
          if (invites.isEmpty) return const Text('No friends invited to this group yet.', style: TextStyle(color: TheyTalkTheme.muted));
          return Wrap(spacing: 12, runSpacing: 12, children: invites.map((d) {
            final name = d.data()['receiverName']?.toString() ?? 'Friend';
            final accepted = d.data()['status'] == 'accepted';
            return SizedBox(width: 77, child: Column(children: [
              Stack(children: [
                InitialAvatar(name: name, size: 48),
                Positioned(right: 0, top: 0, child: Icon(accepted ? Icons.check_circle : Icons.schedule,
                  size: 16, color: accepted ? TheyTalkTheme.cyan : TheyTalkTheme.purple)),
              ]),
              const SizedBox(height: 4),
              Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
              Text(accepted ? 'Viewer' : 'Pending', style: const TextStyle(fontSize: 10, color: TheyTalkTheme.muted)),
            ]));
          }).toList());
        },
      ),
      const SizedBox(height: 10),
      OutlinedButton.icon(onPressed: _saving ? null : () => Navigator.push(context, MaterialPageRoute(
        builder: (_) => GroupDetailScreen(groupId: _groupId))), icon: const Icon(Icons.group_add_outlined),
        label: const Text('Manage invitations')),
    ]));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.draft == null ? 'Create scene' : 'Edit scene')),
    body: _loadingGroup ? const Center(child: CircularProgressIndicator()) :
      StudioWidth(child: StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(
        stream: _agents,
        builder: (context, agentSnapshot) {
          if (agentSnapshot.hasError) return const Center(child: Text('Could not load agents.'));
          if (!agentSnapshot.hasData) return const Center(child: CircularProgressIndicator());
          final agents = agentSnapshot.data!.docs;
          final available = agents.map((a) => a.id).toSet();
          final missing = _chosen.difference(available);
          return Form(key: _form, child: ListView(padding: const EdgeInsets.fromLTRB(16, 6, 16, 28), children: [
            const Text('Set the stage', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
            const SizedBox(height: 4),
            const Text('Choose the cast, define a topic, and set the discussion rules.', style: TextStyle(color: TheyTalkTheme.muted)),
            const SectionTitle('AI agents', icon: Icons.groups_2_outlined),
            StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(
              stream: _groups, builder: (context, snapshot) {
                if (snapshot.hasError) return const Text('Could not load groups.');
                if (!snapshot.hasData) return const LinearProgressIndicator();
                final groups = snapshot.data!.docs;
                final current = groups.any((g) => g.id == _groupId) ? _groupId : '';
                if (_groupId.isNotEmpty && current.isEmpty) {
                  return TextButton.icon(onPressed: _saving ? null : () => setState(() => _groupId = ''),
                    icon: const Icon(Icons.warning_amber), label: const Text('Remove unavailable group'));
                }
                return InputDecorator(
                  decoration: const InputDecoration(labelText: 'Saved group (optional)'),
                  child: DropdownButtonHideUnderline(child: DropdownButton<String>(
                    value: current, isExpanded: true,
                    items: [
                      const DropdownMenuItem(value: '', child: Text('Choose individual agents')),
                      ...groups.map((g) => DropdownMenuItem(value: g.id,
                        child: Text(g.data()['name']?.toString() ?? 'Group', overflow: TextOverflow.ellipsis))),
                    ],
                    onChanged: _saving ? null : (v) {
                      if (v == null) return;
                      setState(() {
                        _groupId = v; _message = null;
                        if (v.isNotEmpty) {
                          final group = groups.firstWhere((g) => g.id == v);
                          _chosen..clear()..addAll((group.data()['agentIds'] as List? ?? []).map((e) => e.toString()));
                        }
                      });
                    },
                  )),
                );
              },
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: Text(_chosen.length.toString() + ' selected · 2–8 required', style: const TextStyle(color: TheyTalkTheme.muted))),
              TextButton.icon(onPressed: _saving ? null : () => AgentsScreen.openEditor(context),
                icon: const Icon(Icons.add), label: const Text('Add agent')),
            ]),
            if (missing.isNotEmpty)
              TextButton.icon(onPressed: _saving ? null : () => setState(() {
                _chosen.removeAll(missing); _groupId = '';
              }), icon: const Icon(Icons.warning_amber), label: const Text('Remove unavailable agents')),
            if (agents.isEmpty)
              const EmptyPanel(icon: Icons.smart_toy_outlined, title: 'No characters yet',
                description: 'Use Add agent to create your cast.')
            else Wrap(spacing: 9, runSpacing: 9, children: agents.map((a) {
              final selected = _chosen.contains(a.id);
              return SizedBox(width: 103, child: NeonPanel(accent: selected, padding: const EdgeInsets.all(8),
                onTap: _saving ? null : () => setState(() {
                  if (selected) { _chosen.remove(a.id); _groupId = ''; }
                  else if (_chosen.length < 8) { _chosen.add(a.id); _groupId = ''; }
                  else { _message = 'A scene can include up to 8 agents.'; }
                }),
                child: Column(children: [
                  Stack(children: [
                    AgentPortrait(id: a.id, portrait: a.data()['portrait'] is int ? a.data()['portrait'] as int : null, size: 65),
                    Positioned(right: 0, top: 0, child: Icon(selected ? Icons.check_circle : Icons.add_circle_outline,
                      size: 19, color: selected ? TheyTalkTheme.cyan : Colors.white)),
                  ]),
                  const SizedBox(height: 7),
                  Text(a.data()['name']?.toString() ?? '', maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                  Text(a.data()['characterType']?.toString() ?? '', maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: TheyTalkTheme.muted)),
                ]),
              ));
            }).toList()),
            const SectionTitle('Invite friends to this group', icon: Icons.group_add_outlined),
            _friendAccess(),
            const SectionTitle('Scene / topic', icon: Icons.movie_creation_outlined),
            TextFormField(controller: _title, maxLength: 100, enabled: !_saving,
              decoration: const InputDecoration(labelText: 'Title (optional)')),
            const SizedBox(height: 8),
            TextFormField(controller: _topic, maxLines: 4, maxLength: 500, enabled: !_saving,
              decoration: const InputDecoration(labelText: 'Describe the scene or discussion topic',
                hintText: 'Should AI replace repetitive work, or help humans do it better?'),
              validator: (value) => (value ?? '').trim().isEmpty ? 'Enter a topic' : null),
            const SectionTitle('Discussion duration', icon: Icons.timer_outlined),
            Wrap(spacing: 7, runSpacing: 7, children: [
              ...[5, 10, 30, 60].map((m) => ChoiceChip(label: Text('$m min'),
                selected: !_customDuration && _duration == m,
                onSelected: _saving ? null : (_) => setState(() { _duration = m; _customDuration = false; }))),
              ChoiceChip(label: const Text('Custom'), selected: _customDuration,
                onSelected: _saving ? null : (_) => setState(() => _customDuration = true)),
            ]),
            if (_customDuration) ...[
              const SizedBox(height: 8),
              TextFormField(controller: _custom, enabled: !_saving, keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Minutes (1–60)'),
                validator: (v) {
                  final n = int.tryParse((v ?? '').trim());
                  return n == null || n < 1 || n > 60 ? 'Enter 1–60 minutes' : null;
                }),
            ],
            const SectionTitle('Discussion mode', icon: Icons.graphic_eq),
            DropdownButtonFormField<String>(initialValue: _mode, isExpanded: true,
              items: modes.map((mode) => DropdownMenuItem(value: mode, child: Text(mode))).toList(),
              onChanged: _saving ? null : (value) => setState(() => _mode = value ?? modes.first)),
            const SizedBox(height: 18),
            if (_message != null) Padding(padding: const EdgeInsets.only(bottom: 12),
              child: Text(_message!, style: const TextStyle(color: Colors.orangeAccent))),
            NeonButton(label: 'Save scene draft', icon: Icons.save_outlined, onPressed: () => _save(agents), busy: _saving),
            const SizedBox(height: 10),
            const Text('Starting live AI discussions will be enabled when the conversation engine is connected.',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: TheyTalkTheme.muted)),
          ]));
        },
      )),
  );
}
