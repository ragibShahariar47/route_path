import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class CompanyBadge extends StatelessWidget {
  final String? logoUrl;
  final String name;
  final double size;

  const CompanyBadge({
    super.key,
    this.logoUrl,
    required this.name,
    this.size = 36,
  });

  @override
  Widget build(BuildContext context) {
    final fallback = _InitialFallback(name: name, size: size);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white,
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 5,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: ClipOval(
        child: logoUrl == null || logoUrl!.isEmpty
            ? fallback
            : CachedNetworkImage(
                imageUrl: logoUrl!,
                fit: BoxFit.cover,
                placeholder: (context, url) => fallback,
                errorWidget: (context, url, error) => fallback,
              ),
      ),
    );
  }
}

class BusMarker extends StatelessWidget {
  final String? companyLogoUrl;
  final bool isSelf;
  final Color? color;

  const BusMarker({
    super.key,
    this.companyLogoUrl,
    this.isSelf = false,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final marker = SizedBox(
      width: 52,
      height: 52,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Align(
            alignment: Alignment.center,
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: color ?? AppColors.primary,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x33000000),
                    blurRadius: 5,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: const Icon(
                Icons.directions_bus,
                color: Colors.white,
                size: 23,
              ),
            ),
          ),
          if (companyLogoUrl != null && companyLogoUrl!.isNotEmpty)
            Positioned(
              right: 0,
              bottom: 0,
              child: CompanyBadge(logoUrl: companyLogoUrl, name: '', size: 19),
            ),
          if (isSelf)
            const Positioned.fill(
              child: _PulsingRing(color: AppColors.secondary),
            ),
        ],
      ),
    );
    return marker;
  }
}

class DriverMarker extends StatelessWidget {
  final String? photoUrl;
  final String? companyLogoUrl;
  final bool isSelf;

  const DriverMarker({
    super.key,
    this.photoUrl,
    this.companyLogoUrl,
    this.isSelf = false,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 52,
      height: 52,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Align(
            alignment: Alignment.center,
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.secondary,
                border: Border.all(color: Colors.white, width: 2),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x33000000),
                    blurRadius: 5,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: ClipOval(
                child: photoUrl == null || photoUrl!.isEmpty
                    ? const Icon(Icons.drive_eta, color: Colors.white, size: 23)
                    : CachedNetworkImage(
                        imageUrl: photoUrl!,
                        fit: BoxFit.cover,
                        placeholder: (context, url) => const Icon(
                          Icons.drive_eta,
                          color: Colors.white,
                          size: 23,
                        ),
                        errorWidget: (context, url, error) => const Icon(
                          Icons.drive_eta,
                          color: Colors.white,
                          size: 23,
                        ),
                      ),
              ),
            ),
          ),
          if (companyLogoUrl != null && companyLogoUrl!.isNotEmpty)
            Positioned(
              right: 0,
              bottom: 0,
              child: CompanyBadge(logoUrl: companyLogoUrl, name: '', size: 19),
            ),
          if (isSelf)
            const Positioned.fill(
              child: _PulsingRing(color: AppColors.secondary),
            ),
        ],
      ),
    );
  }
}

class RiderMarker extends StatelessWidget {
  final String? photoUrl;
  final String name;
  final bool isSelf;
  final bool highlight;

  const RiderMarker({
    super.key,
    this.photoUrl,
    required this.name,
    this.isSelf = false,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    const size = 42.0;
    final ringColor = highlight
        ? AppColors.secondary
        : isSelf
        ? AppColors.tertiaryContainer
        : AppColors.primary;
    final fallback = _InitialFallback(name: name, size: size - 6);
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: ringColor,
        shape: BoxShape.circle,
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 5,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: ClipOval(
        child: photoUrl == null || photoUrl!.isEmpty
            ? fallback
            : CachedNetworkImage(
                imageUrl: photoUrl!,
                fit: BoxFit.cover,
                placeholder: (context, url) => fallback,
                errorWidget: (context, url, error) => fallback,
              ),
      ),
    );
  }
}

class AheadBehindChip extends StatelessWidget {
  final double metersAhead;

  const AheadBehindChip({super.key, required this.metersAhead});

  @override
  Widget build(BuildContext context) {
    final distance = metersAhead.abs();
    final formattedDistance = distance >= 1000
        ? '${(distance / 1000).toStringAsFixed(1)} km'
        : '${distance.round()} m';
    final direction = metersAhead >= 0 ? 'ahead' : 'behind';
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppRadius.chip),
        boxShadow: const [
          BoxShadow(
            color: Color(0x22000000),
            blurRadius: 4,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: Text(
        '$formattedDistance $direction',
        style: Theme.of(context).textTheme.labelSmall,
      ),
    );
  }
}

class _InitialFallback extends StatelessWidget {
  final String name;
  final double size;

  const _InitialFallback({required this.name, required this.size});

  @override
  Widget build(BuildContext context) {
    final initial = name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();
    return ColoredBox(
      color: AppColors.surfaceContainerLow,
      child: Center(
        child: Text(
          initial,
          style: TextStyle(
            color: AppColors.primary,
            fontSize: size * 0.48,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _PulsingRing extends StatefulWidget {
  final Color color;

  const _PulsingRing({required this.color});

  @override
  State<_PulsingRing> createState() => _PulsingRingState();
}

class _PulsingRingState extends State<_PulsingRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final progress = _controller.value;
        return Center(
          child: Container(
            width: 38 + 12 * progress,
            height: 38 + 12 * progress,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: widget.color.withValues(alpha: 1 - progress),
                width: 2,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Small circle marking a bus stop on the map.
class StopDot extends StatelessWidget {
  const StopDot({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.primary, width: 2),
      ),
    );
  }
}
