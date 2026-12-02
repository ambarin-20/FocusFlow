import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/note_model.dart';

typedef NoteJsonMap = Map<String, dynamic>;
typedef NoteCollectionRef = CollectionReference<NoteJsonMap>;

class NoteRepository {
  NoteRepository({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  NoteCollectionRef _col(String uid) =>
      _db.collection('users').doc(uid).collection('notes');

  Stream<List<NoteModel>> watchNotes(String uid) {
    return _col(uid).snapshots().map(
          (snapshot) => snapshot.docs
              .map((doc) => NoteModel.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }

  Future<NoteModel> add(String uid, NoteModel note) async {
    final docRef = _col(uid).doc();
    await docRef.set({
      ...note.toMap(),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return note.copyWith(id: docRef.id);
  }

  Future<void> update(String uid, NoteModel note) {
    return _col(uid).doc(note.id).update({
      ...note.toMap(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> setPinned(String uid, String noteId, bool isPinned) {
    return _col(uid).doc(noteId).update({
      'isPinned': isPinned,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> delete(String uid, String noteId) {
    return _col(uid).doc(noteId).delete();
  }
}
