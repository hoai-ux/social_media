import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../services/chat_service.dart';
import '../../models/chat_user_model.dart';
import 'chat_page.dart';

class ChatListTab extends StatefulWidget {
  const ChatListTab({super.key});

  @override
  State<ChatListTab> createState() => _ChatListTabState();
}

class _ChatListTabState extends State<ChatListTab> {
  final currentUser = FirebaseAuth.instance.currentUser;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final _chatService = ChatService();

  List<ChatUserInfo> chatUsers = [];
  Map<String, Map<String, dynamic>> userInfoMap = {};
  bool isLoading = true;

  final List<StreamSubscription> _messageSubscriptions = [];

  @override
  void initState() {
    super.initState();
    _setupListeners();
  }

  @override
  void dispose() {
    for (var sub in _messageSubscriptions) {
      sub.cancel();
    }
    super.dispose();
  }

  Future<void> _setupListeners() async {
    if (currentUser == null) return;
    final uid = currentUser!.uid;

    // Lấy tất cả chat_rooms của user
    final chatRoomsSnapshot =
    await _firestore
        .collection('chat_rooms')
        .where('participants', arrayContains: uid)
        .get();

    final chatRoomDocs = chatRoomsSnapshot.docs;

    for (var sub in _messageSubscriptions) {
      sub.cancel();
    }
    _messageSubscriptions.clear();

    for (var chatRoomDoc in chatRoomDocs) {
      final chatRoomID = chatRoomDoc.id;
      final participants = List<String>.from(chatRoomDoc['participants'] ?? []);
      // Tìm userId đối phương
      final otherUserId = participants.firstWhere(
            (id) => id != uid,
        orElse: () => '',
      );

      if (otherUserId.isEmpty) continue;

      var sub = _firestore
          .collection('chat_rooms')
          .doc(chatRoomID)
          .collection('messages')
          .orderBy('timestamp', descending: true)
          .limit(1)
          .snapshots()
          .listen((msgSnapshot) {
        if (msgSnapshot.docs.isNotEmpty) {
          final latestDoc = msgSnapshot.docs.first;
          final data = latestDoc.data();

          final newMsg = ChatMessage.fromMap(data);

          // Tìm trong chatUsers theo otherUserId
          final userIndex = chatUsers.indexWhere(
                (u) => u.userId == otherUserId,
          );
          if (userIndex != -1) {
            final chatUser = chatUsers[userIndex];
            final updatedLastMessages = List<ChatMessage>.from(
              chatUser.lastMessages,
            );

            final msgPos = updatedLastMessages.indexWhere(
                  (m) => m.id == latestDoc.id,
            );
            if (msgPos != -1) {
              updatedLastMessages[msgPos] = newMsg;
            } else {
              updatedLastMessages.insert(0, newMsg);
            }

            final updatedUser = chatUser.copyWith(
              lastMessages: updatedLastMessages,
            );

            setState(() {
              chatUsers[userIndex] = updatedUser;
            });
          }
        }
      });

      _messageSubscriptions.add(sub);
    }

    // Load dữ liệu lần đầu
    await _loadChatUsers();
  }

  Future<void> _loadChatUsers() async {
    if (currentUser == null) {
      setState(() {
        isLoading = false;
        chatUsers = [];
      });
      return;
    }

    final users = await _chatService.getChatUserListWithLastMessage();
    final userIds = users.map((e) => e.userId).toList();

    if (userIds.isEmpty) {
      setState(() {
        chatUsers = [];
        userInfoMap = {};
        isLoading = false;
      });
      return;
    }

    final snapshot =
    await _firestore
        .collection('users')
        .where(FieldPath.documentId, whereIn: userIds)
        .get();

    final userMap = {
      for (var doc in snapshot.docs) doc.id: doc.data(),
    };

    if (!mounted) return;
    setState(() {
      chatUsers = users.where((e) => userMap.containsKey(e.userId)).toList();
      userInfoMap = userMap;
      isLoading = false;
    });
  }

