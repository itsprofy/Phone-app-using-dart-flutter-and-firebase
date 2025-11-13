import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../viewmodels/chat_view_model.dart';
import '../../viewmodels/auth_view_model.dart';
import '../../services/auth_service.dart';
import '../../services/chat_service.dart';
import '../../services/storage_service.dart';
import '../../services/location_service.dart';
import '../../models/chat_model.dart';
import '../../utils/app_theme.dart';
import '../../routes/app_router.dart';

class ChatListScreen extends StatefulWidget {
  const ChatListScreen({super.key});

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  final TextEditingController _searchController = TextEditingController();
  bool _isSearching = false;
  ChatViewModel? _chatViewModel;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authViewModel = Provider.of<AuthViewModel>(context, listen: false);
    final currentUserId = authViewModel.currentUser?.id ?? '';
    
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (context) {
            _chatViewModel = ChatViewModel(
              currentUserId: currentUserId,
              chatService: Provider.of<ChatService>(context, listen: false),
              storageService: Provider.of<StorageService>(context, listen: false),
              locationService: Provider.of<LocationService>(context, listen: false),
            );
            return _chatViewModel!;
          },
        ),
      ],
      child: Consumer<ChatViewModel>(
        builder: (context, chatViewModel, child) {
          return Scaffold(
            appBar: AppBar(
              title: _isSearching
                  ? TextField(
                      controller: _searchController,
                      decoration: const InputDecoration(
                        hintText: 'Search users...',
                        border: InputBorder.none,
                      ),
                      onChanged: (value) {
                        chatViewModel.searchUsers(value);
                      },
                    )
                  : const Text('Chats'),
              actions: [
                // Search button
                IconButton(
                  icon: Icon(_isSearching ? Icons.close : Icons.search),
                  onPressed: () {
                    setState(() {
                      _isSearching = !_isSearching;
                      if (!_isSearching) {
                        _searchController.clear();
                        chatViewModel.clearSearchResults();
                      }
                    });
                  },
                ),
                // Profile button
                IconButton(
                  icon: const Icon(Icons.person_outline),
                  onPressed: () => context.go('/profile'),
                ),
              ],
            ),
            body: _isSearching
                ? _buildSearchResults(chatViewModel)
                : _buildChatList(chatViewModel, currentUserId),
            floatingActionButton: !_isSearching
                ? FloatingActionButton(
                    onPressed: () {
                      setState(() {
                        _isSearching = true;
                      });
                    },
                    child: const Icon(Icons.chat),
                  )
                : null,
          );
        },
      ),
    );
  }

  Widget _buildChatList(ChatViewModel viewModel, String currentUserId) {
    if (viewModel.isLoading && viewModel.chats.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (viewModel.chats.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.chat_bubble_outline,
              size: 80,
              color: Colors.grey,
            ),
            const SizedBox(height: 16),
            const Text(
              'No chats yet',
              style: AppTheme.subheadingStyle,
            ),
            const SizedBox(height: 8),
            const Text(
              'Start a conversation by searching for users',
              style: AppTheme.captionStyle,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () {
                setState(() {
                  _isSearching = true;
                });
              },
              icon: const Icon(Icons.search),
              label: const Text('Search Users'),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () async {
        viewModel.refreshChats();
        // Wait a bit for the refresh to complete
        await Future.delayed(const Duration(milliseconds: 500));
      },
      child: ListView.builder(
        key: ValueKey('chat_list_${viewModel.chats.length}'),
        itemCount: viewModel.chats.length,
        itemBuilder: (context, index) {
          final chat = viewModel.chats[index];
          return _buildChatTile(chat, currentUserId);
        },
      ),
    );
  }

  Widget _buildChatTile(ChatModel chat, String currentUserId) {
    final unreadCount = chat.unreadCount[currentUserId] ?? 0;
    final chatName = chat.getChatName(currentUserId);
    final isLastMessageFromMe = chat.lastMessageSender == currentUserId;
    final lastMessageTime = chat.lastMessageTime;
    final lastMessageTimeFormatted = _formatMessageTime(lastMessageTime);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      elevation: unreadCount > 0 ? 3 : 1,
      color: unreadCount > 0 ? Colors.blue.shade50 : null,
      child: ListTile(
        leading: Stack(
          children: [
            CircleAvatar(
              backgroundColor: Colors.indigoAccent.shade100,
              child: chat.isGroup
                  ? (chat.groupImage != null
                      ? CachedNetworkImage(
                          imageUrl: chat.groupImage!,
                          placeholder: (context, url) =>
                              const CircularProgressIndicator(),
                          errorWidget: (context, url, error) =>
                              const Icon(Icons.group),
                          fit: BoxFit.cover,
                        )
                      : const Icon(Icons.group, color: Colors.white))
                  : Text(
                      chatName.isNotEmpty ? chatName[0].toUpperCase() : '?',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
            ),
            // Small notification dot on avatar if there are unread messages
            if (unreadCount > 0)
              Positioned(
                right: 0,
                top: 0,
                child: Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    color: Colors.red,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                ),
              ),
          ],
        ),
        title: Text(
          chatName,
          style: TextStyle(
            fontWeight: unreadCount > 0 ? FontWeight.bold : FontWeight.normal,
            fontSize: 16,
            color: unreadCount > 0 ? Colors.black : null,
          ),
        ),
        subtitle: Row(
          children: [
            if (isLastMessageFromMe)
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Icon(
                  Icons.done_all,
                  size: 14,
                  color: unreadCount > 0 ? Colors.blue : Colors.grey,
                ),
              ),
            Expanded(
              child: Text(
                chat.lastMessage.isNotEmpty ? chat.lastMessage : 'No messages yet',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: unreadCount > 0 ? Colors.black87 : Colors.grey.shade600,
                  fontWeight: unreadCount > 0 ? FontWeight.w600 : FontWeight.normal,
                  fontSize: 14,
                ),
              ),
            ),
          ],
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              lastMessageTimeFormatted,
              style: TextStyle(
                fontSize: 11,
                color: unreadCount > 0 ? Colors.indigoAccent : Colors.grey,
                fontWeight: unreadCount > 0 ? FontWeight.bold : FontWeight.normal,
              ),
            ),
            const SizedBox(height: 4),
            if (unreadCount > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.red,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.red.withOpacity(0.3),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                constraints: const BoxConstraints(
                  minWidth: 24,
                  minHeight: 24,
                ),
                child: Text(
                  unreadCount > 99 ? '99+' : unreadCount.toString(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
          ],
        ),
        onTap: () {
          AppRouter.navigateToChatRoom(context, chat.id);
        },
        onLongPress: () {
          _showChatOptions(context, chat);
        },
      ),
    );
  }

  Widget _buildSearchResults(ChatViewModel viewModel) {
    if (viewModel.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_searchController.text.isEmpty) {
      return const Center(
        child: Text('Type to search for users'),
      );
    }

    if (viewModel.searchResults.isEmpty) {
      return const Center(
        child: Text('No users found'),
      );
    }

    return ListView.builder(
      itemCount: viewModel.searchResults.length,
      itemBuilder: (context, index) {
        final user = viewModel.searchResults[index];
        return ListTile(
          leading: CircleAvatar(
            backgroundColor: Colors.indigoAccent.shade100,
            backgroundImage: user.photoUrl != null
                ? CachedNetworkImageProvider(user.photoUrl!)
                : null,
            child: user.photoUrl == null
                ? Text(
                    user.displayName.isNotEmpty
                        ? user.displayName[0].toUpperCase()
                        : '?',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  )
                : null,
          ),
          title: Text(user.displayName),
          subtitle: Text(
            user.isOnline ? 'Online' : 'Offline',
            style: TextStyle(
              color: user.isOnline ? Colors.green : Colors.grey,
            ),
          ),
          onTap: () async {
            // Prevent multiple rapid taps
            if (viewModel.isLoading) return;
            
            try {
              // Create or get chat with this user
              final chatId = await viewModel.createOrGetChat(user.id);
              if (chatId.isNotEmpty && context.mounted) {
                // Clear search and close search mode
                setState(() {
                  _isSearching = false;
                  _searchController.clear();
                });
                viewModel.clearSearchResults();
                
                // Navigate to chat room
                AppRouter.navigateToChatRoom(context, chatId);
              } else if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Failed to create chat. Please try again.'),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            } catch (e) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Error: ${e.toString()}'),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            }
          },
        );
      },
    );
  }

  String _formatMessageTime(DateTime dateTime) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = DateTime(now.year, now.month, now.day - 1);
    final messageDate = DateTime(dateTime.year, dateTime.month, dateTime.day);

    if (messageDate == today) {
      // Today, show time
      return DateFormat('HH:mm').format(dateTime);
    } else if (messageDate == yesterday) {
      // Yesterday
      return 'Yesterday';
    } else if (now.difference(dateTime).inDays < 7) {
      // Within a week, show day name
      return DateFormat('EEEE').format(dateTime);
    } else {
      // Older, show date
      return DateFormat('dd/MM/yyyy').format(dateTime);
    }
  }

  void _showChatOptions(BuildContext context, ChatModel chat) {
    showModalBottomSheet(
      context: context,
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: const Text('Delete Chat'),
                onTap: () {
                  Navigator.pop(context);
                  _confirmDeleteChat(context, chat);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  void _confirmDeleteChat(BuildContext context, ChatModel chat) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Chat'),
        content: const Text(
            'Are you sure you want to delete this chat? All messages will be permanently deleted.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              final viewModel =
                  Provider.of<ChatViewModel>(context, listen: false);
              await viewModel.deleteChat(chat.id);
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
} 