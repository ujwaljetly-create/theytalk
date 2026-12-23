import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'social_service.dart';
import '../../core/theme.dart';
import '../../core/neon_widgets.dart';

class SocialAction extends StatefulWidget {
  const SocialAction({super.key, required this.label, required this.run,
    this.primary = false, this.success});
  final String label;
  final Future<void> Function() run;
  final bool primary;
  final String? success;

  @override
  State<SocialAction> createState() => _SocialActionState();
}

class _SocialActionState extends State<SocialAction> {
  bool _busy = false;
  Future<void> _perform() async {
    if (_busy) return;
    final messenger = ScaffoldMessenger.of(context);
    final success = widget.success;
    setState(() => _busy = true);
    try {
      await widget.run();
      if (messenger.mounted && success != null) {
        messenger.showSnackBar(SnackBar(content: Text(success)));
      }
    } catch (e) {
      if (messenger.mounted) {
        final message = e is FirebaseException && e.code == 'permission-denied'
            ? 'This action is not permitted. Check your existing requests or invitations.'
            : e is StateError ? e.message.toString() : 'Action failed. Please try again.';
        messenger.showSnackBar(SnackBar(content: Text(message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
  @override
  Widget build(BuildContext context) {
    final child = _busy
        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
        : Text(widget.label);
    return widget.primary
        ? FilledButton(onPressed: _busy ? null : _perform, child: child)
        : TextButton(onPressed: _busy ? null : _perform, child: child);
  }
}

class SocialList extends StatelessWidget {
  const SocialList({super.key, required this.query, required this.builder,
    required this.empty, this.filter});
  final SocialQuery query;
  final Widget Function(SocialDoc) builder;
  final bool Function(SocialDoc)? filter;
  final String empty;

  @override
  Widget build(BuildContext context) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
    stream: query.snapshots(),
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return const Padding(padding: EdgeInsets.all(12),
            child: Text('Unable to load. Check your connection and Firestore rules.'));
      }
      if (!snapshot.hasData) {
        return const Center(child: Padding(padding: EdgeInsets.all(16),
            child: CircularProgressIndicator()));
      }
      final docs = snapshot.data!.docs.where((d) => filter?.call(d) ?? true).toList();
      docs.sort((a,b) {
        final at = a.data()['createdAt'] as Timestamp?;
        final bt = b.data()['createdAt'] as Timestamp?;
        return (bt?.millisecondsSinceEpoch ?? 0).compareTo(at?.millisecondsSinceEpoch ?? 0);
      });
      if (docs.isEmpty) return Padding(padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text(empty, style: const TextStyle(color: Colors.white60)));
      return Column(children: docs.map(builder).toList());
    },
  );
}

class SocialTile extends StatelessWidget {
  const SocialTile({super.key, required this.title, required this.subtitle,
    this.icon = Icons.person_outline, this.actions = const [], this.onTap});
  final String title, subtitle;
  final IconData icon;
  final List<Widget> actions;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 10),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ListTile(
        leading: icon == Icons.person_outline ? InitialAvatar(name: title) :
          CircleAvatar(backgroundColor: const Color(0xFF26334A), child: Icon(icon, color: TheyTalkTheme.cyan)),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: onTap != null ? const Icon(Icons.chevron_right) : null,
        onTap: onTap,
      ),
      if (actions.isNotEmpty) Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        child: Wrap(alignment: WrapAlignment.end, spacing: 8, runSpacing: 4,
          children: actions),
      ),
    ]),
  );
}

Widget socialHeading(String title) => Padding(
  padding: const EdgeInsets.only(top: 20, bottom: 8),
  child: Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: Color(0xFFF3F5FB))),
);

Future<bool> confirmSocial(BuildContext context, String title, String message) async =>
    await showDialog<bool>(context: context, builder: (dialog) => AlertDialog(
      title: Text(title), content: Text(message), actions: [
        TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('Confirm')),
      ],
    )) ?? false;
