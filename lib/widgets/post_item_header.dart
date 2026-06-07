import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../screens/profile/user_profile_screen.dart';
import '../models/post_model.dart';

class PostItemHeader extends StatelessWidget {
  final PostModel post;
  final String currentUserId;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const PostItemHeader({
    required this.post,
    required this.currentUserId,
    required this.onEdit,
    required this.onDelete,
    super.key,
  });

  String _formatTimeAgo(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inSeconds < 60) return 'Vừa xong';
    if (difference.inMinutes < 60) return '${difference.inMinutes} phút trước';
    if (difference.inHours < 24) return '${difference.inHours} giờ trước';
    if (difference.inDays == 1) {
      return 'Hôm qua lúc ${DateFormat('HH:mm').format(dateTime)}';
    }
    if (difference.inDays < 7) return '${difference.inDays} ngày trước';

    return DateFormat('dd/MM/yyyy').format(dateTime);
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        GestureDetector(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => UserProfileScreen(userId: post.userId),
              ),
            );
          },
          child: Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: Colors.grey[300],
                child: ClipOval(
                  child: CachedNetworkImage(
                    imageUrl: post.userAvatar,
                    width: 48,
                    height: 48,
                    fit: BoxFit.cover,
                    placeholder:
                        (_, __) =>
                            const CircularProgressIndicator(strokeWidth: 2),
                    errorWidget:
                        (_, __, ___) => const Icon(
                          Icons.person,
                          size: 48,
                          color: Colors.grey,
                        ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    post.userName,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    _formatTimeAgo(post.createdAt.toLocal()),
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (currentUserId == post.userId)
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_horiz),
            onSelected: (value) {
              if (value == 'edit') onEdit();
              if (value == 'delete') onDelete();
            },
            itemBuilder:
                (_) => [
                  const PopupMenuItem(
                    value: 'edit',
                    child: ListTile(
                      leading: Icon(Icons.edit),
                      title: Text('Chỉnh sửa'),
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'delete',
                    child: ListTile(
                      leading: Icon(Icons.delete, color: Colors.red),
                      title: Text('Xóa'),
                    ),
                  ),
                ],
          ),
      ],
    );
  }
}
