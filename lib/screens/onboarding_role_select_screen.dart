import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';

class OnboardingRoleSelectScreen extends StatefulWidget {
  final AuthService authService;
  const OnboardingRoleSelectScreen({super.key, required this.authService});

  @override
  State<OnboardingRoleSelectScreen> createState() =>
      _OnboardingRoleSelectScreenState();
}

class _OnboardingRoleSelectScreenState
    extends State<OnboardingRoleSelectScreen> {
  String _selected = 'rider';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: AppSpacing.lg),
              Text(
                'Welcome to RoutePath',
                style: Theme.of(context).textTheme.headlineLarge,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                "Choose how you'll use the app",
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.lg),
              _RoleCard(
                icon: Icons.person,
                title: 'Rider',
                subtitle: 'Find routes and fares',
                selected: _selected == 'rider',
                onTap: () => setState(() => _selected = 'rider'),
              ),
              const SizedBox(height: AppSpacing.sm),
              _RoleCard(
                icon: Icons.directions_bus,
                title: 'Transport operator',
                subtitle: 'Share live location',
                selected: _selected == 'operator',
                onTap: () => setState(() => _selected = 'operator'),
              ),
              const Spacer(),
              ElevatedButton(
                onPressed: () {
                  widget.authService.setRole(_selected);
                  context.goNamed('auth');
                },
                child: const Text('Continue'),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  const _RoleCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              color: selected ? AppColors.primary : AppColors.onSurfaceVariant,
            ),
            const SizedBox(width: AppSpacing.sm),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(
                    context,
                  ).textTheme.labelLarge?.copyWith(fontSize: 15),
                ),
                Text(subtitle, style: Theme.of(context).textTheme.bodyMedium),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
