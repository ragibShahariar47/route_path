import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/auth_service.dart';
import '../services/contacts_service.dart';
import '../services/live_tracking_service.dart';
import '../theme/app_theme.dart';

class LocationSharingScreen extends StatefulWidget {
  final AuthService authService;
  final LiveTrackingService trackingService;
  final ContactsService contactsService;

  const LocationSharingScreen({
    super.key,
    required this.authService,
    required this.trackingService,
    required this.contactsService,
  });

  @override
  State<LocationSharingScreen> createState() => _LocationSharingScreenState();
}

class _LocationSharingScreenState extends State<LocationSharingScreen> {
  final Map<String, Future<Map<String, dynamic>?>> _profileLookups = {};

  String? get _myUid => widget.authService.user?.uid;

  Future<Map<String, dynamic>?> _loadProfile(String uid) {
    return _profileLookups.putIfAbsent(uid, () async {
      final document = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .get();
      return document.data();
    });
  }

  Future<void> _removeViewer(String viewerUid) async {
    final myUid = _myUid;
    if (myUid == null) return;
    try {
      await widget.trackingService.unshare(
        ownerUid: myUid,
        viewerUid: viewerUid,
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not remove viewer: $error')),
        );
      }
    }
  }

  Future<void> _removeContact(SavedContact contact) async {
    final myUid = _myUid;
    if (myUid == null) return;
    try {
      await widget.contactsService.removeContact(myUid, contact.uid);
      _profileLookups.remove(contact.uid);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not delete saved account: $error')),
        );
      }
    }
  }

  Future<void> _stopSharingWithEveryone() async {
    final myUid = _myUid;
    if (myUid == null) return;
    try {
      await widget.trackingService.stopRiderSharing(myUid);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not stop sharing: $error')),
        );
      }
    }
  }

  Widget _viewerTile(String uid, Map<String, SavedContact> contacts) {
    final contact = contacts[uid];
    if (contact != null) {
      return _personTile(
        uid: uid,
        name: contact.name.isEmpty ? contact.email : contact.name,
        subtitle: contact.email,
        onRemove: () => _removeViewer(uid),
      );
    }

    return FutureBuilder<Map<String, dynamic>?>(
      future: _loadProfile(uid),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return ListTile(
            title: Text(uid),
            subtitle: Text('Could not load profile: ${snapshot.error}'),
            trailing: TextButton(
              onPressed: () => _removeViewer(uid),
              child: const Text('Remove'),
            ),
          );
        }
        final profile = snapshot.data;
        final name = profile?['displayName'] as String?;
        final email = profile?['email'] as String?;
        return _personTile(
          uid: uid,
          name: name?.isNotEmpty == true ? name! : email ?? uid,
          subtitle: email,
          onRemove: () => _removeViewer(uid),
        );
      },
    );
  }

  Widget _personTile({
    required String uid,
    required String name,
    String? subtitle,
    required VoidCallback onRemove,
  }) {
    return ListTile(
      key: ValueKey(uid),
      leading: const CircleAvatar(child: Icon(Icons.person_outline)),
      title: Text(name),
      subtitle: subtitle == null ? null : Text(subtitle),
      trailing: TextButton(onPressed: onRemove, child: const Text('Remove')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final myUid = _myUid;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sharing settings'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: myUid == null
          ? const Center(child: Text('Sign in to manage location sharing.'))
          : StreamBuilder<List<SavedContact>>(
              stream: widget.contactsService.watchContacts(myUid),
              builder: (context, contactsSnapshot) {
                if (contactsSnapshot.hasError) {
                  return Center(
                    child: Text(
                      'Could not load saved accounts: ${contactsSnapshot.error}',
                    ),
                  );
                }
                final contacts =
                    contactsSnapshot.data ?? const <SavedContact>[];
                final contactsByUid = {
                  for (final contact in contacts) contact.uid: contact,
                };
                return ListView(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  children: [
                    Text(
                      'Sharing with',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    StreamBuilder<Set<String>>(
                      stream: widget.trackingService.watchMyViewers(myUid),
                      builder: (context, viewersSnapshot) {
                        if (viewersSnapshot.hasError) {
                          return Text(
                            'Could not load sharing viewers: '
                            '${viewersSnapshot.error}',
                          );
                        }
                        if (!viewersSnapshot.hasData) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }
                        final viewers = viewersSnapshot.data!.toList()..sort();
                        if (viewers.isEmpty) {
                          return const ListTile(
                            title: Text('You are not sharing with anyone.'),
                          );
                        }
                        return Column(
                          children: viewers
                              .map((uid) => _viewerTile(uid, contactsByUid))
                              .toList(),
                        );
                      },
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      'Saved accounts',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    if (contactsSnapshot.connectionState ==
                            ConnectionState.waiting &&
                        !contactsSnapshot.hasData)
                      const Center(child: CircularProgressIndicator())
                    else if (contacts.isEmpty)
                      const ListTile(title: Text('No saved accounts yet.'))
                    else
                      ...contacts.map(
                        (contact) => ListTile(
                          key: ValueKey('saved-${contact.uid}'),
                          leading: const CircleAvatar(
                            child: Icon(Icons.person_outline),
                          ),
                          title: Text(
                            contact.name.isEmpty ? contact.email : contact.name,
                          ),
                          subtitle: Text(contact.email),
                          trailing: IconButton(
                            tooltip: 'Delete saved account',
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () => _removeContact(contact),
                          ),
                        ),
                      ),
                    const SizedBox(height: AppSpacing.lg),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: Theme.of(context).colorScheme.error,
                      ),
                      onPressed: _stopSharingWithEveryone,
                      icon: const Icon(Icons.location_off_outlined),
                      label: const Text('Stop sharing with everyone'),
                    ),
                  ],
                );
              },
            ),
    );
  }
}
