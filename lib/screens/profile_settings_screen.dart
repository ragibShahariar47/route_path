import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../services/auth_service.dart';
import '../services/live_tracking_service.dart';
import '../services/operator_sharing_service.dart';
import '../theme/app_theme.dart';
import '../widgets/map_markers.dart';

class ProfileSettingsScreen extends StatefulWidget {
  final AuthService authService;
  final LiveTrackingService trackingService;
  final OperatorSharingService operatorSharing;

  const ProfileSettingsScreen({
    super.key,
    required this.authService,
    required this.trackingService,
    required this.operatorSharing,
  });

  @override
  State<ProfileSettingsScreen> createState() => _ProfileSettingsScreenState();
}

class _ProfileSettingsScreenState extends State<ProfileSettingsScreen> {
  final _imagePicker = ImagePicker();
  bool _isUploadingPhoto = false;
  bool _isChangingCompany = false;

  Future<void> _pickProfilePhoto() async {
    final user = widget.authService.user;
    if (user == null || _isUploadingPhoto) return;

    try {
      final image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
        maxWidth: 512,
      );
      if (image == null || !mounted) return;
      setState(() => _isUploadingPhoto = true);
      final reference = FirebaseStorage.instance.ref(
        'profile_photos/${user.uid}.jpg',
      );
      await reference.putData(
        await image.readAsBytes(),
        SettableMetadata(contentType: 'image/jpeg'),
      );
      final downloadUrl = await reference.getDownloadURL();
      await widget.authService.updateProfilePhoto(downloadUrl);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update profile photo: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploadingPhoto = false);
    }
  }

  Future<void> _changeCompany() async {
    if (_isChangingCompany) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Change transport company?'),
        content: const Text(
          'You will need to select your new transport company.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Change company'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final uid = widget.authService.user?.uid;
    if (uid == null) return;
    setState(() => _isChangingCompany = true);
    try {
      await widget.operatorSharing.stop();
      await widget.trackingService.stopOperatorSharing(uid);
      await widget.authService.changeTransportCompany();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not change company: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _isChangingCompany = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final authService = widget.authService;
    final email = authService.user?.email ?? '';
    final name =
        authService.displayName ??
        (email.contains('@') ? email.substring(0, email.indexOf('@')) : email);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () =>
              context.canPop() ? context.pop() : context.goNamed('home'),
        ),
        title: const Text('Profile'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          Center(
            child: GestureDetector(
              onTap: _pickProfilePhoto,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CircleAvatar(
                    radius: 40,
                    backgroundColor: AppColors.surfaceContainer,
                    child: ClipOval(
                      child:
                          authService.photoUrl == null ||
                              authService.photoUrl!.isEmpty
                          ? const SizedBox(
                              width: 80,
                              height: 80,
                              child: Icon(Icons.person, size: 40),
                            )
                          : CachedNetworkImage(
                              imageUrl: authService.photoUrl!,
                              width: 80,
                              height: 80,
                              fit: BoxFit.cover,
                              placeholder: (context, url) => const Icon(
                                Icons.person,
                                size: 40,
                                color: AppColors.onSurfaceVariant,
                              ),
                              errorWidget: (context, url, error) => const Icon(
                                Icons.person,
                                size: 40,
                                color: AppColors.onSurfaceVariant,
                              ),
                            ),
                    ),
                  ),
                  if (_isUploadingPhoto)
                    const SizedBox(
                      width: 80,
                      height: 80,
                      child: CircularProgressIndicator(),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Center(
            child: Text(
              name.isEmpty ? 'RoutePath user' : name,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
          ),
          Center(
            child: Text(email, style: Theme.of(context).textTheme.bodyMedium),
          ),
          if (authService.isTransport) ...[
            const SizedBox(height: AppSpacing.lg),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: CompanyBadge(
                      logoUrl: authService.transportCompanyLogoUrl,
                      name: authService.transportCompanyName ?? 'Company',
                      size: 44,
                    ),
                    title: Text(
                      authService.transportCompanyName ?? 'No company selected',
                    ),
                    subtitle: Text(
                      authService.transportBusName ?? 'No bus selected',
                    ),
                  ),
                  const Divider(height: 1),
                  _SettingsRow(
                    icon: Icons.directions_bus,
                    label: 'Change bus',
                    onTap: () => context.pushNamed('bus-selection'),
                  ),
                  const Divider(height: 1),
                  _SettingsRow(
                    icon: Icons.swap_horiz,
                    label: 'Change company',
                    onTap: _isChangingCompany ? () {} : _changeCompany,
                  ),
                ],
              ),
            ),
            if (_isChangingCompany)
              const Center(child: CircularProgressIndicator()),
          ],
          const SizedBox(height: AppSpacing.lg),
          _SettingsRow(
            icon: Icons.bookmark_outline,
            label: 'Saved places',
            onTap: () {},
          ),
          _SettingsRow(
            icon: Icons.payment,
            label: 'Payment and rewards',
            onTap: () {},
          ),
          _SettingsRow(
            icon: Icons.notifications_none,
            label: 'Notification preferences',
            onTap: () {},
          ),
          _SettingsRow(
            icon: Icons.help_outline,
            label: 'Help and support',
            onTap: () {},
          ),
          const SizedBox(height: AppSpacing.md),
          _SettingsRow(
            icon: Icons.logout,
            label: 'Log out',
            isDestructive: true,
            onTap: () async {
              try {
                // Remove the live entry while still signed in.
                await widget.operatorSharing.stop();
              } catch (_) {
                // Offline: the server removes it when the connection drops.
              }
              await authService.signOut();
              if (context.mounted) {
                context.goNamed('onboarding');
              }
            },
          ),
        ],
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isDestructive;

  const _SettingsRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.isDestructive = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = isDestructive ? AppColors.error : AppColors.onSurface;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        icon,
        color: isDestructive ? AppColors.error : AppColors.onSurfaceVariant,
      ),
      title: Text(
        label,
        style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: color),
      ),
      trailing: isDestructive
          ? null
          : const Icon(Icons.chevron_right, color: AppColors.onSurfaceVariant),
      onTap: onTap,
    );
  }
}
