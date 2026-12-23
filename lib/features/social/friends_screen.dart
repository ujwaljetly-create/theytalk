import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'social_service.dart';
import '../../core/neon_widgets.dart';
import '../../core/theme.dart';
import 'social_widgets.dart';
import 'inbox_screen.dart';

class FriendsScreen extends StatelessWidget {
  const FriendsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final s = SocialService();
    Widget requestTile(SocialDoc d) {
      final status = d.data()['status'];
      final received = d.data()['receiverId'] == s.uid;
      return SocialTile(
        key: ValueKey(d.id),
        title: s.otherName(d),
        subtitle: status == 'accepted' ? 'Friend' :
            (received ? 'Received · ' : 'Sent · ') + status.toString(),
        actions: [
          if (received && status == 'pending') ...[
            SocialAction(label: 'Decline', run: () => s.respond(d, false)),
            SocialAction(label: 'Accept', primary: true, run: () => s.respond(d, true)),
          ] else
            SocialAction(
              label: status == 'accepted' ? 'Remove friend' :
                  status == 'pending' ? 'Cancel request' : 'Clear request',
              run: () async {
                if (await confirmSocial(context, 'Remove connection?',
                  'This removes the friend request or friendship. Accepted group invitations remain until revoked or left.')) {
                  await s.remove(d);
                }
              },
            ),
        ],
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Friends'), actions: [
        InboxButton(),
      ]),
      body: StudioWidth(child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 30), children: [
        const Text('Your people', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
        const SizedBox(height: 5),
        const Text('Connect, share groups and watch together.', style: TextStyle(color: TheyTalkTheme.muted)),
        const SizedBox(height: 16),
        StreamBuilder<DocumentSnapshot<Map<String,dynamic>>>(
          stream: s.profiles.doc(s.uid).snapshots(),
          builder: (context, snapshot) {
            if (snapshot.hasError) return const Text('Could not load your friend code.');
            if (!snapshot.hasData) return const LinearProgressIndicator();
            final enabled = snapshot.data!.exists;
            return NeonPanel(accent: true, padding: const EdgeInsets.all(18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Text('Your friend code', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                const Text('Share your code with people you want to connect with. They can find your display name, not your email address.'),
                const SizedBox(height: 12),
                if (!enabled)
                  SocialAction(label: 'Enable friend code', primary: true, run: s.publishMyProfile)
                else ...[
                  SelectableText(s.uid, style: const TextStyle(fontSize: 15)),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: s.uid));
                    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Friend code copied.')));
                  }, icon: const Icon(Icons.copy), label: const Text('Copy code')),
                  FilledButton.icon(onPressed: () => showDialog(context: context,
                    builder: (_) => const _FindFriendDialog()),
                    icon: const Icon(Icons.person_add_alt_1), label: const Text('Add friend')),
                ],
              ]),
            );
          },
        ),
        socialHeading('Received connections'),
        SocialList(query: s.incomingFriends, empty: 'No incoming requests or friends yet.', builder: requestTile),
        socialHeading('Sent connections'),
        SocialList(query: s.outgoingFriends, empty: 'No sent requests or friends yet.', builder: requestTile),
      ])),
    );
  }
}

class _FindFriendDialog extends StatefulWidget {
  const _FindFriendDialog();
  @override
  State<_FindFriendDialog> createState() => _FindFriendDialogState();
}
class _FindFriendDialogState extends State<_FindFriendDialog> {
  final _code = TextEditingController();
  final _service = SocialService();
  DocumentSnapshot<Map<String,dynamic>>? _result;
  String? _error;
  bool _busy = false;
  @override
  void dispose() { _code.dispose(); super.dispose(); }

  Future<void> _search() async {
    if (_busy) return;
    setState(() { _busy = true; _error = null; _result = null; });
    try {
      final result = await _service.findFriend(_code.text.trim());
      if (mounted) setState(() => _result = result);
    } catch(e) {
      if (mounted) setState(() => _error = e is StateError
          ? e.message.toString() : 'Could not find friend. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _send() async {
    if (_busy || _result == null) return;
    setState(() { _busy = true; _error = null; });
    try {
      await _service.sendFriendRequest(_result!.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Friend request sent.')));
        Navigator.pop(context);
      }
    } catch(e) {
      if (mounted) setState(() => _error = e is FirebaseException && e.code == 'permission-denied'
        ? 'A request or connection may already exist. Check your sent and received connections.'
        : 'Could not send request. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Find a friend'),
    content: SizedBox(width: 420, child: SingleChildScrollView(child: Column(
      mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TextField(controller: _code, enabled: !_busy,
          decoration: const InputDecoration(labelText: 'Friend code'),
          onChanged: (_) => setState(() { _result = null; _error = null; }),
          onSubmitted: (_) => _search()),
        const SizedBox(height: 12),
        if (_result != null)
          SocialTile(title: _result!.data()!['displayName'].toString(), subtitle: 'TheyTalk member'),
        if (_error != null) Text(_error!, style: const TextStyle(color: Colors.redAccent)),
        if (_busy) const LinearProgressIndicator(),
      ],
    ))),
    actions: [
      TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('Cancel')),
      FilledButton(onPressed: _busy ? null : (_result == null ? _search : _send),
        child: Text(_result == null ? 'Find' : 'Send request')),
    ],
  );
}
