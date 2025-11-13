import 'package:cloud_firestore/cloud_firestore.dart';

class ChatModel {
  final String id;
  final List<String> participants;
  final Map<String, String> participantsInfo; // userId: displayName
  final String lastMessage;
  final String lastMessageSender;
  final DateTime lastMessageTime;
  final Map<String, int> unreadCount; // userId: unreadCount
  final bool isGroup;
  final String? groupName;
  final String? groupImage;

  ChatModel({
    required this.id,
    required this.participants,
    required this.participantsInfo,
    this.lastMessage = '',
    this.lastMessageSender = '',
    required this.lastMessageTime,
    required this.unreadCount,
    this.isGroup = false,
    this.groupName,
    this.groupImage,
  });

  factory ChatModel.fromJson(Map<String, dynamic> json) {
    return ChatModel(
      id: json['id'] ?? '',
      participants: List<String>.from(json['participants'] ?? []),
      participantsInfo: Map<String, String>.from(json['participantsInfo'] ?? {}),
      lastMessage: json['lastMessage'] ?? '',
      lastMessageSender: json['lastMessageSender'] ?? '',
      lastMessageTime: json['lastMessageTime'] != null
          ? (json['lastMessageTime'] as Timestamp).toDate()
          : DateTime.now(),
      unreadCount: Map<String, int>.from(json['unreadCount'] ?? {}),
      isGroup: json['isGroup'] ?? false,
      groupName: json['groupName'],
      groupImage: json['groupImage'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'participants': participants,
      'participantsInfo': participantsInfo,
      'lastMessage': lastMessage,
      'lastMessageSender': lastMessageSender,
      'lastMessageTime': Timestamp.fromDate(lastMessageTime),
      'unreadCount': unreadCount,
      'isGroup': isGroup,
      'groupName': groupName,
      'groupImage': groupImage,
    };
  }

  // Get the other participant in a one-to-one chat
  String getParticipantId(String currentUserId) {
    if (participants.length < 2) return '';
    return participants.firstWhere((id) => id != currentUserId, orElse: () => '');
  }

  // Get the name to display for the chat
  String getChatName(String currentUserId) {
    if (isGroup) return groupName ?? 'Group Chat';
    
    String participantId = getParticipantId(currentUserId);
    return participantsInfo[participantId] ?? 'Unknown User';
  }

  ChatModel copyWith({
    String? id,
    List<String>? participants,
    Map<String, String>? participantsInfo,
    String? lastMessage,
    String? lastMessageSender,
    DateTime? lastMessageTime,
    Map<String, int>? unreadCount,
    bool? isGroup,
    String? groupName,
    String? groupImage,
  }) {
    return ChatModel(
      id: id ?? this.id,
      participants: participants ?? this.participants,
      participantsInfo: participantsInfo ?? this.participantsInfo,
      lastMessage: lastMessage ?? this.lastMessage,
      lastMessageSender: lastMessageSender ?? this.lastMessageSender,
      lastMessageTime: lastMessageTime ?? this.lastMessageTime,
      unreadCount: unreadCount ?? this.unreadCount,
      isGroup: isGroup ?? this.isGroup,
      groupName: groupName ?? this.groupName,
      groupImage: groupImage ?? this.groupImage,
    );
  }
} 