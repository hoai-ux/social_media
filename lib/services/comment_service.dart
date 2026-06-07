import 'package:cloud_firestore/cloud_firestore.dart';
import '../../models/comment_model.dart';

class CommentService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // 1. Stream tất cả bình luận và phản hồi (Chỉ tốn 1 query duy nhất)
  Stream<List<Comment>> streamComments(String postId) {
    return _firestore
        .collection('posts')
        .doc(postId)
        .collection('comments')
    // Thường UI bình luận nên xếp cũ nhất lên đầu (asc) để đọc từ trên xuống
    // Nếu thích mới nhất lên đầu, bạn đổi lại descending: true
        .orderBy('createdAt', descending: false)
        .snapshots()
        .map(
          (snapshot) =>
          snapshot.docs.map((doc) => Comment.fromDoc(doc)).toList(),
    );
  }

  // 2. Gộp chung hàm addComment và addReply
  Future<void> addComment(
      String postId,
      String userId,
      String content, {
        String? parentId,
        String? replyToUserName,
      }) async {
    final postRef = _firestore.collection('posts').doc(postId);
    final commentRef = postRef.collection('comments').doc();

    await _firestore.runTransaction((transaction) async {
      final postSnapshot = await transaction.get(postRef);
      final postData = postSnapshot.data();
      final currentCount = (postData?['commentCount'] ?? 0) as int;

      transaction.set(commentRef, {
        'userId': userId,
        'content': content,
        'createdAt': FieldValue.serverTimestamp(),
        'likedUserIds': [], // Khởi tạo mảng like rỗng
        'parentId': parentId, // Nếu là comment gốc thì bằng null
        'replyToUserName': replyToUserName,
      });

      transaction.update(postRef, {'commentCount': currentCount + 1});
    });
  }

  // 3. Cập nhật nội dung (Không đổi)
  Future<void> updateComment(
      String postId,
      String commentId,
      String newContent,
      ) async {
    await _firestore
        .collection('posts')
        .doc(postId)
        .collection('comments')
        .doc(commentId)
        .update({'content': newContent});
  }

  // 4. Xóa bình luận (Bao gồm cả phản hồi nếu bạn truyền id của phản hồi)
  Future<void> deleteComment(String postId, String commentId) async {
    final postRef = _firestore.collection('posts').doc(postId);
    final commentRef = _firestore
        .collection('posts')
        .doc(postId)
        .collection('comments')
        .doc(commentId);

    try {
      await _firestore.runTransaction((transaction) async {
        final postSnapshot = await transaction.get(postRef);
        final postData = postSnapshot.data();
        final currentCount = (postData?['commentCount'] ?? 0) as int;

        transaction.delete(commentRef);

        final newCount = currentCount > 0 ? currentCount - 1 : 0;
        transaction.update(postRef, {'commentCount': newCount});
      });
    } catch (e) {
      throw Exception('Lỗi khi xóa comment: $e');
    }
  }

  // 5. Gộp chung likeComment, unlikeComment và isCommentLikedByUser
  // Hàm này tự động kiểm tra: Nếu đã like thì bỏ like, nếu chưa thì thêm like.
  Future<void> toggleLikeComment(
      String postId,
      String commentId,
      String userId,
      ) async {
    final commentRef = _firestore
        .collection('posts')
        .doc(postId)
        .collection('comments')
        .doc(commentId);

    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(commentRef);
      if (!snapshot.exists) return;

      List<String> currentLikes =
      List<String>.from(snapshot.data()?['likedUserIds'] ?? []);

      if (currentLikes.contains(userId)) {
        currentLikes.remove(userId); // Đã có => Xóa (Unlike)
      } else {
        currentLikes.add(userId); // Chưa có => Thêm (Like)
      }

      transaction.update(commentRef, {'likedUserIds': currentLikes});
    });
  }
}