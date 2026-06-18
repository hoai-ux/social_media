import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../services/chat_service.dart';
import '../../services/cloudinary_service.dart';
import 'call_page.dart';
import 'package:file_picker/file_picker.dart';
import 'package:permission_handler/permission_handler.dart';

class ChatPage extends StatefulWidget {
  final String receiverID;
  final String receiverUsername;
  final String? receiverAvatar;

  const ChatPage({
    super.key,
    required this.receiverID,
    required this.receiverUsername,
    required this.receiverAvatar,
  });

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {

  final TextEditingController _messageController = TextEditingController();
  final ChatService _chatService = ChatService();
  final ScrollController _scrollController = ScrollController();

  final currentUser = FirebaseAuth.instance.currentUser!;

  bool _autoScrollEnabled = true;
  bool _hasScrolledAfterUpdate = false;
  bool _isUploadingImage = false;

  static const double listViewBottomPadding = 10;

  var canPop = false;

  @override
  void initState() {
    super.initState();
    _markMessagesAsSeen();
  }

  Future<void> _markMessagesAsSeen() async {
    final chatRoomId = _chatService.getChatRoomID(
      currentUser.uid,
      widget.receiverID,
    );

    final messages =
    await FirebaseFirestore.instance
        .collection('chats')
        .doc(chatRoomId)
        .collection('messages')
        .where('receiverID', isEqualTo: currentUser.uid)
        .where('status', isNotEqualTo: 'seen')
        .get();

    for (var doc in messages.docs) {
      await doc.reference.update({
        'status': 'seen',
      });
    }
  }

  void _scrollToBottom({bool animated = true}) {
    if (_scrollController.hasClients) {
      const targetPosition = 0.0;

      if (animated) {
        _scrollController.animateTo(
          targetPosition,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      } else {
        _scrollController.jumpTo(targetPosition);
      }
    }
  }

  void sendMessage() async {
    final messageText = _messageController.text.trim();

    if (messageText.isEmpty) return;

    _messageController.clear();

    await _chatService.sendMessage(
      widget.receiverID,
      messageText,
    );

    _hasScrolledAfterUpdate = true;

    Future.delayed(const Duration(milliseconds: 0), () {
      if (_autoScrollEnabled) {
        _scrollToBottom(animated: true);
      }
    });
  }

  bool _isAtBottom() {
    if (!_scrollController.hasClients) return false;

    return _scrollController.position.pixels <=
        _scrollController.position.minScrollExtent + 20;
  }

  Future<void> _showMessageOptions(
      BuildContext context,
      Map<String, dynamic> message,
      ) async {
    final bool isMe = message['senderID'] == currentUser.uid;
    final bool isRevoked = message['isRevoked'] ?? false;

    final String messageId = message['messageId'] ?? '';
    final String messageText = message['message'] ?? '';

    List<PopupMenuEntry<String>> options = [
      const PopupMenuItem(
        value: 'copy',
        child: Text('Sao chép tin nhắn'),
      ),
    ];

    if (isMe && !isRevoked) {
      options.add(
        const PopupMenuItem(
          value: 'revoke_all',
          child: Text('Thu hồi tin nhắn cho mọi người'),
        ),
      );

      options.add(
        const PopupMenuItem(
          value: 'revoke_local',
          child: Text('Xóa tin nhắn phía bạn'),
        ),
      );
    } else if (!isMe && !isRevoked) {
      options.add(
        const PopupMenuItem(
          value: 'revoke_local',
          child: Text('Xóa tin nhắn phía bạn'),
        ),
      );
    }

    final selected = await showMenu<String>(
      context: context,
      position: RelativeRect.fill,
      items: options,
    );

    if (selected == null) return;

    switch (selected) {
      case 'copy':
        await Clipboard.setData(
          ClipboardData(text: messageText),
        );

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Đã sao chép tin nhắn'),
          ),
        );

        break;

      case 'revoke_all':
        if (messageId.isNotEmpty) {
          await _chatService.revokeMessageForAll(
            receiverId: widget.receiverID,
            messageId: messageId,
          );
        }
        break;

      case 'revoke_local':
        if (messageId.isNotEmpty) {
          await _chatService.revokeMessageLocally(
            receiverId: widget.receiverID,
            messageId: messageId,
          );
        }
        break;
    }
  }

