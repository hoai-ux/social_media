import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart'; // Đã thêm thư viện này để check Like
import '../screens/profile/user_profile_screen.dart';
import '../models/comment_model.dart';

class CommentItem extends StatelessWidget {
  final Comment comment;
  final String postAuthorId;
  final Function(Offset, Comment) onLongPress;
  final Future<Map<String, dynamic>> Function(String) getUserData;
  final String Function(DateTime) timeAgo;

  // 1. THÊM 3 BIẾN NÀY VÀO
  final bool isReply;
  final VoidCallback? onReply;
  final VoidCallback? onLike;

  const CommentItem({
    super.key,
    required this.comment,
    required this.postAuthorId,
    required this.onLongPress,
    required this.getUserData,
    required this.timeAgo,
    // 2. KHAI BÁO THÊM TRONG CONSTRUCTOR
    this.isReply = false,
    this.onReply,
    this.onLike,
  });

  // ... phần @override Widget build giữ nguyên
  @override
  Widget build(BuildContext context) {
    // Kiểm tra xem người dùng hiện tại đã Like bình luận này chưa
    final currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';
    final isLiked = comment.likedUserIds.contains(currentUserId);

    return FutureBuilder<Map<String, dynamic>>(
      future: getUserData(comment.userId),
      builder: (context, userSnapshot) {
        if (userSnapshot.connectionState == ConnectionState.waiting) {
          return ListTile(
            leading: const CircleAvatar(child: CircularProgressIndicator()),
            title: const Text('Đang tải...'),
            subtitle: Text(comment.content),
          );
        }
        if (userSnapshot.hasError) {
          return ListTile(
            title: const Text('Lỗi tải người dùng'),
            subtitle: Text(comment.content),
          );
        }

        final userData = userSnapshot.data ?? {};
        final username = userData['username'] ?? 'Người dùng';
        final avatarUrl = userData['avatar'] ??
            'https://cdn2.fptshop.com.vn/small/avatar_trang_1_cd729c335b.jpg';

        return GestureDetector(
          onLongPressStart:
              (details) => onLongPress(details.globalPosition, comment),
          onLongPress: () {},
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Avatar người dùng
                GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => UserProfileScreen(userId: comment.userId),
                      ),
                    );
                  },
                  child: Container(
                    margin: const EdgeInsets.only(left: 12),
                    child: CircleAvatar(
                      radius: isReply ? 16 : 20, // Thu nhỏ avatar một chút nếu là bình luận trả lời
                      backgroundImage: NetworkImage(avatarUrl),
                    ),
                  ),
                ),
                const SizedBox(width: 12),

                // Nội dung bình luận
                Expanded(
                  child: Container(
                    margin: const EdgeInsets.only(right: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade200,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Tên người dùng và Icon Tác giả
                        Row(
                          children: [
                            Text(
                              username,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            if (comment.userId == postAuthorId) ...[
                              const SizedBox(width: 6),
                              const Icon(
                                Icons.verified,
                                size: 18,
                                color: Colors.blue,
                              ),
                              const SizedBox(width: 4),
                              const Text(
                                'Tác giả',
                                style: TextStyle(
                                  fontSize: 16,
                                  color: Colors.blue,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 4),

                        // --- THÊM NHÃN ĐÃ TRẢ LỜI ---
                        if (comment.replyToUserName != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4.0),
                            child: Text(
                              'Đã trả lời ${comment.replyToUserName}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                color: Colors.blue,
                                fontSize: 14,
                              ),
                            ),
                          ),

                        // Nội dung
                        Text(
                          comment.content,
                          style: const TextStyle(fontSize: 16),
                        ),
                        const SizedBox(height: 6),

                        // Thanh công cụ (Thích, Trả lời, Thời gian)
                        Row(
                          children: [
                            // --- CẬP NHẬT NÚT THÍCH ---
                            GestureDetector(
                              onTap: onLike,
                              child: Row(
                                children: [
                                  Icon(
                                    isLiked ? Icons.thumb_up : Icons.thumb_up_alt_outlined,
                                    size: 16,
                                    color: isLiked ? Colors.blue : Colors.grey,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Thích',
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: isLiked ? Colors.blue : Colors.grey,
                                      fontWeight: isLiked ? FontWeight.bold : FontWeight.normal,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 20),

                            // --- CẬP NHẬT NÚT TRẢ LỜI ---
                            GestureDetector(
                              onTap: onReply,
                              child: Row(
                                children: const [
                                  Icon(
                                    Icons.reply_outlined,
                                    size: 16,
                                    color: Colors.grey,
                                  ),
                                  SizedBox(width: 4),
                                  Text(
                                    'Trả lời',
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: Colors.grey,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),

                            // --- THÊM HIỂN THỊ SỐ LƯỢT THÍCH ---
                            if (comment.likeCount > 0)
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(2),
                                    decoration: const BoxDecoration(
                                      color: Colors.white,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(Icons.thumb_up, size: 12, color: Colors.blue),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    '${comment.likeCount}',
                                    style: TextStyle(fontSize: 14, color: Colors.grey.shade700),
                                  ),
                                ],
                              ),

                            const Spacer(),

                            // Hiển thị thời gian / Loading
                            comment.content == 'Đang đăng...'
                                ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                                : Text(
                              timeAgo(comment.createdAt.toLocal()),
                              style: const TextStyle(fontSize: 12),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}