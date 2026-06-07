import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../widgets/post_item_comment_widget.dart';
import '../../models/post_model.dart';
import '../../models/comment_model.dart';
import '../../services/comment_service.dart';
import '../../services/user_service.dart';

class PostCommentScreen extends StatefulWidget {
  final PostModel post;

  const PostCommentScreen({super.key, required this.post});

  @override
  State<PostCommentScreen> createState() => _PostCommentScreenState();
}

class _PostCommentScreenState extends State<PostCommentScreen> {
  final TextEditingController _commentController = TextEditingController();
  final CommentService _commentService = CommentService();
  final UserService _userService = UserService();

  var canPop = false;
  int currentCommentCount = 0;

  Map<String, Map<String, dynamic>> userCache = {};
  List<Comment> pendingComments = [];

  late Offset _tapPosition;

  // --- CÁC BIẾN STATE MỚI CHO TÍNH NĂNG REPLY ---
  Comment? _replyingToComment;
  final FocusNode _focusNode = FocusNode();

  // Biến lưu danh sách ID của các bình luận cha đang được mở rộng
  final Set<String> _expandedCommentIds = {};

  @override
  void dispose() {
    _focusNode.dispose();
    _commentController.dispose();
    super.dispose();
  }

  Future<Map<String, dynamic>> _getUserData(String userId) async {
    if (userCache.containsKey(userId)) {
      return userCache[userId]!;
    } else {
      final data = await _userService.getUserInfo(userId);
      userCache[userId] = data;
      return data;
    }
  }

  // --- HÀM LẤY TÊN ĐỂ GẮN VÀO NHÃN "ĐÃ TRẢ LỜI..." ---
  Future<String> _getUserName(String userId) async {
    try {
      final userData = await _getUserData(userId);
      return userData['username'] ?? 'Người dùng';
    } catch (e) {
      print('Lỗi khi lấy tên người dùng: $e');
      return 'Người dùng';
    }
  }

  String timeAgo(DateTime date) {
    final now = DateTime.now();
    final diff = now.difference(date);

    if (diff.inSeconds < 60) return 'Vừa xong';
    if (diff.inMinutes < 60) return '${diff.inMinutes} phút trước';
    if (diff.inHours < 24) return '${diff.inHours} giờ trước';
    if (diff.inDays == 1) return 'Hôm qua';
    if (diff.inDays < 7) return '${diff.inDays} ngày trước';
    return DateFormat('dd/MM/yyyy').format(date);
  }

