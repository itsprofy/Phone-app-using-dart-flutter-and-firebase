import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:uuid/uuid.dart';
import '../models/message_model.dart';
import '../models/chat_model.dart';
import '../models/user_model.dart';

class ChatService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final Uuid _uuid = const Uuid();
  
  // Get current user ID
  String? get currentUserId => _auth.currentUser?.uid;
  
  // Create a new chat or get existing one
  Future<String> createChat(String otherUserId) async {
    if (currentUserId == null) throw Exception('User not authenticated');
    
    // Check if a chat already exists between these users
    QuerySnapshot chatsQuery = await _firestore
        .collection('chats')
        .where('participants', arrayContains: currentUserId)
        .get();
    
    for (var doc in chatsQuery.docs) {
      ChatModel chat = ChatModel.fromJson(doc.data() as Map<String, dynamic>);
      if (chat.participants.contains(otherUserId) && chat.participants.length == 2) {
        return chat.id;
      }
    }
    
    // Get user data for both users
    DocumentSnapshot currentUserDoc = await _firestore.collection('users').doc(currentUserId).get();
    DocumentSnapshot otherUserDoc = await _firestore.collection('users').doc(otherUserId).get();
    
    if (!currentUserDoc.exists || !otherUserDoc.exists) {
      throw Exception('One or both users do not exist');
    }
    
    UserModel currentUser = UserModel.fromJson(currentUserDoc.data() as Map<String, dynamic>);
    UserModel otherUser = UserModel.fromJson(otherUserDoc.data() as Map<String, dynamic>);
    
    // Create a new chat
    String chatId = _uuid.v4();
    ChatModel newChat = ChatModel(
      id: chatId,
      participants: [currentUserId!, otherUserId],
      participantsInfo: {
        currentUserId!: currentUser.displayName,
        otherUserId: otherUser.displayName,
      },
      lastMessageTime: DateTime.now(),
      unreadCount: {
        currentUserId!: 0,
        otherUserId: 0,
      },
    );
    
    await _firestore.collection('chats').doc(chatId).set(newChat.toJson());
    
    return chatId;
  }
  
  // Get all chats for current user
  Stream<List<ChatModel>> getChats() {
    if (currentUserId == null) {
      print('❌ No current user ID, returning empty stream');
      return Stream.value([]);
    }
    
    print('🔊 Setting up chats stream for user: $currentUserId');
    
    return _firestore
        .collection('chats')
        .where('participants', arrayContains: currentUserId)
        // Temporarily removed orderBy to fix missing index issue
        // .orderBy('lastMessageTime', descending: true)
        .snapshots()
        .map((snapshot) {
          print('📡 Received ${snapshot.docs.length} chats from Firestore');
          
          final chats = snapshot.docs
              .map((doc) {
                final data = doc.data() as Map<String, dynamic>;
                print('💬 Chat ${doc.id}: lastMessage="${data['lastMessage']}", unreadCount=${data['unreadCount']}');
                return ChatModel.fromJson(data);
              })
              .toList();
          
          // Sort manually by lastMessageTime (most recent first)
          chats.sort((a, b) => b.lastMessageTime.compareTo(a.lastMessageTime));
              
          print('✅ Processed ${chats.length} chats for UI');
          return chats;
        });
  }
  
  // Send a message
  Future<void> sendMessage({
    required String chatId,
    required String content,
    required MessageType type,
    Map<String, dynamic>? metadata,
  }) async {
    if (currentUserId == null) throw Exception('User not authenticated');
    
    try {
      print('📤 SENDING MESSAGE: $content to chat $chatId');
      
      // Get the chat to update
      DocumentSnapshot chatDoc = await _firestore.collection('chats').doc(chatId).get();
      if (!chatDoc.exists) throw Exception('Chat does not exist');
      
      ChatModel chat = ChatModel.fromJson(chatDoc.data() as Map<String, dynamic>);
      print('💬 Current chat participants: ${chat.participants}');
      
      // Get sender name from user document
      String senderName = _auth.currentUser?.displayName ?? 'Unknown User';
      try {
        DocumentSnapshot userDoc = await _firestore.collection('users').doc(currentUserId).get();
        if (userDoc.exists) {
          UserModel userModel = UserModel.fromJson(userDoc.data() as Map<String, dynamic>);
          senderName = userModel.displayName;
        }
      } catch (e) {
        // Use fallback name if user doc fetch fails
        senderName = _auth.currentUser?.displayName ?? 'Unknown User';
      }
      
      // Create the message
      String messageId = _uuid.v4();
      
      MessageModel message = MessageModel(
        id: messageId,
        senderId: currentUserId!,
        senderName: senderName,
        chatId: chatId,
        content: content,
        type: type,
        timestamp: DateTime.now(),
        metadata: metadata,
      );
      
      // Save the message first
      await _firestore
          .collection('chats')
          .doc(chatId)
          .collection('messages')
          .doc(messageId)
          .set(message.toJson());
      
      print('✅ Message saved to Firestore');
      
      // Update the chat with last message info
      Map<String, int> updatedUnreadCount = Map<String, int>.from(chat.unreadCount);
      
      // Increment unread count for all participants except sender
      for (String participantId in chat.participants) {
        if (participantId != currentUserId) {
          updatedUnreadCount[participantId] = (updatedUnreadCount[participantId] ?? 0) + 1;
          print('📊 Updated unread count for $participantId: ${updatedUnreadCount[participantId]}');
        }
      }
      
      String lastMessageText = content;
      if (type == MessageType.image) {
        lastMessageText = '📷 Image';
      } else if (type == MessageType.location) {
        lastMessageText = '📍 Location';
      }
      
      // Update chat document
      final chatUpdateData = {
        'lastMessage': lastMessageText,
        'lastMessageSender': currentUserId!,
        'lastMessageTime': Timestamp.fromDate(DateTime.now()),
        'unreadCount': updatedUnreadCount,
      };
      
      print('🔄 Updating chat document with: $chatUpdateData');
      
      await _firestore.collection('chats').doc(chatId).update(chatUpdateData);
      
      print('✅ Chat document updated successfully');
      
    } catch (e) {
      print('❌ Error sending message: $e');
      throw Exception('Failed to send message: ${e.toString()}');
    }
  }
  
  // Get messages for a chat
  Stream<List<MessageModel>> getMessages(String chatId) {
    return _firestore
        .collection('chats')
        .doc(chatId)
        .collection('messages')
        .orderBy('timestamp', descending: true)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs
              .map((doc) => MessageModel.fromJson(doc.data() as Map<String, dynamic>))
              .toList();
        });
  }
  
  // Mark messages as read
  Future<void> markMessagesAsRead(String chatId) async {
    if (currentUserId == null) return;
    
    // Update the unread count for current user to 0
    DocumentSnapshot chatDoc = await _firestore.collection('chats').doc(chatId).get();
    if (!chatDoc.exists) return;
    
    ChatModel chat = ChatModel.fromJson(chatDoc.data() as Map<String, dynamic>);
    Map<String, int> updatedUnreadCount = {...chat.unreadCount};
    
    updatedUnreadCount[currentUserId!] = 0;
    
    await _firestore.collection('chats').doc(chatId).update({
      'unreadCount': updatedUnreadCount,
    });
  }
  
  // Delete a chat
  Future<void> deleteChat(String chatId) async {
    // Get all messages to delete
    QuerySnapshot messagesSnapshot = await _firestore
        .collection('chats')
        .doc(chatId)
        .collection('messages')
        .get();
    
    // Delete each message
    for (var doc in messagesSnapshot.docs) {
      await doc.reference.delete();
    }
    
    // Delete the chat
    await _firestore.collection('chats').doc(chatId).delete();
  }
  
  // Search for users to chat with
  Future<List<UserModel>> searchUsers(String query) async {
    if (currentUserId == null) return [];
    if (query.trim().isEmpty) return [];
    
    // Search for users whose displayName contains the query (case insensitive)
    QuerySnapshot usersSnapshot = await _firestore
        .collection('users')
        .where('displayName', isGreaterThanOrEqualTo: query)
        .where('displayName', isLessThanOrEqualTo: query + '\uf8ff')
        .get();
    
    List<UserModel> users = usersSnapshot.docs
        .map((doc) => UserModel.fromJson(doc.data() as Map<String, dynamic>))
        .where((user) => user.id != currentUserId) // Exclude current user
        .toList();
    
    return users;
  }
} 