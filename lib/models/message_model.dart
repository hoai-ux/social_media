import 'package:cloud_firestore/cloud_firestore.dart';

class Message {
  final String senderID;
  final String senderEmail;
  final String receiverID;
  final String message;
  final Timestamp timestamp;
  final String? callDuration; // VD: "02:30"
  final String? callStatus;   // "missed", "completed", "incoming"

  // --- THÊM 2 TRƯỜNG MỚI NÀY ---
  final String type; // 'text', 'image', 'call'
  final String? imageUrl;

  bool? isRevoked;
  String? revokedBy;
  List<String>? hideFor;

  Message({
    required this.senderID,
    required this.senderEmail,
    required this.receiverID,
    required this.message,
    required this.timestamp,
    required this.callDuration,
    required this.callStatus,
    this.type = 'text', // Mặc định là text
    this.imageUrl,
    this.isRevoked,
    this.revokedBy,
    this.hideFor
  });

  Map<String, dynamic> toMap() {
    return {
      'senderID': senderID,
      'senderEmail': senderEmail,
      'receiverID': receiverID,
      'message': message,
      'timestamp': timestamp,
      'type': type,
      'imageUrl': imageUrl,
      'isRevoked': isRevoked ?? false,
      'revokedBy': revokedBy,
      'hideFor': hideFor ?? [],
    };
  }
}