  ChatMessage? getLastVisibleChatMessage(ChatUserInfo info, String currentUid) {
    info.lastMessages.sort((a, b) {
      final timeA =
          a.timestamp?.toDate() ?? DateTime.fromMillisecondsSinceEpoch(0);
      final timeB =
          b.timestamp?.toDate() ?? DateTime.fromMillisecondsSinceEpoch(0);
      return timeB.compareTo(timeA);
    });

    for (var msg in info.lastMessages) {
      if (!msg.hideFor.contains(currentUid)) {
        return msg;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (chatUsers.isEmpty) {
      return const Center(child: Text("Không có cuộc trò chuyện nào."));
    }

    final currentUID = currentUser!.uid;

    return ListView.builder(
      itemCount: chatUsers.length,
      itemBuilder: (context, index) {
        final info = chatUsers[index];
        final fallbackUserData = userInfoMap[info.userId];

        if (fallbackUserData == null) return const SizedBox();

        // Sử dụng StreamBuilder để lắng nghe realtime trạng thái online/offline
        return StreamBuilder<DocumentSnapshot>(
            stream: _firestore.collection('users').doc(info.userId).snapshots(),
            builder: (context, snapshot) {
              // Lấy dữ liệu từ stream nếu có, nếu không thì dùng dữ liệu đã load sẵn để tránh giật lag
              Map<String, dynamic> userData;
              if (snapshot.hasData && snapshot.data!.exists) {
                userData = snapshot.data!.data() as Map<String, dynamic>;
              } else {
                userData = fallbackUserData;
              }

              final username = userData['username'] ?? 'Không tên';
              final avatar = userData['avatar'] ?? '';
              final isOnline = userData['status'] == 'online';

              final lastVisibleMsg = getLastVisibleChatMessage(info, currentUID);

              final subtitle =
              lastVisibleMsg == null
                  ? "Nhấn để trò chuyện"
                  : (lastVisibleMsg.senderID == currentUID
                  ? "Bạn: ${lastVisibleMsg.message ?? ''}"
                  : (lastVisibleMsg.message ?? ''));

              return ListTile(
                key: ValueKey(info.userId),
                leading: Stack(
                  children: [
                    CircleAvatar(
                      backgroundColor: Colors.grey[300],
                      radius: 24, // Tăng nhẹ radius để chấm xanh không đè quá nhiều lên mặt
                      child: avatar.isNotEmpty
                          ? ClipOval(
                        child: CachedNetworkImage(
                          imageUrl: avatar,
                          width: 48,
                          height: 48,
                          fit: BoxFit.cover,
                          placeholder: (context, url) =>
                          const CircularProgressIndicator(strokeWidth: 2),
                          errorWidget: (context, url, error) =>
                          const Icon(Icons.person),
                        ),
                      )
                          : const Icon(Icons.person),
                    ),
                    // Thêm chấm xanh trạng thái online realtime
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: Container(
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          color: isOnline ? Colors.green : Colors.grey.shade400,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white,
                            width: 2,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                title: Text(
                  username,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    // Chỉ in đậm/làm rõ nếu người nhắn không phải là bạn
                    color: lastVisibleMsg?.senderID != currentUID
                        ? Colors.black87
                        : Colors.grey.shade600,
                    fontWeight: lastVisibleMsg?.senderID != currentUID
                        ? FontWeight.bold
                        : FontWeight.normal,
                  ),
                ),
                onTap: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder:
                          (_) => ChatPage(
                        receiverID: info.userId,
                        receiverUsername: username,
                        receiverAvatar: avatar,
                      ),
                    ),
                  );
                  final updatedInfo = await _chatService.getChatUserInfo(info.userId);
                  if (updatedInfo != null) {
                    setState(() {
                      chatUsers[index] = updatedInfo;
                    });
                  }
                },
              );
            }
        );
      },
    );
  }
}