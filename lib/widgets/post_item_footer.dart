import 'package:flutter/material.dart';

class PostItemFooter extends StatelessWidget {
  final int likeCount;
  final int commentCount;
  final bool isLiked;
  final VoidCallback onLikePressed;
  final VoidCallback onCommentPressed;

  const PostItemFooter({
    required this.likeCount,
    required this.commentCount,
    required this.isLiked,
    required this.onLikePressed,
    required this.onCommentPressed,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              IconButton(
                icon: Icon(Icons.favorite, color: isLiked ? Colors.red : Colors.grey),
                onPressed: onLikePressed,
              ),
              const SizedBox(width: 4),
              Text('$likeCount', style: const TextStyle(fontWeight: FontWeight.w500)),
            ],
          ),
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.chat_bubble_outline),
                onPressed: onCommentPressed,
              ),
              const SizedBox(width: 4),
              Text('$commentCount', style: const TextStyle(fontWeight: FontWeight.w500)),
            ],
          ),
          Row(
            children: const [
              IconButton(icon: Icon(Icons.share_outlined), onPressed: null),
              SizedBox(width: 4),
              Text('0', style: TextStyle(fontWeight: FontWeight.w500)),
            ],
          ),
        ],
      ),
    );
  }
}
