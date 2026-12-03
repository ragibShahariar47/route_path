import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../models/models.dart';
import '../services/chat_service.dart';
import '../theme/app_theme.dart';
import '../widgets/rider_app_bar.dart';
import '../widgets/rider_bottom_nav.dart';

class MessagesScreen extends StatefulWidget {
  final ChatService chatService;
  final bool showTrack;
  const MessagesScreen({
    super.key,
    required this.chatService,
    this.showTrack = true,
  });

  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const RiderAppBar(titleOverride: 'Messages'),
      bottomNavigationBar: RiderBottomNav(
        currentIndex: 2,
        showTrack: true,
        showMessages: true,
      ),
      body: StreamBuilder<List<ChatThread>>(
        stream: widget.chatService.watchThreads(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Text('Could not load messages: ${snapshot.error}'),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final threads = snapshot.data!;
          if (threads.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(AppSpacing.lg),
                child: Text(
                  'Share your location with another rider and tap their marker to start a chat.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            itemCount: threads.length,
            separatorBuilder: (_, _) => const Divider(height: 1, indent: 72),
            itemBuilder: (context, index) {
              final thread = threads[index];
              return ListTile(
                onTap: () => context.goNamed(
                  'chat-thread',
                  queryParameters: {
                    'threadId': thread.id,
                    'title': thread.name,
                    'peerPhotoUrl': thread.avatarUrl ?? '',
                  },
                ),
                leading: _PeerAvatar(
                  name: thread.name,
                  photoUrl: thread.avatarUrl,
                ),
                title: Text(
                  thread.name,
                  style: Theme.of(context).textTheme.labelLarge
                      ?.copyWith(fontSize: 15),
                ),
                subtitle: Text(
                  thread.lastMessage,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      thread.timestamp,
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                    if (thread.isUnread) ...[
                      const SizedBox(width: AppSpacing.sm),
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _PeerAvatar extends StatelessWidget {
  final String name;
  final String? photoUrl;

  const _PeerAvatar({required this.name, this.photoUrl});

  @override
  Widget build(BuildContext context) {
    final trimmedName = name.trim();
    final fallback = trimmedName.isEmpty ? '?' : trimmedName[0].toUpperCase();
    return CircleAvatar(
      radius: 24,
      backgroundColor: AppColors.surfaceContainer,
      child: ClipOval(
        child: photoUrl == null || photoUrl!.isEmpty
            ? Center(child: Text(fallback))
            : CachedNetworkImage(
                imageUrl: photoUrl!,
                width: 48,
                height: 48,
                fit: BoxFit.cover,
                placeholder: (context, url) => Center(child: Text(fallback)),
                errorWidget: (context, url, error) =>
                    Center(child: Text(fallback)),
              ),
      ),
    );
  }
}
