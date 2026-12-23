import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';

class DiscussionService {
  static final functions = FirebaseFunctions.instanceFor(region: 'us-central1');
  static final db = FirebaseFirestore.instance;
  static CollectionReference<Map<String,dynamic>> get collection => db.collection('discussions');
  static String get uid => FirebaseAuth.instance.currentUser!.uid;
  static Query<Map<String,dynamic>> get mine => collection.where('ownerId', isEqualTo: uid);
  static Query<Map<String,dynamic>> get notices => db.collection('discussionNotices').where('userId',isEqualTo:uid);
  static Query<Map<String,dynamic>> group(String groupId,String ownerId) =>
      collection.where('groupId',isEqualTo:groupId).where('ownerId',isEqualTo:ownerId);
  static String newRequestId() => collection.doc().id;

  static Future<String> start(String draftId,String requestId) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('Sign in first.');
    await user.reload();
    final current = FirebaseAuth.instance.currentUser;
    if (current == null) throw StateError('Sign in first.');
    if (!current.emailVerified) throw StateError('Verify your email from Profile before starting an AI discussion.');
    await current.getIdToken(true);
    final result = await functions.httpsCallable('startDiscussion').call({
      'draftId':draftId, 'requestId':requestId,
    });
    final data = result.data;
    if (data is! Map || data['discussionId'] is! String) throw StateError('Invalid server response.');
    return data['discussionId'] as String;
  }
  static Future<void> stop(String id) async {
    await functions.httpsCallable('stopDiscussion').call({'discussionId':id});
  }
  static Future<void> summarize(String id) async {
    await functions.httpsCallable('summarizeDiscussion', options: HttpsCallableOptions(
      timeout:const Duration(seconds:100))).call({'discussionId':id});
  }
  static String error(Object error) {
    if (error is FirebaseFunctionsException) {
      if (error.code == 'unavailable' || error.code == 'not-found') {
        return error.message ?? 'The AI backend is unavailable. Check the Firebase Functions deployment.';
      }
      return error.message ?? 'Could not complete this action (' + error.code + ').';
    }
    if (error is StateError) return error.message.toString();
    return 'Unable to complete the request. Check your connection and Firebase setup.';
  }
}

class Discussion {
  Discussion(this.id,this.data);
  final String id;
  final Map<String,dynamic> data;
  String get title => data['title']?.toString() ?? 'Discussion';
  String get topic => data['topic']?.toString() ?? '';
  String get ownerId => data['ownerId']?.toString() ?? '';
  String get status => data['status']?.toString() ?? 'queued';
  String get mode => data['mode']?.toString() ?? '';
  String get speakerId => data['currentSpeakerId']?.toString() ?? '';
  String get finishReason => data['finishReason']?.toString() ?? '';
  String get summaryStatus => data['summaryStatus']?.toString() ?? 'not_requested';
  int get summaryAttempts => data['summaryAttempts'] is int ? data['summaryAttempts'] as int : 0;
  String get summary => data['summary']?.toString() ?? '';
  String get summaryError => data['summaryError']?.toString() ?? '';
  int get minutes => data['durationMinutes'] is int ? data['durationMinutes'] as int : 0;
  int get messageCount => data['messageCount'] is int ? data['messageCount'] as int : 0;
  bool get active => status == 'live' || status == 'queued';
  DateTime? date(String key) => (data[key] as Timestamp?)?.toDate();
  DateTime? get startedAt => date('startedAt');
  DateTime? get endsAt => date('endsAt');
  DateTime? get finishedAt => date('finishedAt');
  DateTime? get createdAt => date('createdAt');
  DateTime? get summaryLeaseUntil => date('summaryLeaseUntil');
  List<Map<String,dynamic>> get agents => (data['agents'] as List? ?? [])
      .whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList();
  static List<Discussion> sorted(QuerySnapshot<Map<String,dynamic>> snap) {
    final items=snap.docs.map((d)=>Discussion(d.id,d.data())).toList();
    items.sort((a,b)=>(b.createdAt?.millisecondsSinceEpoch??0).compareTo(a.createdAt?.millisecondsSinceEpoch??0));
    return items;
  }
  String get statusLabel => switch(status) {
    'live'=>'LIVE', 'queued'=>'STARTING', 'completed'=>'COMPLETED',
    'stopped'=>'STOPPED', 'failed'=>'ENDED WITH ERROR', _=>status.toUpperCase(),
  };
}
