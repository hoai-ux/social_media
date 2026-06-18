import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:googleapis_auth/auth_io.dart';
import 'package:http/http.dart' as http;
import '../models/chat_user_model.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class ChatService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // =========================
  // CHAT ROOM ID
  // =========================
  String getChatRoomID(String userId1, String userId2) {
    final ids = [userId1, userId2]..sort();
    return ids.join('_');
  }

  // =========================
  // STREAM USER LIST
  // =========================
  Stream<List<Map<String, dynamic>>> getUsersStream() {
    return _firestore.collection("users").snapshots().map((snapshot) {
      return snapshot.docs.map((doc) {
        final data = doc.data();
        data['uid'] = doc.id;
        return data;
      }).toList();
    });
  }

  // =========================
  // SEND MESSAGE (CẬP NHẬT ĐỂ HỖ TRỢ GỬI ẢNH)
  // =========================
  Future<void> sendMessage(
      String receiverID,
      String message, {
        String type = 'text', // Thêm tham số type (mặc định là chữ)
        String? imageUrl,     // Thêm tham số link ảnh
      }) async {
    final currentUser = _auth.currentUser;

    if (currentUser == null) {
      throw Exception('No logged in user');
    }

    final chatRoomID = getChatRoomID(
      currentUser.uid,
      receiverID,
    );

    final chatRoomRef = _firestore.collection("chat_rooms").doc(chatRoomID);

    // Tạo phòng chat nếu chưa có
    await chatRoomRef.set({
      'participants': [
        currentUser.uid,
        receiverID,
      ],
    }, SetOptions(merge: true));

    // Dữ liệu tin nhắn (Gắn thêm type và imageUrl)
    final messageData = {
      'senderID': currentUser.uid,
      'senderEmail': currentUser.email ?? '',
      'receiverID': receiverID,
      'message': message,
      'type': type,               // Lấy từ tham số
      'imageUrl': imageUrl,       // Lấy từ tham số
      'timestamp': FieldValue.serverTimestamp(),
      'isRevoked': false,
      'revokedBy': null,
      'hideFor': [],
      'status': 'sending',
    };

    // Add message
    final docRef = await chatRoomRef.collection("messages").add(messageData);

    // Update trạng thái
    await docRef.update({
      'status': 'sent',
    });
  }

  // =========================
  // STREAM MESSAGES
  // =========================
  Stream<QuerySnapshot> getMessages(
      String userID,
      String otherUserID,
      ) {
    final chatRoomID = getChatRoomID(
      userID,
      otherUserID,
    );

    return _firestore
        .collection("chat_rooms")
        .doc(chatRoomID)
        .collection("messages")
        .orderBy("timestamp")
        .snapshots();
  }

  // =========================
  // MARK AS SEEN
  // =========================
  Future<void> markMessagesAsSeen(
      String otherUserID,
      ) async {
    final currentUser = _auth.currentUser;

    if (currentUser == null) return;

    final chatRoomID = getChatRoomID(
      currentUser.uid,
      otherUserID,
    );

    final messages = await _firestore
        .collection("chat_rooms")
        .doc(chatRoomID)
        .collection("messages")
        .where(
      'receiverID',
      isEqualTo: currentUser.uid,
    )
        .where(
      'status',
      isNotEqualTo: 'seen',
    )
        .get();

    final batch = _firestore.batch();

    for (var doc in messages.docs) {
      batch.update(
        doc.reference,
        {
          'status': 'seen',
        },
      );
    }

    await batch.commit();
  }

  // =========================
  // REVOKE FOR ALL
  // =========================
  Future<void> revokeMessageForAll({
    required String receiverId,
    required String messageId,
  }) async {
    final currentUser = _auth.currentUser;

    if (currentUser == null) {
      throw Exception('No logged in user');
    }

    final chatRoomID = getChatRoomID(
      currentUser.uid,
      receiverId,
    );

    await _firestore
        .collection("chat_rooms")
        .doc(chatRoomID)
        .collection("messages")
        .doc(messageId)
        .update({
      'isRevoked': true,
      'revokedBy': currentUser.uid,
      'message': 'Tin nhắn đã được thu hồi',
    });
  }

  // =========================
  // REVOKE LOCAL
  // =========================
  Future<void> revokeMessageLocally({
    required String receiverId,
    required String messageId,
  }) async {
    final currentUser = _auth.currentUser;

    if (currentUser == null) {
      throw Exception('No logged in user');
    }

    final chatRoomID = getChatRoomID(
      currentUser.uid,
      receiverId,
    );

    await _firestore
        .collection("chat_rooms")
        .doc(chatRoomID)
        .collection("messages")
        .doc(messageId)
        .update({
      'hideFor': FieldValue.arrayUnion([
        currentUser.uid,
      ]),
    });
  }

  // =========================
  // CHAT LIST + LAST MESSAGE
  // =========================
  Future<List<ChatUserInfo>> getChatUserListWithLastMessage() async {
    final currentUser = _auth.currentUser;

    if (currentUser == null) return [];

    final uid = currentUser.uid;

    // Friends
    final friendsSnapshot = await _firestore
        .collection('users')
        .doc(uid)
        .collection('friends')
        .get();

    final friendIds = friendsSnapshot.docs.map((doc) => doc.id).toSet();

    // Chat rooms
    final chatRoomsSnapshot = await _firestore
        .collection('chat_rooms')
        .where('participants', arrayContains: uid)
        .get();

    final Map<String, ChatUserInfo> lastMessageMap = {};
    final List<Future<void>> futures = [];

    for (final doc in chatRoomsSnapshot.docs) {
      final participants = List<String>.from(doc['participants']);

      final otherID = participants.firstWhere(
            (id) => id != uid,
        orElse: () => '',
      );

      if (otherID.isEmpty) continue;

      friendIds.add(otherID);

      futures.add(
        doc.reference
            .collection('messages')
            .orderBy('timestamp', descending: true)
            .limit(2)
            .get()
            .then((msgSnapshot) {
          final msgs = msgSnapshot.docs.map((d) {
            final data = d.data();

            return ChatMessage(
              message: data['message'] as String?,
              senderID: data['senderID'] as String?,
              timestamp: data['timestamp'] as Timestamp?,
              hideFor: data['hideFor'] != null
                  ? List<String>.from(data['hideFor'])
                  : [],
            );
          }).toList();

          msgs.sort((a, b) {
            final aTime = a.timestamp?.toDate() ?? DateTime.fromMillisecondsSinceEpoch(0);
            final bTime = b.timestamp?.toDate() ?? DateTime.fromMillisecondsSinceEpoch(0);
            return bTime.compareTo(aTime);
          });

          lastMessageMap[otherID] = ChatUserInfo(
            userId: otherID,
            lastMessages: msgs,
          );
        }),
      );
    }

    await Future.wait(futures);

    final list = friendIds.map(
          (id) => lastMessageMap[id] ?? ChatUserInfo(userId: id, lastMessages: []),
    ).toList();

    // Sort by newest
    list.sort((a, b) {
      DateTime getNewestTimestamp(ChatUserInfo c) {
        if (c.lastMessages.isEmpty) {
          return DateTime.fromMillisecondsSinceEpoch(0);
        }

        return c.lastMessages
            .map((msg) => msg.timestamp?.toDate() ?? DateTime.fromMillisecondsSinceEpoch(0))
            .reduce((a, b) => a.isAfter(b) ? a : b);
      }

      return getNewestTimestamp(b).compareTo(getNewestTimestamp(a));
    });

    return list;
  }

  // =========================
  // USER INFO
  // =========================
  Future<ChatUserInfo?> getChatUserInfo(String userId) async {
    try {
      final lastMessages = await getLastMessagesWithUser(userId);

      return ChatUserInfo(
        userId: userId,
        lastMessages: lastMessages,
      );
    } catch (e) {
      if (kDebugMode) {
        print("Error getting user info: $e");
      }
      return null;
    }
  }

  // =========================
  // LAST MESSAGES
  // =========================
  Future<List<ChatMessage>> getLastMessagesWithUser(String otherUserID) async {
    final currentUserID = _auth.currentUser?.uid;

    if (currentUserID == null) return [];

    final chatRoomID = getChatRoomID(currentUserID, otherUserID);

    final msgSnapshot = await _firestore
        .collection('chat_rooms')
        .doc(chatRoomID)
        .collection('messages')
        .orderBy('timestamp', descending: true)
        .limit(2)
        .get();

    return msgSnapshot.docs.map((doc) {
      final data = doc.data();

      return ChatMessage(
        message: data['message'] as String?,
        senderID: data['senderID'] as String?,
        timestamp: data['timestamp'] as Timestamp?,
        hideFor: data['hideFor'] != null ? List<String>.from(data['hideFor']) : [],
      );
    }).toList();
  }

  // =========================
  // CALL SIGNALING (BẮN TÍN HIỆU GỌI)
  // =========================

  // 1. Gửi tín hiệu gọi đến máy người nhận (Dành cho Foreground)
  Future<void> sendCallSignal({
    required String receiverID,
    required bool isVideo,
    required String callerName,
    String? callerAvatar,
  }) async {
    final currentUser = _auth.currentUser;
    if (currentUser == null) return;

    await _firestore.collection('call_signals').doc(receiverID).set({
      'callerID': currentUser.uid,
      'callerName': callerName,
      'callerAvatar': callerAvatar,
      'isVideo': isVideo,
      'status': 'calling', // trạng thái: calling, accepted, declined, ended
      'timestamp': FieldValue.serverTimestamp(),
    });
  }

  // 2. Xóa hoặc cập nhật tín hiệu khi kết thúc/từ chối
  Future<void> clearCallSignal(String targetUserID) async {
    await _firestore.collection('call_signals').doc(targetUserID).delete();
  }

  // 3. Stream để người nhận lắng nghe tín hiệu gọi đến
  Stream<DocumentSnapshot> listenToIncomingCalls() {
    final currentUser = _auth.currentUser;
    if (currentUser == null) return const Stream.empty();

    return _firestore.collection('call_signals').doc(currentUser.uid).snapshots();
  }

  // 4. Bắn tín hiệu CallKit trực tiếp qua Google Cloud Messaging (Dành cho Background/Terminated)
  Future<void> sendCallNotificationDirectly({
    required String receiverToken,
    required String roomID,
    required String callerName,
    required String callerAvatar,
    required bool isVideo,
  }) async {
    try {
      final jsonString = dotenv.env['FIREBASE_KEY'];

      if (jsonString == null || jsonString.isEmpty) {
        if (kDebugMode) print("❌ Không tìm thấy FIREBASE_KEY trong .env");
        return;
      }

      // 2. Chuyển đổi chuỗi thành Credentials
      final credentials = ServiceAccountCredentials.fromJson(jsonString);

      // Lấy Access Token từ hệ thống Google
      final scopes = ['https://www.googleapis.com/auth/firebase.messaging'];
      final client = await clientViaServiceAccount(credentials, scopes);
      final accessToken = client.credentials.accessToken.data;

      // Gắn đúng Project ID của ứng dụng
      const projectId = 'socialmediaapp-df3fa';
      final url = 'https://fcm.googleapis.com/v1/projects/$projectId/messages:send';

      // Gói dữ liệu CallKit
      final messagePayload = {
        "message": {
          "token": receiverToken,
          "data": {
            "type": "call",
            "roomID": roomID,
            "callerName": callerName,
            "callerAvatar": callerAvatar,
            "isVideo": isVideo ? "true" : "false"
          },
          "android": {
            "priority": "high"
          },
          "apns": {
            "payload": {
              "aps": {
                "content-available": 1
              }
            },
            "headers": {
              "apns-priority": "10"
            }
          }
        }
      };

      // Bắn thông báo đi
      final response = await http.post(
        Uri.parse(url),
        headers: {
          'Authorization': 'Bearer $accessToken',
          'Content-Type': 'application/json',
        },
        body: jsonEncode(messagePayload),
      );

      if (kDebugMode) {
        if (response.statusCode == 200) {
          print("✅ Đã bắn CallKit thành công!");
        } else {
          print("❌ Lỗi bắn CallKit: ${response.body}");
        }
      }
    } catch (e) {
      if (kDebugMode) {
        print("❌ Lỗi ngoại lệ khi bắn CallKit: $e");
      }
    }
  }
}