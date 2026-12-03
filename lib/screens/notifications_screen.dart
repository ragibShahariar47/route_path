import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../models/models.dart';
import '../services/notifications_service.dart';
import '../theme/app_theme.dart';

class NotificationsScreen extends StatefulWidget {
  final NotificationsService notificationsService;
  const NotificationsScreen({super.key, required this.notificationsService});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<AppNotification> _items = [];

  @override
  void initState() {
    super.initState();
    widget.notificationsService.getNotifications().then((n) {
      if (mounted) setState(() => _items = n);
    });
  }

  IconData _iconFor(NotificationType t) {
    switch (t) {
      case NotificationType.busArriving:
        return Icons.directions_bus;
      case NotificationType.fareChange:
        return Icons.attach_money;
      case NotificationType.message:
        return Icons.chat_bubble_outline;
      case NotificationType.alert:
        return Icons.warning_amber_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () =>
              context.canPop() ? context.pop() : context.goNamed('home'),
        ),
        title: const Text('Notifications'),
      ),
      body: _items.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : ListView.separated(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              itemCount: _items.length,
              separatorBuilder: (_, _) => const Divider(height: 1, indent: 72),
              itemBuilder: (context, i) {
                final n = _items[i];
                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                    child: Icon(
                      _iconFor(n.type),
                      color: AppColors.primary,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    n.title,
                    style: Theme.of(
                      context,
                    ).textTheme.labelLarge?.copyWith(fontSize: 15),
                  ),
                  subtitle: Text(
                    n.body,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  trailing: Text(
                    n.timestamp,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                );
              },
            ),
    );
  }
}
