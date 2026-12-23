import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'social_service.dart';
import '../../core/neon_widgets.dart';
import 'social_widgets.dart';

class InboxButton extends StatelessWidget {
  const InboxButton({super.key});
  @override
  Widget build(BuildContext context) {
    final s = SocialService();
    int pending(AsyncSnapshot<QuerySnapshot<Map<String,dynamic>>> x) =>
      x.data?.docs.where((d) => d.data()['status'] == 'pending').length ?? 0;
    return StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(
      stream: s.incomingFriends.snapshots(),
      builder: (context, friends) => StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(
        stream: s.incomingInvites.snapshots(),
        builder: (context, invites) {
          final count = pending(friends) + pending(invites);
          return IconButton(
            tooltip: count == 0 ? 'Inbox' : 'Inbox: $count pending',
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const InboxScreen())),
            icon: Badge(isLabelVisible: count > 0, label: Text(count.toString()),
              child: const Icon(Icons.notifications_outlined)),
          );
        },
      ),
    );
  }
}

class InboxScreen extends StatelessWidget {
  const InboxScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final s = SocialService();
    Widget notification(SocialDoc d, bool group) {
      final data = d.data();
      final pending = data['status'] == 'pending';
      return SocialTile(
        key: ValueKey(d.id),
        title: group ? data['groupName'].toString() : data['senderName'].toString(),
        subtitle: group
          ? data['senderName'].toString() + ' invited you to watch · ' + data['status'].toString()
          : 'Friend request · ' + data['status'].toString(),
        icon: group ? Icons.groups_outlined : Icons.person_add_alt_1,
        actions: pending ? [
          SocialAction(label: 'Decline', run: () => s.respond(d,false)),
          SocialAction(label: 'Accept', primary: true, run: () => s.respond(d,true),
            success: group ? 'Group added to Groups.' : 'Friend added.'),
        ] : [],
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: StudioWidth(child: ListView(padding: const EdgeInsets.all(16), children: [
        socialHeading('Group invitations'),
        SocialList(query: s.incomingInvites, empty: 'No group invitations yet.',
          builder: (d) => notification(d,true)),
        socialHeading('Friend requests'),
        SocialList(query: s.incomingFriends, empty: 'No friend requests yet.',
          builder: (d) => notification(d,false)),
      ])),
    );
  }
}
