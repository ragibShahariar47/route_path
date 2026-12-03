import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/models.dart';

class ContactsService {
  final FirebaseFirestore _firestore;

  ContactsService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  Stream<List<SavedContact>> watchContacts(String myUid) {
    return _firestore
        .collection('users')
        .doc(myUid)
        .collection('savedContacts')
        .orderBy('name')
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map(
                (document) =>
                    SavedContact.fromMap(document.id, document.data()),
              )
              .toList(growable: false),
        );
  }

  Future<void> saveContact(String myUid, SavedContact contact) {
    return _firestore
        .collection('users')
        .doc(myUid)
        .collection('savedContacts')
        .doc(contact.uid)
        .set(contact.toMap());
  }

  Future<void> removeContact(String myUid, String contactUid) {
    return _firestore
        .collection('users')
        .doc(myUid)
        .collection('savedContacts')
        .doc(contactUid)
        .delete();
  }
}
