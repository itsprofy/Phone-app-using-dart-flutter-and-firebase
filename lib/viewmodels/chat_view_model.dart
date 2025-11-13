import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../models/chat_model.dart';
import '../models/message_model.dart';
import '../models/user_model.dart';
import '../services/chat_service.dart';
import '../services/storage_service.dart';
import '../services/location_service.dart';

class ChatViewModel extends ChangeNotifier {
  final ChatService _chatService;
  final StorageService _storageService;
  final LocationService _locationService;
  final String currentUserId;
  
  List<ChatModel> _chats = [];
  List<MessageModel> _messages = [];
  List<UserModel> _searchResults = [];
  bool _isLoading = false;
  String? _errorMessage;
  StreamSubscription? _chatsSubscription;
  StreamSubscription? _messagesSubscription;
  String? _currentChatId;
  bool _isInitialized = false;
  
  // Getters
  List<ChatModel> get chats => _chats;
  List<MessageModel> get messages => _messages;
  List<UserModel> get searchResults => _searchResults;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  
  // Constructor
  ChatViewModel({
    required this.currentUserId,
    required ChatService chatService,
    required StorageService storageService,
    required LocationService locationService,
  }) : 
    _chatService = chatService,
    _storageService = storageService,
    _locationService = locationService {
    // Start listening immediately
    _loadChats();
  }
  
  // Dispose
  @override
  void dispose() {
    _chatsSubscription?.cancel();
    _messagesSubscription?.cancel();
    super.dispose();
  }
  
  // Load user's chats
  void _loadChats() {
    // Cancel existing subscription if any
    _chatsSubscription?.cancel();
    
    print('🔄 ChatViewModel: Loading chats for user $currentUserId');
    _setLoading(true);
    
    try {
      _chatsSubscription = _chatService.getChats().listen(
        (chatsList) {
          print('📨 ChatViewModel: Received ${chatsList.length} chats');
          _chats = chatsList;
          _setLoading(false);
          print('🔔 ChatViewModel: Notifying listeners of chat updates');
          notifyListeners();
        },
        onError: (error) {
          print('❌ ChatViewModel: Error in chats stream: $error');
          _setError(error.toString());
          _setLoading(false);
        }
      );
    } catch (e) {
      print('❌ ChatViewModel: Exception setting up chats stream: $e');
      _setError(e.toString());
      _setLoading(false);
    }
  }
  
  // Refresh chats manually
  void refreshChats() {
    _loadChats();
  }
  
  // Load messages for a specific chat
  void loadMessages(String chatId) {
    // Don't reload if already loading the same chat
    if (_currentChatId == chatId && _messagesSubscription != null) {
      return;
    }
    
    _currentChatId = chatId;
    
    // Cancel existing subscription if any
    _messagesSubscription?.cancel();
    
    _setLoading(true);
    
    try {
      _messagesSubscription = _chatService.getMessages(chatId).listen(
        (messagesList) {
          _messages = messagesList;
          _setLoading(false);
          notifyListeners();
        },
        onError: (error) {
          _setError(error.toString());
          _setLoading(false);
        }
      );
      
      // Don't mark messages as read automatically - only when user actively views the chat
      // _chatService.markMessagesAsRead(chatId);
    } catch (e) {
      _setError(e.toString());
      _setLoading(false);
    }
  }
  
  // Add a method to manually mark messages as read when user is actively viewing
  void markChatAsRead(String chatId) {
    _chatService.markMessagesAsRead(chatId);
  }
  
  // Create a new chat or get existing one
  Future<String> createOrGetChat(String otherUserId) async {
    _clearError();
    _setLoading(true);
    
    try {
      String chatId = await _chatService.createChat(otherUserId);
      
      // If chat was created successfully, refresh the chats list
      if (chatId.isNotEmpty) {
        _loadChats();
      }
      
      return chatId;
    } catch (e) {
      _setError('Failed to create chat: ${e.toString()}');
      return '';
    } finally {
      _setLoading(false);
    }
  }
  
