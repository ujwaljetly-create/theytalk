import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'social_service.dart';
import '../../core/neon_widgets.dart';
import '../discussions/discussion_service.dart';
import '../discussions/discussion_room_screen.dart';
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
        builder: (context, invites) => StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(
          stream: DiscussionService.notices.snapshots(),
          builder: (context, notices) {
          final unread = notices.data?.docs.where((d) => d.data()['isRead'] == false).length ?? 0;
          final count = pending(friends) + pending(invites) + unread;
          return IconButton(
            tooltip: count == 0 ? 'Inbox' : 'Inbox: $count pending',
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const InboxScreen())),
            icon: Badge(isLabelVisible: count > 0, label: Text(count.toString()),
              child: const Icon(Icons.notifications_outlined)),
          );
          },
        ),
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
        socialHeading('Discussion activity'),
        SocialList(query: DiscussionService.notices, empty: 'No discussion notifications yet.',
          builder: (notice) {
            final data=notice.data();
            return SocialTile(key:ValueKey(notice.id),title:data['title']?.toString()??'Discussion',
              subtitle:data['isRead']==true?'Discussion · View transcript':'New discussion · Watch live or catch up later',
              icon:Icons.sensors,onTap:() async {
                try { if(data['isRead']!=true) await notice.reference.update({'isRead':true}); }
                catch (_) { /* Room access is checked separately by Firestore. */ }
                if (context.mounted) Navigator.push(context,MaterialPageRoute(builder:(_)=>DiscussionRoomScreen(discussionId:data['discussionId'].toString())));
              });
          }),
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
