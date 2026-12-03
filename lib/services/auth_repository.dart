import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AuthRepository {
  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  AuthRepository({FirebaseAuth? auth, FirebaseFirestore? firestore})
    : _auth = auth ?? FirebaseAuth.instance,
      _firestore = firestore ?? FirebaseFirestore.instance;

  User? get currentUser => _auth.currentUser;
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  Future<UserCredential> signIn({
    required String email,
    required String password,
  }) {
    return _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<UserCredential> signUp({
    required String email,
    required String password,
    required String role,
  }) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final user = credential.user!;
    await saveRole(user: user, role: role);
    return credential;
  }

  Future<void> saveRole({required User user, required String role}) async {
    final userType = role == 'passenger' ? 1 : 2;
    final email = user.email?.trim().toLowerCase();
    final profile = {
      'uid': user.uid,
      'email': email,
      'role': role,
      'userType': userType,
      'displayName': email?.split('@').first ?? '',
      'photoUrl': null,
      'createdAt': FieldValue.serverTimestamp(),
    };
    await _firestore
        .collection('users')
        .doc(user.uid)
        .set(profile, SetOptions(merge: true));
    await _firestore
        .collection('${role}_users')
        .doc(user.uid)
        .set(profile, SetOptions(merge: true));
    await _firestore
        .collection(role == 'passenger' ? 'riders' : 'transporters')
        .doc(user.uid)
        .set(profile, SetOptions(merge: true));
  }

  Future<String?> getRole(String uid) async {
    final document = await _firestore.collection('users').doc(uid).get();
    return document.data()?['role'] as String?;
  }

  Future<Map<String, dynamic>?> getProfile(String uid) async {
    final document = await _firestore.collection('users').doc(uid).get();
    return document.data();
  }

  Future<Map<String, dynamic>?> findUserByEmail(
    String email, {
    String? role,
  }) async {
    final snapshot = await _firestore
        .collection('users')
        .where('email', isEqualTo: email.trim().toLowerCase())
        .limit(1)
        .get();
    if (snapshot.docs.isEmpty) return null;
    final document = snapshot.docs.first;
    final data = document.data();
    final userRole = data['role'] as String?;
    if (role != null && userRole != role) return null;
    return {
      ...data,
      'uid': data['uid'] ?? document.id,
      'role': userRole,
      'displayName': data['displayName'],
      'photoUrl': data['photoUrl'],
    };
  }

  Future<void> saveTransportCompany({
    required User user,
    required String companyId,
    required String companyName,
    String? companyLogoUrl,
  }) async {
    final update = {
      'role': 'transport',
      'userType': 2,
      'companyId': companyId,
      'companyName': companyName,
      'companyLogoUrl': companyLogoUrl,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    final batch = _firestore.batch();
    for (final collection in ['users', 'transport_users', 'transporters']) {
      batch.set(
        _firestore.collection(collection).doc(user.uid),
        update,
        SetOptions(merge: true),
      );
    }
    await batch.commit();
  }

  Future<void> clearTransportCompany(User user) async {
    final update = {
      'companyId': FieldValue.delete(),
      'companyName': FieldValue.delete(),
      'companyLogoUrl': FieldValue.delete(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
    final batch = _firestore.batch();
    for (final collection in ['users', 'transport_users', 'transporters']) {
      batch.set(
        _firestore.collection(collection).doc(user.uid),
        update,
        SetOptions(merge: true),
      );
    }
    await batch.commit();
  }

  Future<void> updateProfile({
    required String uid,
    String? displayName,
    String? photoUrl,
  }) async {
    final update = <String, Object>{};
    if (displayName != null) update['displayName'] = displayName;
    if (photoUrl != null) update['photoUrl'] = photoUrl;
    if (update.isEmpty) return;

    final userDocument = _firestore.collection('users').doc(uid);
    final userSnapshot = await userDocument.get();
    final role = userSnapshot.data()?['role'] as String?;
    final roleCollection = switch (role) {
      'passenger' => 'passenger_users',
      'transport' => 'transport_users',
      _ => throw StateError('Cannot update profile for unknown role: $role'),
    };
    final roleMirror = role == 'passenger' ? 'riders' : 'transporters';

    final batch = _firestore.batch();
    for (final collection in ['users', roleCollection, roleMirror]) {
      batch.set(
        _firestore.collection(collection).doc(uid),
        update,
        SetOptions(merge: true),
      );
    }
    await batch.commit();
  }

  Future<void> saveTransportBus({
    required User user,
    required String busId,
    required String busName,
    required String routeId,
    required String route,
    required List<String> stops,
    String? operatingHours,
    String? serviceType,
    String? companyId,
    String? companyName,
  }) async {
    final update = {
      'role': 'transport',
      'userType': 2,
      'busId': busId,
      'busName': busName,
      'routeId': routeId,
      'route': route,
      'stops': stops,
      'operatingHours': operatingHours,
      'serviceType': serviceType,
      'companyId': companyId,
      'companyName': companyName,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    final batch = _firestore.batch();
    for (final collection in ['users', 'transport_users', 'transporters']) {
      batch.set(
        _firestore.collection(collection).doc(user.uid),
        update,
        SetOptions(merge: true),
      );
    }
    await batch.commit();
  }

  Future<void> signOut() => _auth.signOut();
}
