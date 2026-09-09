import 'package:flutter/material.dart';
import 'package:khudkibook/models/chat_message.dart';
import 'package:khudkibook/models/user_model.dart';
import 'package:khudkibook/services/auth_service.dart';
import 'package:khudkibook/services/chat_service.dart';
import 'package:khudkibook/widgets/skeleton.dart';
import 'package:velocity_x/velocity_x.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final ChatService _chatService = ChatService();
  final AuthService _authService = AuthService();
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  UserProfile? _userProfile;
  static const String _roomId = 'general_chat';

  @override
  void initState() {
    super.initState();
    _loadUser();
  }

  Future<void> _loadUser() async {
    final profile = await _authService.getCurrentUserProfile();
    if (mounted) {
      setState(() => _userProfile = profile);
    }
  }

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty || _userProfile == null) return;

    await _chatService.sendMessage(
      roomId: _roomId,
      user: _userProfile!,
      text: text,
    );

    _messageController.clear();
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        title: Row(
          children: [
            const Icon(Icons.chat, size: 20),
            const SizedBox(width: 8),
            'Community Chat'.text.bold.color(context.primaryColor).xl2.make(),
          ],
        ),
        actions: [
          if (_userProfile?.isAdmin ?? false)
            IconButton(
              icon: const Icon(Icons.admin_panel_settings),
              tooltip: 'You are a moderator',
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Admin: tap "delete" icon on messages to moderate')),
                );
              },
            ),
        ],
      ),
      body: Column(
        children: [
          if (_userProfile == null)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                'Sign in to send messages',
                style: TextStyle(color: context.primaryColor),
              ),
            ),
          Expanded(
            child: StreamBuilder<List<ChatMessage>>(
              stream: _chatService.getMessages(_roomId),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'Unable to load messages.\nCheck your connection.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: context.primaryColor),
                      ),
                    ),
                  );
                }
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const _ChatSkeleton();
                }

                final messages = snapshot.data!;
                if (messages.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 88,
                          height: 88,
                          decoration: BoxDecoration(
                            color: context.isDarkMode
                                ? Colors.orange.withValues(alpha: 0.12)
                                : Colors.orange.withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.forum_outlined,
                              size: 42, color: Colors.orange),
                        ),
                        const SizedBox(height: 16),
                        'No messages yet'.text.xl2.bold.color(context.primaryColor).make(),
                        const SizedBox(height: 4),
                        'Be the first to say hi!'
                            .text
                            .center
                            .color(context.primaryColor.withValues(alpha: 0.6))
                            .make(),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  controller: _scrollController,
                  reverse: true,
                  padding: const EdgeInsets.all(12),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final message = messages[index];
                    final isMe = message.userId == _userProfile?.uid;
                    return _MessageBubble(
                      message: message,
                      isMe: isMe,
                      onDelete: (_userProfile?.isAdmin ?? false)
                          ? () async {
                              await _chatService.deleteMessage(
                                _roomId,
                                message.id,
                                _userProfile!,
                              );
                            }
                          : null,
                    );
                  },
                );
              },
            ),
          ),
          _buildInputBar(context),
        ],
      ),
    );
  }

  Widget _buildInputBar(BuildContext context) {
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          color: context.cardColor,
          border: Border(top: BorderSide(color: context.primaryColor.withValues(alpha: 0.1))),
        ),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _messageController,
                enabled: _userProfile != null,
                maxLines: 3,
                minLines: 1,
                maxLength: 500,
                style: TextStyle(color: context.primaryColor),
                decoration: InputDecoration(
                  hintText: _userProfile == null ? 'Sign in to chat' : 'Type a message...',
                  hintStyle: TextStyle(color: context.primaryColor.withValues(alpha: 0.5)),
                  counterText: '',
                  filled: true,
                  fillColor: context.canvasColor,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                ),
                onSubmitted: (_) => _sendMessage(),
              ),
            ),
            const SizedBox(width: 4),
            IconButton.filled(
              onPressed: _userProfile != null ? _sendMessage : null,
              icon: const Icon(Icons.send),
              tooltip: 'Send',
            ),
          ],
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final ChatMessage message;
  final bool isMe;
  final VoidCallback? onDelete;

  const _MessageBubble({
    required this.message,
    required this.isMe,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.75,
        ),
        decoration: BoxDecoration(
          color: isMe ? Colors.orange.shade600 : context.cardColor,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(isMe ? 16 : 4),
            bottomRight: Radius.circular(isMe ? 4 : 16),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!isMe)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: message.username.text.sm.bold
                    .color(context.primaryColor.withValues(alpha: 0.7))
                    .make(),
              ),
            Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Flexible(
                  child: Text(
                    message.displayText,
                    style: TextStyle(
                      color: isMe
                          ? Colors.white
                          : context.primaryColor,
                      fontStyle: message.isDeleted ? FontStyle.italic : null,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  _formatTime(message.timestamp),
                  style: TextStyle(
                    fontSize: 10,
                    color: isMe
                        ? Colors.white.withValues(alpha: 0.7)
                        : context.primaryColor.withValues(alpha: 0.5),
                  ),
                ),
                if (!isMe && onDelete != null && !message.isDeleted)
                  InkWell(
                    onTap: onDelete!,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: Icon(
                        Icons.delete_outline,
                        size: 16,
                        color: context.primaryColor.withValues(alpha: 0.6),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatTime(DateTime time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}

class _ChatSkeleton extends StatelessWidget {
  const _ChatSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      physics: const NeverScrollableScrollPhysics(),
      itemCount: 6,
      itemBuilder: (context, index) {
        final isRight = index.isEven;
        return Align(
          alignment:
              isRight ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            width: MediaQuery.of(context).size.width * 0.55,
            decoration: BoxDecoration(
              color: context.cardColor,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Skeleton(
              width: double.infinity,
              height: 14,
              borderRadius: 6,
            ),
          ),
        );
      },
    );
  }
}
