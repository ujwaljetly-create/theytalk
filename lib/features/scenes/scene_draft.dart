import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class SceneDraft {
  SceneDraft(this.id, this.data);
  final String id;
  final Map<String, dynamic> data;
  static CollectionReference<Map<String, dynamic>> get collection =>
      FirebaseFirestore.instance.collection('sceneDrafts');
  static Query<Map<String, dynamic>> get mine => collection.where(
    'ownerId', isEqualTo: FirebaseAuth.instance.currentUser!.uid);
  String get title => data['title']?.toString() ?? 'Untitled scene';
  String get topic => data['topic']?.toString() ?? '';
  String get groupId => data['groupId']?.toString() ?? '';
  String get mode => data['mode']?.toString() ?? 'Structured debate';
  int get minutes => data['durationMinutes'] is int ? data['durationMinutes'] as int : 10;
  List<String> strings(String key) => (data[key] as List? ?? []).map((e) => e.toString()).toList();
  List<String> get agentIds => strings('agentIds');
  List<String> get agentNames => strings('agentNames');
  List<String> get agentRoles => strings('agentRoles');
  List<int> get portraits => (data['portraits'] as List? ?? []).map((e) => e is int ? e : 0).toList();
  Timestamp? get updatedAt => data['updatedAt'] as Timestamp?;
  static List<SceneDraft> sorted(QuerySnapshot<Map<String, dynamic>> snap) {
    final result = snap.docs.map((d) => SceneDraft(d.id, d.data())).toList();
    result.sort((a, b) => (b.updatedAt?.millisecondsSinceEpoch ?? 0).compareTo(a.updatedAt?.millisecondsSinceEpoch ?? 0));
    return result;
  }
}
