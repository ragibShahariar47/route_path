import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/auth_service.dart';
import '../services/contacts_service.dart';

Future<SavedContact?> showShareWithRiderDialog(
  BuildContext context, {
  required AuthService authService,
  required ContactsService contactsService,
  required String myUid,
}) {
  return showDialog<SavedContact>(
    context: context,
    builder: (context) => _ShareWithRiderDialog(
      authService: authService,
      contactsService: contactsService,
      myUid: myUid,
    ),
  );
}

class _ShareWithRiderDialog extends StatefulWidget {
  final AuthService authService;
  final ContactsService contactsService;
  final String myUid;

  const _ShareWithRiderDialog({
    required this.authService,
    required this.contactsService,
    required this.myUid,
  });

  @override
  State<_ShareWithRiderDialog> createState() => _ShareWithRiderDialogState();
}

class _ShareWithRiderDialogState extends State<_ShareWithRiderDialog> {
  final _emailController = TextEditingController();
  bool _saveAccount = false;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  bool _isValidEmail(String email) {
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email);
  }

  Future<void> _share() async {
    final email = _emailController.text.trim().toLowerCase();
    if (!_isValidEmail(email)) {
      setState(() => _errorMessage = 'Enter a valid email address.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final profile = await widget.authService.findRiderByEmail(email);
      if (!mounted) return;
      if (profile == null) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'No rider account uses that email.';
        });
        return;
      }

      final uid = profile['uid'] as String?;
      if (uid == null || uid.isEmpty) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'No rider account uses that email.';
        });
        return;
      }

      final contact = SavedContact(
        uid: uid,
        email: profile['email'] as String? ?? email,
        name: profile['displayName'] as String? ?? '',
        photoUrl: profile['photoUrl'] as String?,
      );
      if (_saveAccount) {
        await widget.contactsService.saveContact(widget.myUid, contact);
      }
      if (!mounted) return;
      Navigator.of(context).pop(contact);
    } on FirebaseException catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = error.message ?? 'Could not complete the request.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Share with a rider'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _emailController,
              autofocus: true,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                labelText: 'Rider account email',
                errorText: _errorMessage,
              ),
              onChanged: (_) {
                if (_errorMessage != null) {
                  setState(() => _errorMessage = null);
                }
              },
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Save this account'),
              value: _saveAccount,
              onChanged: _isLoading
                  ? null
                  : (value) => setState(() => _saveAccount = value ?? false),
            ),
            StreamBuilder<List<SavedContact>>(
              stream: widget.contactsService.watchContacts(widget.myUid),
              builder: (context, snapshot) {
                final contacts = snapshot.data ?? const <SavedContact>[];
                if (contacts.isEmpty) return const SizedBox.shrink();
                return Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: contacts
                      .map(
                        (contact) => ActionChip(
                          label: Text(
                            contact.name.isEmpty ? contact.email : contact.name,
                          ),
                          onPressed: _isLoading
                              ? null
                              : () {
                                  _emailController.text = contact.email;
                                  setState(() => _errorMessage = null);
                                },
                        ),
                      )
                      .toList(),
                );
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isLoading ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _isLoading ? null : _share,
          child: _isLoading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Share'),
        ),
      ],
    );
  }
}