  // Send a text message
  Future<void> sendTextMessage(String chatId, String content) async {
    if (content.trim().isEmpty) return;
    
    _clearError();
    
    try {
      await _chatService.sendMessage(
        chatId: chatId,
        content: content.trim(),
        type: MessageType.text,
      );
    } catch (e) {
      _setError('Failed to send message: ${e.toString()}');
      // Rethrow to let UI handle it if needed
      throw Exception('Failed to send message: ${e.toString()}');
    }
  }
  
  // Send an image message
  Future<void> sendImageMessage(String chatId, File imageFile) async {
    _clearError();
    _setLoading(true);
    
    try {
      print('🖼️ STARTING SEND IMAGE MESSAGE');
      print('💬 Chat ID: $chatId');
      print('📁 Image file: ${imageFile.path}');
      
      // Validate file exists
      if (!await imageFile.exists()) {
        print('❌ Image file not found at: ${imageFile.path}');
        throw Exception('Image file not found');
      }
      print('✅ Image file validation passed');

      // Check file size (limit to 10MB)
      final fileSize = await imageFile.length();
      print('📊 File size: ${(fileSize / 1024 / 1024).toStringAsFixed(2)} MB');
      if (fileSize > 10 * 1024 * 1024) {
        throw Exception('Image file too large. Please select a smaller image.');
      }
      print('✅ File size validation passed');

      print('⬆️ Starting upload to Firebase Storage...');
      // Upload image to Firebase Storage
      String imageUrl = await _storageService.uploadChatImage(imageFile, chatId);
      print('✅ Image uploaded successfully: $imageUrl');
      
      print('💬 Sending message with image URL...');
      // Send message with image URL
      await _chatService.sendMessage(
        chatId: chatId,
        content: imageUrl,
        type: MessageType.image,
      );
      print('✅ Image message sent successfully');
      
    } catch (e) {
      print('❌ Error in sendImageMessage: $e');
      _setError('Failed to send image: ${e.toString()}');
      // Rethrow to let UI handle it
      throw Exception('Failed to send image: ${e.toString()}');
    } finally {
      _setLoading(false);
    }
  }
  
  // Send a location message
  Future<void> sendLocationMessage(String chatId, LatLng location) async {
    _clearError();
    _setLoading(true);
    
    try {
      // Format location as string
      String locationString = _locationService.formatLocationAsString(location);
      
      // Create location metadata
      Map<String, dynamic> metadata = _locationService.createLocationMetadata(location);
      
      // Send message
      await _chatService.sendMessage(
        chatId: chatId,
        content: locationString,
        type: MessageType.location,
        metadata: metadata,
      );
    } catch (e) {
      _setError(e.toString());
    } finally {
      _setLoading(false);
    }
  }
  
  // Get location from message
  LatLng? getLocationFromMessage(MessageModel message) {
    if (message.type != MessageType.location || message.metadata == null) {
      return null;
    }
    
    return _locationService.extractLatLngFromMetadata(message.metadata);
  }
  
  // Search users
  Future<void> searchUsers(String query) async {
    if (query.trim().length < 3) {
      _searchResults = [];
      notifyListeners();
      return;
    }
    
    _clearError();
    _setLoading(true);
    
    try {
      _searchResults = await _chatService.searchUsers(query.trim());
      notifyListeners();
    } catch (e) {
      _setError(e.toString());
    } finally {
      _setLoading(false);
    }
  }
  
  // Delete a chat
  Future<void> deleteChat(String chatId) async {
    _clearError();
    _setLoading(true);
    
    try {
      // Delete all images first
      await _storageService.deleteChatImages(chatId);
      
      // Delete the chat and its messages
      await _chatService.deleteChat(chatId);
    } catch (e) {
      _setError(e.toString());
    } finally {
      _setLoading(false);
    }
  }
  
  // Clear search results
  void clearSearchResults() {
    _searchResults = [];
    notifyListeners();
  }
  
  // Helper methods
  void _setLoading(bool loading) {
    _isLoading = loading;
    notifyListeners();
  }
  
  void _setError(String error) {
    _errorMessage = error.replaceAll('Exception: ', '');
    notifyListeners();
  }
  
  void _clearError() {
    _errorMessage = null;
    notifyListeners();
  }
} 