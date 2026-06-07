import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../models/post_model.dart';
import '../screens/post/edit_post_screen.dart';
import '../screens/post/post_comment_screen.dart';
import 'media_grid.dart';
import 'full_screen_media_view.dart';
import 'post_item_header.dart';
import 'post_item_footer.dart';

class PostItemWidget extends StatefulWidget {
  final PostModel post;
  final String currentUserId;
  final VoidCallback? onPostDeleted;
  final VoidCallback? onPostEdited;

  const PostItemWidget({
    required this.post,
    required this.currentUserId,
    this.onPostDeleted,
    this.onPostEdited,
    super.key,
  });

  @override
  State<PostItemWidget> createState() => _PostItemWidgetState();
}

class _PostItemWidgetState extends State<PostItemWidget> {
  late PostModel _post;
  late int likeCount;
  late List<String> likedUserIds;
  late bool isLiked;
  late int commentCount;

  @override
  void initState() {
    super.initState();
    _post = widget.post;
    likeCount = _post.likeCount;
    likedUserIds = List<String>.from(_post.likedUserIds);
    commentCount = _post.commentCount;
    isLiked = likedUserIds.contains(widget.currentUserId);
  }

  Future<void> _toggleLike() async {
    final postRef = FirebaseFirestore.instance.collection('posts').doc(_post.postId);
    final newLiked = !isLiked;

    setState(() {
      isLiked = newLiked;
      likeCount += newLiked ? 1 : -1;
      newLiked ? likedUserIds.add(widget.currentUserId) : likedUserIds.remove(widget.currentUserId);
    });

    try {
      await postRef.update({
        'likeCount': likeCount,
        'likedUserIds': likedUserIds,
      });
    } catch (e) {
      setState(() {
        isLiked = !newLiked;
        likeCount += newLiked ? -1 : 1;
        !newLiked ? likedUserIds.add(widget.currentUserId) : likedUserIds.remove(widget.currentUserId);
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Lỗi cập nhật lượt thích: $e')));
    }
  }

  void _openComments() async {
    final result = await Navigator.of(context).push(_createCommentRoute());
    if (result != null && result is int) {
      setState(() => commentCount = result);
    }
  }

  void _onEditPost() async {
    final updatedPost = await Navigator.push<PostModel>(
      context,
      MaterialPageRoute(
        builder: (_) => EditPostScreen(post: _post, postId: _post.postId),
      ),
    );

    if (updatedPost != null) {
      setState(() {
        _post = updatedPost;
        likeCount = updatedPost.likeCount;
        likedUserIds = List<String>.from(updatedPost.likedUserIds);
        isLiked = likedUserIds.contains(widget.currentUserId);
        commentCount = updatedPost.commentCount;
      });
      widget.onPostEdited?.call();
    }
  }

  void _onDeletePost() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Xác nhận'),
        content: const Text('Bạn có chắc muốn xóa bài viết này không?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Xóa')),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await FirebaseFirestore.instance.collection('posts').doc(_post.postId).delete();
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Xóa bài viết thành công')));
        widget.onPostDeleted?.call();
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Lỗi khi xóa bài viết: $e')));
      }
    }
  }

  Route _createCommentRoute() {
    return PageRouteBuilder(
      pageBuilder: (_, __, ___) => PostCommentScreen(post: _post),
      transitionsBuilder: (_, animation, __, child) {
        final tween = Tween(begin: const Offset(0.0, 1.0), end: Offset.zero).chain(CurveTween(curve: Curves.easeOutCubic));
        return SlideTransition(position: animation.drive(tween), child: child);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PostItemHeader(
            post: _post,
            currentUserId: widget.currentUserId,
            onEdit: _onEditPost,
            onDelete: _onDeletePost,
          ),
          const SizedBox(height: 16),
          if (_post.content.isNotEmpty)
            Text(_post.content, style: const TextStyle(fontSize: 18)),
          if (_post.mediaUrls.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: MediaGrid(
                mediaUrls: _post.mediaUrls,
                onTap: (index) => _showFullMedia(context, _post.mediaUrls, initialIndex: index),
                onDelete: (_) {},
              ),
            ),
          PostItemFooter(
            likeCount: likeCount,
            commentCount: commentCount,
            isLiked: isLiked,
            onLikePressed: _toggleLike,
            onCommentPressed: _openComments,
          ),
        ],
      ),
    );
  }

  void _showFullMedia(BuildContext context, List<String> mediaUrls, {required int initialIndex}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FullScreenMediaView(mediaUrls: mediaUrls, initialIndex: initialIndex),
      ),
    );
  }
}
