import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme/app_theme.dart';
import 'map_markers.dart';

/// The top app bar shared by every rider screen: logo left, notification
/// bell + profile avatar right. Per the design spec, profile and
/// notifications live ONLY here - never duplicated in the bottom nav.
class RiderAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String? titleOverride;
  final String? companyName;
  final String? companyLogoUrl;
  final String? photoUrl;
  final bool showBackButton;
  final VoidCallback? onShare;
  final bool isSharing;

  const RiderAppBar({
    super.key,
    this.titleOverride,
    this.companyName,
    this.companyLogoUrl,
    this.photoUrl,
    this.showBackButton = false,
    this.onShare,
    this.isSharing = false,
  });

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final canGoBack = showBackButton || context.canPop();
    return AppBar(
      automaticallyImplyLeading: false,
      // The "Sharing" label with its green dot needs more room than "Share".
      leadingWidth: (canGoBack ? 48 : 0) + (isSharing ? 128 : 104),
      leading: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (canGoBack)
            IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () => context.pop(),
            ),
          TextButton.icon(
            icon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.location_on_outlined, size: 18),
                if (isSharing) ...[
                  const SizedBox(width: 4),
                  Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      color: AppColors.secondary,
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ],
            ),
            label: Text(isSharing ? 'Sharing' : 'Share'),
            onPressed: onShare ?? () => context.goNamed('location-sharing'),
          ),
        ],
      ),
      centerTitle: true,
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (companyName != null) ...[
            CompanyBadge(logoUrl: companyLogoUrl, name: companyName!, size: 28),
            const SizedBox(width: 6),
          ] else ...[
            Icon(Icons.directions_bus_filled, color: AppColors.primary),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              companyName ?? titleOverride ?? 'RoutePath',
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                color: AppColors.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.notifications_none_rounded),
          tooltip: 'Notifications',
          onPressed: () => context.goNamed('notifications'),
        ),
        Padding(
          padding: const EdgeInsets.only(right: 12, left: 4),
          child: GestureDetector(
            onTap: () => context.goNamed('profile'),
            child: CircleAvatar(
              radius: 18,
              backgroundColor: AppColors.surfaceContainer,
              child: photoUrl == null || photoUrl!.isEmpty
                  ? const Icon(
                      Icons.person,
                      color: AppColors.onSurfaceVariant,
                      size: 20,
                    )
                  : ClipOval(
                      child: SizedBox(
                        width: 36,
                        height: 36,
                        child: CachedNetworkImage(
                          imageUrl: photoUrl!,
                          fit: BoxFit.cover,
                          placeholder: (context, url) => const Icon(
                            Icons.person,
                            color: AppColors.onSurfaceVariant,
                            size: 20,
                          ),
                          errorWidget: (context, url, error) => const Icon(
                            Icons.person,
                            color: AppColors.onSurfaceVariant,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
            ),
          ),
        ),
      ],
    );
  }
}
