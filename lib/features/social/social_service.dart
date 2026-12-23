import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

typedef SocialDoc = QueryDocumentSnapshot<Map<String, dynamic>>;
typedef SocialQuery = Query<Map<String, dynamic>>;

class SocialService {
  final db = FirebaseFirestore.instance;
  String get uid => FirebaseAuth.instance.currentUser!.uid;
  CollectionReference<Map<String, dynamic>> get profiles => db.collection('publicProfiles');
  CollectionReference<Map<String, dynamic>> get requests => db.collection('friendRequests');
  CollectionReference<Map<String, dynamic>> get invitations => db.collection('groupInvitations');
  SocialQuery get incomingFriends => requests.where('receiverId', isEqualTo: uid);
  SocialQuery get outgoingFriends => requests.where('senderId', isEqualTo: uid);
  SocialQuery get incomingInvites => invitations.where('receiverId', isEqualTo: uid);
  SocialQuery get outgoingInvites => invitations.where('senderId', isEqualTo: uid);
  static String friendId(String from, String to) => from + '_' + to;
  static String inviteId(String groupId, String to) => groupId + '_' + to;
  static bool validCode(String value) => RegExp(r'^[a-zA-Z0-9]{1,128}$').hasMatch(value);

  Future<void> publishMyProfile() async {
    final user = FirebaseAuth.instance.currentUser!;
    final privateProfile = await db.collection('users').doc(user.uid).get();
    final name = (privateProfile.data()?['displayName'] as String? ??
        user.displayName ?? 'TheyTalk member').trim();
    await profiles.doc(user.uid).set({
      'displayName': name.isEmpty ? 'TheyTalk member' :
          (name.length > 80 ? name.substring(0, 80) : name),
    });
  }

  Future<DocumentSnapshot<Map<String, dynamic>>> findFriend(String code) async {
    if (!validCode(code)) throw StateError('Enter a valid friend code.');
    if (code == uid) throw StateError('That is your own friend code.');
    final result = await profiles.doc(code).get();
    if (!result.exists) {
      throw StateError('No profile found. Ask your friend to enable their friend code.');
    }
    return result;
  }

  Future<void> sendFriendRequest(String to) async {
    final from = uid;
    final own = await profiles.doc(from).get();
    if (!own.exists) throw StateError('Enable your own friend code first.');
    final other = await findFriend(to);
    await requests.doc(friendId(from, to)).set({
      'senderId': from,
      'receiverId': to,
      'senderName': own.data()!['displayName'],
      'receiverName': other.data()!['displayName'],
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> respond(SocialDoc doc, bool accept) => doc.reference.update({
    'status': accept ? 'accepted' : 'declined',
    'respondedAt': FieldValue.serverTimestamp(),
  });

  Future<void> remove(SocialDoc doc) => doc.reference.delete();

  String otherId(SocialDoc doc) => doc.data()['senderId'] == uid
      ? doc.data()['receiverId'] as String : doc.data()['senderId'] as String;
  String otherName(SocialDoc doc) => doc.data()['senderId'] == uid
      ? doc.data()['receiverName'] as String : doc.data()['senderName'] as String;

  Future<void> inviteFriend(String groupId, SocialDoc friendship) async {
    final from = uid;
    final to = otherId(friendship);
    if (friendship.data()['status'] != 'accepted') {
      throw StateError('Only accepted friends can be invited.');
    }
    final group = await db.collection('agentGroups').doc(groupId).get();
    if (!group.exists || group.data()?['ownerId'] != from) {
      throw StateError('Only the group owner can send invitations.');
    }
    final own = await profiles.doc(from).get();
    final other = await profiles.doc(to).get();
    if (!own.exists || !other.exists) throw StateError('Friend profile unavailable.');
    await invitations.doc(inviteId(groupId, to)).set({
      'groupId': groupId,
      'groupName': group.data()!['name'],
      'senderId': from,
      'receiverId': to,
      'senderName': own.data()!['displayName'],
      'receiverName': other.data()!['displayName'],
      'friendRequestId': friendship.id,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
}