  Future<void> _pickAndSendImage() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.image,
    );

    if (result != null && result.files.single.path != null) {
      setState(() => _isUploadingImage = true);

      File imageFile = File(result.files.single.path!);

      // Tải ảnh lên Cloudinary
      String? imageUrl = await uploadImageToCloudinary(imageFile, "chat_${DateTime.now().millisecondsSinceEpoch}");

      if (imageUrl != null) {
        final chatRoomId = _chatService.getChatRoomID(currentUser.uid, widget.receiverID);
        await FirebaseFirestore.instance
            .collection('chat_rooms')
            .doc(chatRoomId)
            .collection('messages')
            .add({
          'senderID': currentUser.uid,
          'receiverID': widget.receiverID,
          'message': 'Đã gửi một ảnh',
          'type': 'image',
          'imageUrl': imageUrl,
          'timestamp': FieldValue.serverTimestamp(),
          'status': 'sent',
          'hideFor': [],
        });

        _scrollToBottom();
      }
      setState(() => _isUploadingImage = false);
    }
  }

  // ĐÃ SỬA LỖI THAM SỐ Ở ĐÂY
  // Nhớ import ở đầu file: import 'package:permission_handler/permission_handler.dart';

  Future<void> _startCall(bool isVideo) async {
    // 1. Khai báo và yêu cầu quyền
    final permissions = isVideo
        ? [Permission.camera, Permission.microphone]
        : [Permission.microphone];

    Map<Permission, PermissionStatus> statuses = await permissions.request();

    bool allGranted = isVideo
        ? (statuses[Permission.camera]!.isGranted && statuses[Permission.microphone]!.isGranted)
        : statuses[Permission.microphone]!.isGranted;

    if (allGranted) {
      final currentUser = FirebaseAuth.instance.currentUser!;
      final callerName = currentUser.displayName ?? 'Người dùng';
      final callerAvatar = currentUser.photoURL ?? '';

      // 2. Bắn tín hiệu gọi vào Firestore (Dành cho lúc người nhận đang mở sẵn app)
      await _chatService.sendCallSignal(
        receiverID: widget.receiverID,
        isVideo: isVideo,
        callerName: callerName,
        callerAvatar: callerAvatar,
      );

      // 3. THÊM MỚI: Bắn thông báo CallKit (Dành cho lúc người nhận đã vuốt tắt app)
      try {
        // Tìm FCM Token của người nhận trong bảng users
        final receiverDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(widget.receiverID)
            .get();

        final receiverToken = receiverDoc.data()?['fcmToken'];

        // Nếu họ có token, tiến hành bắn CallKit
        if (receiverToken != null && receiverToken.toString().trim().isNotEmpty) {
          final roomID = _chatService.getChatRoomID(currentUser.uid, widget.receiverID);

          await _chatService.sendCallNotificationDirectly(
            receiverToken: receiverToken,
            roomID: roomID,
            callerName: callerName,
            callerAvatar: callerAvatar,
            isVideo: isVideo,
          );
        }
      } catch (e) {
        debugPrint("Lỗi lấy Token hoặc bắn CallKit: $e");
      }

      if (!mounted) return;

      // 4. Chuyển mình sang màn hình gọi Zego
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => CallPage(
            receiverID: widget.receiverID,
            receiverUsername: widget.receiverUsername,
            receiverAvatar: widget.receiverAvatar,
            isVideoCall: isVideo,
            isCaller: true, // Xác nhận mình là người gọi
          ),
        ),
      );
    } else {
      // (Tùy chọn) Hiện thông báo nếu người dùng không cấp quyền
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cần cấp quyền camera/mic để thực hiện cuộc gọi')),
      );
    }
  }

  String _getStatusText(String status) {
    switch (status) {
      case 'sending':
        return 'Đang gửi';
      case 'sent':
        return 'Đã gửi';
      case 'seen':
        return 'Đã xem';
      default:
        return '';
    }
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: canPop,
      onPopInvokedWithResult: (didPop, result) {
        canPop = true;

        if (!didPop) {
          Navigator.pop(context, true);
        }
      },
      child: Scaffold(
        backgroundColor: Colors.blue[50],

        appBar: AppBar(
          title: Text(widget.receiverUsername),
          leading: BackButton(onPressed: () => Navigator.pop(context, true)),
          backgroundColor: Colors.blue[300],
          actions: [
            IconButton(
              icon: const Icon(Icons.call, color: Colors.white),
              onPressed: () => _startCall(false), // Gọi thoại
            ),
            IconButton(
              icon: const Icon(Icons.videocam, color: Colors.white),
              onPressed: () => _startCall(true), // Gọi Video
            ),
          ],
        ),

        body: Column(
          children: [
            Expanded(
              child: NotificationListener<UserScrollNotification>(
                onNotification: (notification) {
                  if (notification.direction ==
                      ScrollDirection.forward ||
                      notification.direction ==
                          ScrollDirection.reverse) {
                    _autoScrollEnabled = false;
                  } else if (notification.direction ==
                      ScrollDirection.idle) {
                    if (_isAtBottom()) {
                      _autoScrollEnabled = true;
                    }
                  }

                  return false;
                },

                child: StreamBuilder(
                  stream: _chatService.getMessages(
                    currentUser.uid,
                    widget.receiverID,
                  ),

                  builder: (context, snapshot) {
                    if (!snapshot.hasData) {
                      return const Center(
                        child: CircularProgressIndicator(),
                      );
                    }

                    final messages = snapshot.data!.docs;

                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (_autoScrollEnabled &&
                          !_hasScrolledAfterUpdate) {
                        _scrollToBottom(animated: false);

                        _hasScrolledAfterUpdate = true;
                      }
                    });

                    return ListView.builder(
                      controller: _scrollController,
                      reverse: true,

                      padding: const EdgeInsets.only(
                        top: 10,
                        bottom: listViewBottomPadding,
                      ),

                      itemCount: messages.length,

                      itemBuilder: (context, index) {
                        final messageDoc =
                        messages[messages.length - 1 - index];

                        final message =
                        messageDoc.data()
                        as Map<String, dynamic>;

                        final isMe =
                            message['senderID'] ==
                                currentUser.uid;

                        final hideFor =
                        (message['hideFor'] ?? <dynamic>[])
                        as List<dynamic>;

                        final isRevoked =
                            message['isRevoked'] ?? false;

                        final isLocalRevoked =
                        hideFor.contains(currentUser.uid);

                        if (isLocalRevoked) {
                          return const SizedBox.shrink();
                        }

                        final text =
                        isRevoked
                            ? 'Tin nhắn đã được thu hồi'
                            : (message['message'] ?? '');

                        final status =
                            message['status'] ?? 'sent';

                        return Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),

                          child: Row(
                            mainAxisAlignment:
                            isMe
                                ? MainAxisAlignment.end
                                : MainAxisAlignment.start,

                            crossAxisAlignment:
                            CrossAxisAlignment.start,

                            children: [
                              if (!isMe)
                                CircleAvatar(
                                  radius: 18,
                                  backgroundColor: Colors.grey[300],
                                  backgroundImage: widget.receiverAvatar != null && widget.receiverAvatar!.isNotEmpty
                                      ? CachedNetworkImageProvider(widget.receiverAvatar!)
                                      : null,
                                  child: (widget.receiverAvatar == null || widget.receiverAvatar!.isEmpty)
                                      ? const Icon(
                                    Icons.person,
                                    color: Colors.black54,
                                  )
                                      : null,
                                ),
                              if (!isMe)
                                const SizedBox(width: 6),

                              Flexible(
                                child: Column(
                                  crossAxisAlignment:
                                  isMe
                                      ? CrossAxisAlignment.end
                                      : CrossAxisAlignment.start,

                                  children: [
                                    GestureDetector(
                                      onLongPress: () {
                                        _showMessageOptions(context, {...message, 'messageId': messageDoc.id});
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(
                                          color: isMe ? Colors.blue[200] : Colors.white,
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: message['type'] == 'call'
                                            ? Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              message['callStatus'] == 'missed' ? Icons.call_missed : Icons.call,
                                              color: message['callStatus'] == 'missed' ? Colors.red : Colors.green,
                                              size: 20,
                                            ),
                                            const SizedBox(width: 8),
                                            Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  message['message'],
                                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                                ),
                                                Text(
                                                  message['callStatus'] == 'missed'
                                                      ? 'Cuộc gọi nhỡ'
                                                      : 'Thời gian: ${message['callDuration']}',
                                                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                                                ),
                                              ],
                                            ),
                                          ],
                                        )
                                            : message['type'] == 'image' && message['imageUrl'] != null
                                            ? ClipRRect(
                                          borderRadius: BorderRadius.circular(8),
                                          child: CachedNetworkImage(
                                            imageUrl: message['imageUrl'],
                                            width: 200,
                                            fit: BoxFit.cover,
                                          ),
                                        )
                                            : Text(
                                          text,
                                          style: TextStyle(
                                            color: isRevoked ? Colors.grey : Colors.black,
                                            fontStyle: isRevoked ? FontStyle.italic : null,
                                          ),
                                        ),
                                      ),
                                    ),

                                    if (isMe)
                                      Padding(
                                        padding:
                                        const EdgeInsets.only(
                                          top: 4,
                                          right: 4,
                                        ),

                                        child: Text(
                                          _getStatusText(status),

                                          style:
                                          const TextStyle(
                                            fontSize: 11,
                                            color:
                                            Colors.grey,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),

                              if (isMe)
                                const SizedBox(width: 6),
                            ],
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(8),

              child: Row(
                children: [
                  IconButton(
                    onPressed: _isUploadingImage ? null : _pickAndSendImage,
                    icon: _isUploadingImage
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.image, color: Colors.blue),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _messageController,

                      decoration: InputDecoration(
                        hintText: 'Nhập tin nhắn...',

                        filled: true,
                        fillColor: Colors.white,

                        contentPadding:
                        const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),

                        border: OutlineInputBorder(
                          borderRadius:
                          BorderRadius.circular(20),
                        ),
                      ),

                      onTap: () {
                        Future.delayed(
                          const Duration(milliseconds: 300),
                              () {
                            if (_autoScrollEnabled) {
                              _scrollToBottom(
                                animated: true,
                              );
                            }
                          },
                        );
                      },
                    ),
                  ),

                  const SizedBox(width: 8),
                  CircleAvatar(
                    backgroundColor: Colors.blue,
                    child: IconButton(
                      onPressed: sendMessage,
                      icon: const Icon(Icons.send, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}