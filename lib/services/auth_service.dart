import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import 'auth_repository.dart';

enum AuthStatus { loading, signedOut, signedIn }

class AuthService extends ChangeNotifier {
  final AuthRepository repository;
  late final StreamSubscription<User?> _authSubscription;

  AuthStatus status = AuthStatus.loading;
  User? user;
  String? currentUserRole;
  String? transportCompanyId;
  String? transportCompanyName;
  String? transportCompanyLogoUrl;
  String? transportBusId;
  String? transportBusName;
  String? transportRouteId;
  List<String> transportStops = [];
  String? displayName;
  String? photoUrl;
  String? pendingRole;
  String? errorMessage;

  AuthService({AuthRepository? repository})
    : repository = repository ?? AuthRepository() {
    _authSubscription = this.repository.authStateChanges.listen(
      _onAuthStateChanged,
    );
  }

  bool get isSignedIn => status == AuthStatus.signedIn && user != null;
  bool get isTransport => currentUserRole == 'transport';
  bool get isRider => currentUserRole == 'passenger';
  bool get hasCompany => (transportCompanyId ?? '').isNotEmpty;

  Future<void> _onAuthStateChanged(User? nextUser) async {
    user = nextUser;
    if (nextUser == null) {
      status = AuthStatus.signedOut;
      currentUserRole = null;
      transportCompanyId = null;
      transportCompanyName = null;
      transportCompanyLogoUrl = null;
      transportBusId = null;
      transportBusName = null;
      transportRouteId = null;
      transportStops = [];
      displayName = null;
      photoUrl = null;
    } else {
      try {
        final profile = await repository.getProfile(nextUser.uid);
        currentUserRole = profile?['role'] as String? ?? pendingRole;
        transportCompanyId = profile?['companyId'] as String?;
        transportCompanyName = profile?['companyName'] as String?;
        transportCompanyLogoUrl = profile?['companyLogoUrl'] as String?;
        transportBusId = profile?['busId'] as String?;
        transportBusName = profile?['busName'] as String?;
        transportRouteId = profile?['routeId'] as String?;
        transportStops = (profile?['stops'] as List<dynamic>? ?? [])
            .whereType<String>()
            .toList();
        displayName = profile?['displayName'] as String?;
        photoUrl = profile?['photoUrl'] as String?;
      } on FirebaseException {
        currentUserRole = pendingRole;
      }
      status = AuthStatus.signedIn;
    }
    notifyListeners();
  }

  void setRole(String role) {
    pendingRole = role == 'rider' ? 'passenger' : 'transport';
    notifyListeners();
  }

  Future<void> signInWithEmail(String email, String password) async {
    errorMessage = null;
    try {
      await repository.signIn(email: email, password: password);
    } on FirebaseAuthException catch (error) {
      errorMessage = _messageFor(error);
      rethrow;
    } on FirebaseException catch (error) {
      errorMessage = error.message ?? 'Could not load your account profile.';
      rethrow;
    }
  }

  Future<void> signUpWithEmail(String email, String password) async {
    errorMessage = null;
    try {
      await repository.signUp(
        email: email,
        password: password,
        role: pendingRole ?? 'passenger',
      );
    } on FirebaseAuthException catch (error) {
      errorMessage = _messageFor(error);
      rethrow;
    } on FirebaseException catch (error) {
      errorMessage =
          error.message ??
          'Account created, but the profile could not be saved.';
      rethrow;
    }
  }

  Future<void> signOut() async {
    await repository.signOut();
  }

  Future<Map<String, dynamic>?> findUserByEmail(String email) {
    return repository.findUserByEmail(email);
  }

  Future<void> saveTransportCompany({
    required String companyId,
    required String companyName,
    String? logoUrl,
  }) async {
    final currentUser = user;
    if (currentUser == null) throw StateError('You must be signed in.');

    await repository.saveTransportCompany(
      user: currentUser,
      companyId: companyId,
      companyName: companyName,
      companyLogoUrl: logoUrl,
    );
    transportCompanyId = companyId;
    transportCompanyName = companyName;
    transportCompanyLogoUrl = logoUrl;
    notifyListeners();
  }

  Future<void> changeTransportCompany() async {
    final currentUser = user;
    if (currentUser == null) throw StateError('You must be signed in.');

    await repository.clearTransportCompany(currentUser);
    transportCompanyId = null;
    transportCompanyName = null;
    transportCompanyLogoUrl = null;
    transportBusId = null;
    transportBusName = null;
    transportRouteId = null;
    transportStops = [];
    notifyListeners();
  }

  Future<Map<String, dynamic>?> findRiderByEmail(String email) async {
    final profile = await repository.findUserByEmail(email, role: 'passenger');
    if (profile?['uid'] == user?.uid) return null;
    return profile;
  }

  Future<void> updateProfilePhoto(String url) async {
    final currentUser = user;
    if (currentUser == null) throw StateError('You must be signed in.');

    await repository.updateProfile(uid: currentUser.uid, photoUrl: url);
    photoUrl = url;
    notifyListeners();
  }

  Future<void> saveTransportBus({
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
    final currentUser = user;
    if (currentUser == null) throw StateError('You must be signed in.');
    await repository.saveTransportBus(
      user: currentUser,
      busId: busId,
      busName: busName,
      routeId: routeId,
      route: route,
      stops: stops,
      operatingHours: operatingHours,
      serviceType: serviceType,
      companyId: companyId,
      companyName: companyName,
    );
    transportBusId = busId;
    transportBusName = busName;
    transportRouteId = routeId;
    transportStops = List<String>.from(stops);
    notifyListeners();
  }

  String _messageFor(FirebaseAuthException error) {
    switch (error.code) {
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
        return 'Email or password is incorrect.';
      case 'email-already-in-use':
        return 'An account already exists for this email.';
      case 'weak-password':
        return 'Choose a stronger password.';
      case 'invalid-email':
        return 'Enter a valid email address.';
      default:
        return error.message ?? 'Authentication failed. Please try again.';
    }
  }

  @override
  void dispose() {
    _authSubscription.cancel();
    super.dispose();
  }
}