  Future<void> showCommentPopupMenu(
      BuildContext context,
      Offset tapPosition,
      Comment comment,
      ) async {
    final currentUser = await _userService.getCurrentUser();
    final currentUserId = currentUser?.uid ?? '';
    final postAuthorId = widget.post.userId;

    final bool isCommentAuthor = comment.userId == currentUserId;
    final bool isPostAuthor = postAuthorId == currentUserId;

    final List<PopupMenuEntry<String>> menuItems = [];

    if (isCommentAuthor) {
      menuItems.addAll([
        PopupMenuItem(
          value: 'edit',
          child: Row(
            children: const [
              Icon(Icons.edit, size: 20),
              SizedBox(width: 8),
              Text('Sửa'),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'delete',
          child: Row(
            children: const [
              Icon(Icons.delete, size: 20),
              SizedBox(width: 8),
              Text('Xóa'),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'copy',
          child: Row(
            children: const [
              Icon(Icons.copy, size: 20),
              SizedBox(width: 8),
              Text('Sao chép'),
            ],
          ),
        ),
      ]);
    } else if (isPostAuthor) {
      menuItems.addAll([
        PopupMenuItem(
          value: 'copy',
          child: Row(
            children: const [
              Icon(Icons.copy, size: 20),
              SizedBox(width: 8),
              Text('Sao chép'),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'hide',
          child: Row(
            children: const [
              Icon(Icons.visibility_off, size: 20),
              SizedBox(width: 8),
              Text('Ẩn'),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'delete',
          child: Row(
            children: const [
              Icon(Icons.delete, size: 20),
              SizedBox(width: 8),
              Text('Xóa'),
            ],
          ),
        ),
      ]);
    } else {
      menuItems.addAll([
        PopupMenuItem(
          value: 'copy',
          child: Row(
            children: const [
              Icon(Icons.copy, size: 20),
              SizedBox(width: 8),
              Text('Sao chép'),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'hide',
          child: Row(
            children: const [
              Icon(Icons.visibility_off, size: 20),
              SizedBox(width: 8),
              Text('Ẩn'),
            ],
          ),
        ),
      ]);
    }

    final selected = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        tapPosition.dx,
        tapPosition.dy,
        tapPosition.dx,
        tapPosition.dy,
      ),
      items: menuItems,
    );

    if (selected == null) return;

    switch (selected) {
      case 'edit':
        final newContent = await showDialog<String>(
          context: context,
          builder: (context) {
            final editController = TextEditingController(text: comment.content);
            return AlertDialog(
              title: const Text('Sửa bình luận'),
              content: TextField(
                controller: editController,
                maxLines: null,
                decoration: const InputDecoration(
                  hintText: 'Nhập nội dung mới',
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Huỷ'),
                ),
                TextButton(
                  onPressed:
                      () => Navigator.pop(context, editController.text.trim()),
                  child: const Text('Lưu'),
                ),
              ],
            );
          },
        );

        if (newContent != null &&
            newContent.isNotEmpty &&
            newContent != comment.content) {
          await _commentService.updateComment(
            widget.post.postId,
            comment.id,
            newContent,
          );
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Cập nhật bình luận thành công')),
          );
        }
        break;

      case 'delete':
        final confirm = await showDialog<bool>(
          context: context,
          builder:
              (context) => AlertDialog(
            title: const Text('Xác nhận'),
            content: const Text('Bạn có chắc muốn xóa bình luận này?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Huỷ'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Xóa'),
              ),
            ],
          ),
        );
        if (confirm == true) {
          try {
            await _commentService.deleteComment(widget.post.postId, comment.id);
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Xóa bình luận thành công')),
            );
          } catch (e) {
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Xóa bình luận thất bại: $e')),
            );
          }
        }
        break;

      case 'copy':
        await Clipboard.setData(ClipboardData(text: comment.content));
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Đã sao chép bình luận')));
        break;

      case 'hide':
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Ẩn bình luận (chưa triển khai)')),
        );
        break;
    }
  }

  // --- CẬP NHẬT HÀM ADD COMMENT ĐỂ HỖ TRỢ PHẢN HỒI ---
  Future<void> _addComment() async {
    final content = _commentController.text.trim();

    if (content.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nội dung bình luận không được để trống')),
      );
      return;
    }

    final user = await _userService.getCurrentUser();
    if (user == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng đăng nhập để bình luận')),
      );
      return;
    }

    // Xử lý logic parentId và replyToUserName
    final parentId = _replyingToComment?.id;
    final finalParentId = _replyingToComment?.parentId ?? parentId;
    final replyName = _replyingToComment != null
        ? await _getUserName(_replyingToComment!.userId)
        : null;

    final tempComment = Comment(
      id: 'pending_${DateTime.now().millisecondsSinceEpoch}',
      userId: user.uid,
      content: 'Đang đăng...',
      createdAt: DateTime.now(),
      parentId: finalParentId,
      replyToUserName: replyName,
    );

    setState(() {
      pendingComments.insert(0, tempComment);

      // Tự động mở danh sách phản hồi nếu người dùng vừa reply
      if (finalParentId != null) {
        _expandedCommentIds.add(finalParentId);
      }

      _replyingToComment = null; // Đặt lại trạng thái
    });

    _commentController.clear();
    _focusNode.unfocus(); // Đóng bàn phím

    try {
      // Gọi API thêm comment mới
      await _commentService.addComment(
        widget.post.postId,
        user.uid,
        content,
        parentId: finalParentId,
        replyToUserName: replyName,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Gửi bình luận thất bại')));
    } finally {
      if (!mounted) return; // BẢO VỆ CHỐNG CRASH KHI DISPOSE
      setState(() {
        pendingComments.removeWhere((c) => c.id == tempComment.id);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // Lấy ID người dùng hiện tại để dùng cho việc Like
    final currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';

    return PopScope(
      canPop: canPop,
      onPopInvokedWithResult: (didPop, result) {
        canPop = true;
        if (!didPop) {
          Navigator.pop(context, currentCommentCount);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Bình luận bài viết'),
          leading: BackButton(
            onPressed: () {
              Navigator.pop(context, currentCommentCount);
            },
          ),
        ),
        body: Column(
          children: [
            Expanded(
              child: StreamBuilder<List<Comment>>(
                stream: _commentService.streamComments(widget.post.postId),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return Center(child: Text('Lỗi: ${snapshot.error}'));
                  }

                  final comments = [
                    ...pendingComments,
                    ...(snapshot.data ?? []),
                  ];
                  currentCommentCount = comments.length;

                  if (comments.isEmpty) {
                    return const Center(child: Text('Chưa có bình luận nào'));
                  }

                  // --- PHÂN TÁCH BÌNH LUẬN CHA - CON ---
                  final parentComments = comments.where((c) => c.parentId == null).toList();
                  final childComments = comments.where((c) => c.parentId != null).toList();

                  return ListView.builder(
                    itemCount: parentComments.length,
                    itemBuilder: (context, index) {
                      final parent = parentComments[index];
                      final children = childComments.where((c) => c.parentId == parent.id).toList();

                      // Kiểm tra xem bình luận cha này có đang được mở rộng phản hồi không
                      final isExpanded = _expandedCommentIds.contains(parent.id);

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // 1. Render bình luận cha
                          CommentItem(
                            comment: parent,
                            postAuthorId: widget.post.userId,
                            getUserData: _getUserData,
                            timeAgo: timeAgo,
                            onLongPress: (position, comment) {
                              _tapPosition = position;
                              showCommentPopupMenu(context, _tapPosition, comment);
                            },
                            // Callback cho Reply và Like
                            onReply: () {
                              setState(() => _replyingToComment = parent);
                              _focusNode.requestFocus();
                            },
                            onLike: () {
                              if (currentUserId.isNotEmpty) {
                                _commentService.toggleLikeComment(widget.post.postId, parent.id, currentUserId);
                              }
                            },
                          ),

                          // 2. Render bình luận con kèm Nút "Xem phản hồi" / "Ẩn phản hồi"
                          if (children.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(left: 52.0), // Tạo lùi đầu dòng sâu hơn một chút
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // NẾU CHƯA MỞ RỘNG
                                  if (!isExpanded)
                                    GestureDetector(
                                      onTap: () {
                                        setState(() {
                                          _expandedCommentIds.add(parent.id);
                                        });
                                      },
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(vertical: 6.0),
                                        child: Text(
                                          '—— Xem ${children.length} phản hồi',
                                          style: const TextStyle(
                                            color: Colors.blue,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ),
                                    )
                                  // NẾU ĐÃ MỞ RỘNG
                                  else ...[
                                    Column(
                                      children: children.map((child) => CommentItem(
                                        comment: child,
                                        postAuthorId: widget.post.userId,
                                        getUserData: _getUserData,
                                        timeAgo: timeAgo,
                                        onLongPress: (position, comment) {
                                          _tapPosition = position;
                                          showCommentPopupMenu(context, _tapPosition, comment);
                                        },
                                        isReply: true,
                                        onReply: () {
                                          setState(() => _replyingToComment = child);
                                          _focusNode.requestFocus();
                                        },
                                        onLike: () {
                                          if (currentUserId.isNotEmpty) {
                                            _commentService.toggleLikeComment(widget.post.postId, child.id, currentUserId);
                                          }
                                        },
                                      )).toList(),
                                    ),

                                    // Nút Ẩn phản hồi ở cuối danh sách con
                                    GestureDetector(
                                      onTap: () {
                                        setState(() {
                                          _expandedCommentIds.remove(parent.id);
                                        });
                                      },
                                      child: Padding(
                                        padding: const EdgeInsets.only(top: 4.0, bottom: 8.0),
                                        child: const Text(
                                          '—— Ẩn phản hồi',
                                          style: TextStyle(
                                            color: Colors.grey,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ]
                                ],
                              ),
                            ),
                        ],
                      );
                    },
                  );
                },
              ),
            ),
            const Divider(height: 1),
            // --- KHU VỰC NHẬP BÌNH LUẬN MỚI ---
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Hiển thị thanh "Đang phản hồi..." nếu người dùng bấm Reply
                if (_replyingToComment != null)
                  Container(
                    color: Colors.grey.shade200,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Đang phản hồi...',
                            style: const TextStyle(color: Colors.black54),
                          ),
                        ),
                        GestureDetector(
                          onTap: () {
                            setState(() => _replyingToComment = null);
                            _focusNode.unfocus();
                          },
                          child: const Icon(Icons.close, size: 18),
                        )
                      ],
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _commentController,
                          focusNode: _focusNode, // Ràng buộc FocusNode để bàn phím tự nảy lên
                          decoration: const InputDecoration(
                            hintText: 'Viết bình luận...',
                            border: OutlineInputBorder(),
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(
                              vertical: 10,
                              horizontal: 10,
                            ),
                          ),
                          minLines: 1,
                          maxLines: 3,
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        onPressed: _addComment,
                        icon: const Icon(Icons.send, color: Colors.blue),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}