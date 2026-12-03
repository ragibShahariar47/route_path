import 'package:cloud_firestore/cloud_firestore.dart';

import 'auth_service.dart';
import '../models/models.dart';

class ChatService {
  final FirebaseFirestore _firestore;
  final AuthService authService;

  ChatService({required this.authService, FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  String get currentUserId => authService.user?.uid ?? '';

  Future<List<ChatThread>> getThreads() async {
    final snapshot = await _firestore
        .collection('chats')
        .where('participantIds', arrayContains: currentUserId)
        .orderBy('updatedAt', descending: true)
        .get();
    return snapshot.docs.map(_parseThread).toList();
  }

  Stream<List<ChatThread>> watchThreads() {
    return _firestore
        .collection('chats')
        .where('participantIds', arrayContains: currentUserId)
        .orderBy('updatedAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs.map(_parseThread).toList());
  }

  Future<List<ChatMessage>> getMessages(String threadId) async {
    final snapshot = await _firestore
        .collection('chats')
        .doc(threadId)
        .collection('messages')
        .orderBy('sentAt')
        .get();
    return snapshot.docs.map(_parseMessage).toList();
  }

  Stream<List<ChatMessage>> watchMessages(String threadId) {
    return _firestore
        .collection('chats')
        .doc(threadId)
        .collection('messages')
        .orderBy('sentAt')
        .snapshots()
        .map((snapshot) => snapshot.docs.map(_parseMessage).toList());
  }

  Future<String> startConversation({
    required String peerId,
    required String peerName,
    String? peerPhotoUrl,
  }) async {
    final myUid = currentUserId;
    final participantIds = [myUid, peerId]..sort();
    final id = participantIds.join('_');
    final myName =
        authService.displayName ??
        authService.user?.email?.split('@').first ??
        '';
    await _firestore.collection('chats').doc(id).set({
      'title': peerName,
      'participantIds': participantIds,
      'participantProfiles': {
        myUid: {'name': myName, 'photoUrl': authService.photoUrl},
        peerId: {'name': peerName, 'photoUrl': peerPhotoUrl},
      },
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    return id;
  }

  Future<void> sendMessage(String threadId, String text) async {
    if (currentUserId.isEmpty) {
      throw StateError('You must be signed in to send messages.');
    }
    if (authService.isTransport) {
      throw StateError('Transport users cannot send messages.');
    }
    final chat = _firestore.collection('chats').doc(threadId);
    await chat.collection('messages').add({
      'text': text,
      'senderId': currentUserId,
      'sentAt': FieldValue.serverTimestamp(),
    });
    await chat.set({
      'lastMessage': text,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  ChatThread _parseThread(
    QueryDocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();
    final participantIds = (data['participantIds'] as List<dynamic>? ?? [])
        .whereType<String>()
        .toList();
    final peerUid = participantIds
        .where((uid) => uid != currentUserId)
        .firstOrNull;
    final profiles = data['participantProfiles'];
    final peerProfile = profiles is Map && peerUid != null
        ? profiles[peerUid]
        : null;
    final profile = peerProfile is Map
        ? Map<Object?, Object?>.from(peerProfile)
        : const <Object?, Object?>{};

    return ChatThread(
      id: document.id,
      name:
          profile['name'] as String? ??
          data['title'] as String? ??
          'Conversation',
      lastMessage: data['lastMessage'] as String? ?? '',
      timestamp: _formatTimestamp(data['updatedAt']),
      avatarUrl: profile['photoUrl'] as String?,
      peerUid: peerUid,
      isUnread: data['unreadFor'] == currentUserId,
    );
  }

  ChatMessage _parseMessage(
    QueryDocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();
    return ChatMessage(
      text: data['text'] as String? ?? '',
      isMe: data['senderId'] == currentUserId,
      timestamp: _formatTimestamp(data['sentAt']),
    );
  }

  String _formatTimestamp(Object? value) {
    if (value is Timestamp) {
      return '${value.toDate().hour}:${value.toDate().minute.toString().padLeft(2, '0')}';
    }
    return '';
  }
}
