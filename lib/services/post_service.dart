import '../models/post_model.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class PostService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final CollectionReference postsCollection = FirebaseFirestore.instance
      .collection('posts');

  /// Tạo bài viết mới: Lưu vào `posts` và `user_posts/{userId}/posts`
  Future<void> createPost(PostModel post) async {
    try {
      final postRef = postsCollection.doc(post.postId);

      // Ghi dữ liệu vào collection chính: posts
      await postRef.set(post.toJson());

      // Lấy thông tin người dùng từ Firestore
      final userDoc =
          await _firestore.collection('users').doc(post.userId).get();
      final username = userDoc.exists ? (userDoc.data()?['username'] ?? 'Không rõ') : 'Không rõ';

      // Cập nhật tên vào document user_posts/{userId}
      await _firestore.collection('user_posts').doc(post.userId).set({
        'name': username,
      }, SetOptions(merge: true)); // Không ghi đè nếu đã có

      // Ghi postId vào user_posts/{userId}/posts
      await _firestore
          .collection('user_posts')
          .doc(post.userId)
          .collection('posts')
          .doc(post.postId)
          .set({'postId': post.postId, 'createdAt': post.createdAt});
    } catch (e) {
      throw Exception("Error creating post: $e");
    }
  }

  /// Xoá bài viết từ cả hai nơi
  Future<void> deletePost(String postId, String userId) async {
    try {
      await postsCollection.doc(postId).delete();

      await _firestore
          .collection('user_posts')
          .doc(userId)
          .collection('posts')
          .doc(postId)
          .delete();
    } catch (e) {
      throw Exception("Error deleting post: $e");
    }
  }

  /// Tải tất cả bài viết từ collection posts
  Future<List<PostModel>> loadAllPosts() async {
    try {
      final postsSnapshot =
          await postsCollection.orderBy('createdAt', descending: true).get();

      final List<PostModel> allPosts =
          postsSnapshot.docs
              .map(
                (doc) => PostModel.fromJson(doc.data() as Map<String, dynamic>),
              )
              .toList();

      return allPosts;
    } catch (e) {
      throw Exception("Error loading posts: $e");
    }
  }
  Stream<List<PostModel>> getPostsStream() {
    return postsCollection
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
          .map(
            (doc) => PostModel.fromJson(
          doc.data() as Map<String, dynamic>,
        ),
      )
          .toList(),
    );
  }

  /// Tải bài viết theo userId và lọc theo visibility
  /// Nếu là chính chủ: lấy tất cả bài viết
  /// Nếu là bạn bè: lấy bài viết 'public' + 'friend'
  /// Nếu là người ngoài: chỉ lấy 'public'
  Future<List<PostModel>> loadPostsByUserId(
    String userId, {
    required String viewerId,
    required bool isFriend,
  }) async {
    try {
      final postIdSnapshot =
          await _firestore
              .collection('user_posts')
              .doc(userId)
              .collection('posts')
              .orderBy('createdAt', descending: true)
              .get();

      List<String> postIds = postIdSnapshot.docs.map((doc) => doc.id).toList();

      // Lấy toàn bộ post từ posts collection
      List<Future<DocumentSnapshot>> postFutures =
          postIds.map((postId) => postsCollection.doc(postId).get()).toList();

      List<DocumentSnapshot> postDocs = await Future.wait(postFutures);

      List<PostModel> filteredPosts =
          postDocs
              .where((doc) => doc.exists)
              .map(
                (doc) => PostModel.fromJson(doc.data() as Map<String, dynamic>),
              )
              .where((post) {
                // Nếu là chủ tài khoản => tất cả bài viết
                if (userId == viewerId) return true;

                // Nếu là bạn => public + friend
                if (isFriend) {
                  return post.visibility == 'public' ||
                      post.visibility == 'friend';
                }

                // Người ngoài => chỉ public
                return post.visibility == 'public';
              })
              .toList();

      return filteredPosts;
    } catch (e) {
      throw Exception("Error loading posts by user: $e");
    }
  }
}
