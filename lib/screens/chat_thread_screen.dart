import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../models/models.dart';
import '../services/chat_service.dart';
import '../theme/app_theme.dart';

class ChatThreadScreen extends StatefulWidget {
  final ChatService chatService;
  final String threadId;
  final String title;
  final String? peerPhotoUrl;
  const ChatThreadScreen({
    super.key,
    required this.chatService,
    required this.threadId,
    required this.title,
    this.peerPhotoUrl,
  });

  @override
  State<ChatThreadScreen> createState() => _ChatThreadScreenState();
}

class _ChatThreadScreenState extends State<ChatThreadScreen> {
  final _inputCtrl = TextEditingController();
  final _scrollController = ScrollController();
  bool _isSending = false;
  String? _lastScrolledMessage;

  @override
  void dispose() {
    _inputCtrl.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _inputCtrl.text.trim();
    if (text.isEmpty || _isSending) return;
    setState(() => _isSending = true);
    try {
      await widget.chatService.sendMessage(widget.threadId, text);
      if (!mounted) return;
      _inputCtrl.clear();
      setState(() {});
    } on StateError catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not send message: $error')));
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  void _scrollToNewest(List<ChatMessage> messages) {
    if (messages.isEmpty) return;
    final newest = messages.last;
    final signature = '${messages.length}:${newest.timestamp}:${newest.text}';
    if (_lastScrolledMessage == signature) return;
    _lastScrolledMessage = signature;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
        title: Row(
          children: [
            _PeerAvatar(photoUrl: widget.peerPhotoUrl, title: widget.title),
            const SizedBox(width: 8),
            Flexible(
              child: Text(widget.title, overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<List<ChatMessage>>(
              stream: widget.chatService.watchMessages(widget.threadId),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Text('Could not load messages: ${snapshot.error}'),
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final messages = snapshot.data!;
                _scrollToNewest(messages);
                return ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(AppSpacing.md),
                  itemCount: messages.length,
                  itemBuilder: (context, i) {
                    final message = messages[i];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: Row(
                        mainAxisAlignment: message.isMe
                            ? MainAxisAlignment.end
                            : MainAxisAlignment.start,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          if (!message.isMe) ...[
                            _PeerAvatar(
                              photoUrl: widget.peerPhotoUrl,
                              title: widget.title,
                              radius: 14,
                            ),
                            const SizedBox(width: AppSpacing.xs),
                          ],
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            constraints: BoxConstraints(
                              maxWidth: MediaQuery.of(context).size.width * 0.7,
                            ),
                            decoration: BoxDecoration(
                              color: message.isMe
                                  ? AppColors.primary
                                  : AppColors.surfaceContainer,
                              borderRadius: BorderRadius.circular(
                                AppRadius.card,
                              ),
                            ),
                            child: Text(
                              message.text,
                              style: TextStyle(
                                color: message.isMe
                                    ? AppColors.onPrimary
                                    : AppColors.onSurface,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _inputCtrl,
                      decoration: const InputDecoration(
                        hintText: 'Type a message',
                      ),
                      onChanged: (_) => setState(() {}),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  IconButton.filled(
                    onPressed: _inputCtrl.text.trim().isEmpty || _isSending
                        ? null
                        : _send,
                    icon: const Icon(Icons.send),
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PeerAvatar extends StatelessWidget {
  final String? photoUrl;
  final String title;
  final double radius;

  const _PeerAvatar({
    required this.photoUrl,
    required this.title,
    this.radius = 16,
  });

  @override
  Widget build(BuildContext context) {
    final trimmedTitle = title.trim();
    final initial = trimmedTitle.isEmpty ? '?' : trimmedTitle[0].toUpperCase();
    return CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.surfaceContainer,
      child: ClipOval(
        child: photoUrl == null || photoUrl!.isEmpty
            ? Text(initial)
            : CachedNetworkImage(
                imageUrl: photoUrl!,
                width: radius * 2,
                height: radius * 2,
                fit: BoxFit.cover,
                placeholder: (context, url) => Center(child: Text(initial)),
                errorWidget: (context, url, error) =>
                    Center(child: Text(initial)),
              ),
      ),
    );
  }
}
