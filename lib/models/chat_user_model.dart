import 'package:cloud_firestore/cloud_firestore.dart';

class ChatUserInfo {
  final String userId;
  final List<ChatMessage> lastMessages;

  ChatUserInfo({
    required this.userId,
    required this.lastMessages,
  });

  ChatUserInfo copyWith({
    String? userId,
    List<ChatMessage>? lastMessages,
  }) {
    return ChatUserInfo(
      userId: userId ?? this.userId,
      lastMessages: lastMessages ?? this.lastMessages,
    );
  }
}

class ChatMessage {
  final String? id; // Thêm id của message (doc.id)
  final String? message;
  final String? senderID;
  final Timestamp? timestamp;
  final List<String> hideFor;

  ChatMessage({
    this.id,
    this.message,
    this.senderID,
    this.timestamp,
    this.hideFor = const [],
  });

  factory ChatMessage.fromMap(Map<String, dynamic> map, {String? id}) {
    return ChatMessage(
      id: id,
      message: map['message'] as String?,
      senderID: map['senderID'] as String?,
      timestamp: map['timestamp'] as Timestamp?,
      hideFor: List<String>.from(map['hideFor'] ?? []),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'message': message,
      'senderID': senderID,
      'timestamp': timestamp,
      'hideFor': hideFor,
    };
  }
}
