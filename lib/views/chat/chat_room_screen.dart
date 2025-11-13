import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../viewmodels/chat_view_model.dart';
import '../../viewmodels/auth_view_model.dart';
import '../../services/auth_service.dart';
import '../../services/chat_service.dart';
import '../../services/storage_service.dart';
import '../../services/location_service.dart';
import '../../models/message_model.dart';
import '../../models/chat_model.dart';
import '../../utils/app_theme.dart';
import '../../utils/error_handler.dart';
import '../../routes/app_router.dart';

class ChatRoomScreen extends StatefulWidget {
  final String chatId;

  const ChatRoomScreen({
    super.key,
    required this.chatId,
  });

  @override
  State<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends State<ChatRoomScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ImagePicker _imagePicker = ImagePicker();
  bool _isAttachmentMenuOpen = false;

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authViewModel = Provider.of<AuthViewModel>(context, listen: false);
    final currentUserId = authViewModel.currentUser?.id ?? '';

    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (context) => ChatViewModel(
            currentUserId: currentUserId,
            chatService: Provider.of<ChatService>(context, listen: false),
            storageService: Provider.of<StorageService>(context, listen: false),
            locationService: Provider.of<LocationService>(context, listen: false),
          ),
        ),
      ],
      child: Consumer<ChatViewModel>(
        builder: (context, chatViewModel, child) {
          // Initialize the chat view model safely
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (chatViewModel.messages.isEmpty && !chatViewModel.isLoading) {
              chatViewModel.loadMessages(widget.chatId);
            }
            // Only mark as read after user has been viewing for a moment
            Future.delayed(const Duration(seconds: 2), () {
              if (mounted) {
                chatViewModel.markChatAsRead(widget.chatId);
              }
            });
          });

          // Auto-scroll to bottom when new messages arrive
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (_scrollController.hasClients && chatViewModel.messages.isNotEmpty) {
              _scrollController.animateTo(
                _scrollController.position.maxScrollExtent,
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOut,
              );
            }
          });

          return Scaffold(
            appBar: _buildAppBar(chatViewModel, currentUserId),
            body: Column(
              children: [
                Expanded(
                  child: _buildMessageList(chatViewModel, currentUserId),
                ),
                
                // Show attachment options menu
                if (_isAttachmentMenuOpen) _buildAttachmentMenu(chatViewModel),
                
                // Message input field
                _buildMessageInput(chatViewModel),
              ],
            ),
          );
        },
      ),
    );
  }

  AppBar _buildAppBar(ChatViewModel viewModel, String currentUserId) {
    // Find the chat info
    final chat = viewModel.chats.firstWhere(
      (c) => c.id == widget.chatId,
      orElse: () => ChatModel(
        id: widget.chatId,
        participants: [currentUserId],
        participantsInfo: {},
        lastMessageTime: DateTime.now(),
        unreadCount: {},
      ),
    );

    final chatName = chat.getChatName(currentUserId);

    return AppBar(
      leading: IconButton(
        icon: const Icon(Icons.arrow_back),
        onPressed: () => context.go('/chats'),
      ),
      title: Row(
        children: [
          CircleAvatar(
            backgroundColor: Colors.indigoAccent.shade100,
            radius: 18,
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
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  chatName,
                  style: const TextStyle(fontSize: 16),
                  overflow: TextOverflow.ellipsis,
                ),
                const Text(
                  'Tap for info',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.videocam_outlined),
          onPressed: () => _initiateVideoCall(context, chatName),
        ),
        IconButton(
          icon: const Icon(Icons.phone_outlined),
          onPressed: () => _initiateAudioCall(context, chatName),
        ),
      ],
    );
  }

  Widget _buildMessageList(ChatViewModel viewModel, String currentUserId) {
    if (viewModel.isLoading && viewModel.messages.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (viewModel.messages.isEmpty) {
      return const Center(
        child: Text('No messages yet. Start a conversation!'),
      );
    }

    // Since messages come from Firestore in descending order (newest first),
    // we need to reverse them to show oldest first (WhatsApp style)
    final reversedMessages = viewModel.messages.reversed.toList();

    // Group messages by date
    final groupedMessages = <String, List<MessageModel>>{};
    for (var message in reversedMessages) {
      final dateStr = DateFormat('yyyy-MM-dd').format(message.timestamp);
      groupedMessages.putIfAbsent(dateStr, () => []);
      groupedMessages[dateStr]!.add(message);
    }

    // Sort dates in ascending order (oldest first)
    final sortedDates = groupedMessages.keys.toList()
      ..sort((a, b) => a.compareTo(b));

    return ListView.builder(
      controller: _scrollController,
      itemCount: sortedDates.length,
      itemBuilder: (context, dateIndex) {
        final dateStr = sortedDates[dateIndex];
        final messages = groupedMessages[dateStr]!;
        
        return Column(
          children: [
            // Date divider
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8.0),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade200,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _formatDateHeader(DateTime.parse(dateStr)),
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.grey,
                    ),
                  ),
                ),
              ),
            ),
            
            // Messages for this date (in chronological order)
            ...messages.map((message) => _buildMessageItem(message, currentUserId)),
          ],
        );
      },
    );
  }

  String _formatDateHeader(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    final dateOnly = DateTime(date.year, date.month, date.day);

    if (dateOnly == today) {
      return 'Today';
    } else if (dateOnly == yesterday) {
      return 'Yesterday';
    } else if (now.difference(date).inDays < 7) {
      return DateFormat('EEEE').format(date);
    } else {
      return DateFormat('MMM d, yyyy').format(date);
    }
  }

  Widget _buildMessageItem(MessageModel message, String currentUserId) {
    final isMyMessage = message.senderId == currentUserId;
    final messageTime = DateFormat('HH:mm').format(message.timestamp);
    
    return Align(
      alignment: isMyMessage ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.75,
        ),
        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isMyMessage ? Colors.indigoAccent.shade100 : Colors.grey.shade200,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Show sender name for group chats or if not my message
            if (!isMyMessage)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  message.senderName,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                    color: isMyMessage ? Colors.white70 : Colors.black54,
                  ),
                ),
              ),
              
            // Message content based on type
            _buildMessageContent(message, isMyMessage),
            
            // Message time
            Align(
              alignment: Alignment.bottomRight,
              child: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  messageTime,
                  style: TextStyle(
                    fontSize: 10,
                    color: isMyMessage ? Colors.white70 : Colors.black54,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageContent(MessageModel message, bool isMyMessage) {
    switch (message.type) {
      case MessageType.text:
        return Text(
          message.content,
          style: TextStyle(
            color: isMyMessage ? Colors.white : Colors.black,
          ),
        );
        
      case MessageType.image:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GestureDetector(
              onTap: () {
                // Show image in full-screen
                showDialog(
                  context: context,
                  builder: (context) => Dialog(
                    insetPadding: EdgeInsets.zero,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        InteractiveViewer(
                          panEnabled: true,
                          minScale: 0.5,
                          maxScale: 4,
                          child: CachedNetworkImage(
                            imageUrl: message.content,
                            fit: BoxFit.contain,
                          ),
                        ),
                        Positioned(
                          top: 10,
                          right: 10,
                          child: IconButton(
                            icon: const Icon(Icons.close, color: Colors.white),
                            onPressed: () => Navigator.pop(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: CachedNetworkImage(
                  imageUrl: message.content,
                  placeholder: (context, url) => const SizedBox(
                    height: 100,
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  errorWidget: (context, url, error) => const SizedBox(
                    height: 100,
                    width: 150,
                    child: Icon(Icons.image_not_supported),
                  ),
                  fit: BoxFit.cover,
                ),
              ),
            ),
          ],
        );
        
      case MessageType.location:
        final viewModel = Provider.of<ChatViewModel>(context, listen: false);
        final location = viewModel.getLocationFromMessage(message);
        
        return GestureDetector(
          onTap: () {
            if (location != null) {
              AppRouter.navigateToLocation(
                context, 
                widget.chatId,
                location: message.content,
                isView: true,
              );
            }
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.location_on,
                color: Colors.red,
              ),
              const SizedBox(height: 4),
              Text(
                message.content,
                style: TextStyle(
                  color: isMyMessage ? Colors.white : Colors.black,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Tap to view on map',
                style: TextStyle(
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                  color: isMyMessage ? Colors.white70 : Colors.black54,
                ),
              ),
            ],
          ),
        );
    }
  }

  Widget _buildAttachmentMenu(ChatViewModel viewModel) {
    return Container(
      color: Colors.grey.shade100,
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _buildAttachmentOption(
            icon: Icons.image,
            label: 'Gallery',
            onTap: () => _pickImage(viewModel, ImageSource.gallery),
          ),
          _buildAttachmentOption(
            icon: Icons.camera_alt,
            label: 'Camera',
            onTap: () => _pickImage(viewModel, ImageSource.camera),
          ),
          _buildAttachmentOption(
            icon: Icons.location_on,
            label: 'Location',
            onTap: () => _shareLocation(viewModel),
          ),
        ],
      ),
    );
  }

  Widget _buildAttachmentOption({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
            radius: 25,
            backgroundColor: Colors.indigoAccent,
            child: Icon(
              icon,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 8),
          Text(label),
        ],
      ),
    );
  }

  Widget _buildMessageInput(ChatViewModel viewModel) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          // Attachment button
          IconButton(
            icon: Icon(
              _isAttachmentMenuOpen ? Icons.close : Icons.attach_file,
            ),
            onPressed: () {
              setState(() {
                _isAttachmentMenuOpen = !_isAttachmentMenuOpen;
              });
            },
          ),
          
          // Text input field
          Expanded(
            child: TextField(
              controller: _messageController,
              decoration: const InputDecoration(
                hintText: 'Type a message',
                border: InputBorder.none,
              ),
              maxLines: null,
              textCapitalization: TextCapitalization.sentences,
            ),
          ),
          
          // Send button
          IconButton(
            icon: const Icon(Icons.send),
            color: Colors.indigoAccent,
            onPressed: () => _sendTextMessage(viewModel),
          ),
        ],
      ),
    );
  }

  void _sendTextMessage(ChatViewModel viewModel) async {
    final messageText = _messageController.text.trim();
    if (messageText.isEmpty) return;

    // Clear the input field immediately
    _messageController.clear();
    
    try {
      await viewModel.sendTextMessage(widget.chatId, messageText);
      
      // Auto-scroll to bottom after sending message
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scrollController.hasClients) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          );
        }
      });
    } catch (e) {
      // Show error message and restore the text if sending failed
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to send message: ${e.toString()}'),
            backgroundColor: Colors.red,
            action: SnackBarAction(
              label: 'Retry',
              textColor: Colors.white,
              onPressed: () {
                _messageController.text = messageText;
              },
            ),
          ),
        );
      }
    }
  }

  void _pickImage(ChatViewModel viewModel, ImageSource source) async {
    setState(() {
      _isAttachmentMenuOpen = false;
    });

    try {
      final pickedFile = await _imagePicker.pickImage(
        source: source,
        imageQuality: 70,
        maxWidth: 1024,
        maxHeight: 1024,
      );

      if (pickedFile != null && context.mounted) {
        final imageFile = File(pickedFile.path);
        
        // Show uploading indicator
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Row(
              children: [
                SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                SizedBox(width: 16),
                Text('Uploading image...'),
              ],
            ),
            duration: Duration(seconds: 2),
          ),
        );
        
        await viewModel.sendImageMessage(widget.chatId, imageFile);
        
        // Hide uploading indicator and show success
        if (context.mounted) {
          ScaffoldMessenger.of(context).clearSnackBars();
        }
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).clearSnackBars();
        ErrorHandler.showErrorSnackBar(
            context, 'Error sending image: ${e.toString()}');
      }
    }
  }

  void _shareLocation(ChatViewModel viewModel) async {
    setState(() {
      _isAttachmentMenuOpen = false;
    });

    try {
      // Navigate to the location screen
      AppRouter.navigateToLocation(context, widget.chatId);
    } catch (e) {
      if (context.mounted) {
        ErrorHandler.showErrorSnackBar(
            context, 'Error sharing location: ${e.toString()}');
      }
    }
  }

  void _initiateVideoCall(BuildContext context, String chatName) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.videocam, color: Colors.green),
            const SizedBox(width: 8),
            const Text('Video Call'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Video call with $chatName'),
            const SizedBox(height: 8),
            const Text(
              'Choose an option:',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              _openWhatsAppCall(isVideo: true);
            },
            icon: const Icon(Icons.chat),
            label: const Text('WhatsApp'),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('In-app video calling will be available in future updates!'),
                  backgroundColor: Colors.blue,
                ),
              );
            },
            icon: const Icon(Icons.videocam),
            label: const Text('In-App'),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.blue),
          ),
        ],
      ),
    );
  }

  void _initiateAudioCall(BuildContext context, String chatName) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.phone, color: Colors.blue),
            const SizedBox(width: 8),
            const Text('Audio Call'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Call $chatName'),
            const SizedBox(height: 8),
            const Text(
              'Choose an option:',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              _openPhoneDialer();
            },
            icon: const Icon(Icons.phone),
            label: const Text('Phone'),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              _openWhatsAppCall(isVideo: false);
            },
            icon: const Icon(Icons.chat),
            label: const Text('WhatsApp'),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.blue),
          ),
        ],
      ),
    );
  }

  void _openPhoneDialer() async {
    try {
      // You can add a phone number field to user profiles later
      const phoneNumber = 'tel:+1234567890'; // Placeholder number
      final uri = Uri.parse(phoneNumber);
      
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
      } else {
        if (context.mounted) {
          ErrorHandler.showErrorSnackBar(
              context, 'Could not open phone dialer');
        }
      }
    } catch (e) {
      if (context.mounted) {
        ErrorHandler.showErrorSnackBar(
            context, 'Error opening dialer: ${e.toString()}');
      }
    }
  }

  void _openWhatsAppCall({required bool isVideo}) async {
    try {
      // WhatsApp call URL scheme
      String whatsappUrl = 'https://wa.me/1234567890'; // Placeholder number
      if (isVideo) {
        whatsappUrl += '?text=Hey! Let\'s have a video call';
      } else {
        whatsappUrl += '?text=Hey! Let\'s have a call';
      }
      
      final uri = Uri.parse(whatsappUrl);
      
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        if (context.mounted) {
          ErrorHandler.showErrorSnackBar(
              context, 'WhatsApp is not installed or could not be opened');
        }
      }
    } catch (e) {
      if (context.mounted) {
        ErrorHandler.showErrorSnackBar(
            context, 'Error opening WhatsApp: ${e.toString()}');
      }
    }
  }
} 