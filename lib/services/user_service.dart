import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class UserService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String defaultAvatarUrl =
      "https://cdn2.fptshop.com.vn/small/avatar_trang_1_cd729c335b.jpg";

  // Lấy thông tin người dùng từ Firestore
  Future<Map<String, dynamic>> getUserInfo(String userId) async {
    try {
      final docSnapshot =
          await _firestore.collection('users').doc(userId).get();
      return docSnapshot.data() ?? {};
    } catch (e) {
      throw Exception('Error loading user info: $e');
    }
  }

  Future<DocumentSnapshot> getUserInfoUID(String uid) async {
    return await FirebaseFirestore.instance.collection('users').doc(uid).get();
  }

  // Lấy avatar của người dùng
  Future<String> getUserAvatar(String userId) async {
    try {
      final userDoc = await _firestore.collection('users').doc(userId).get();
      final userData = userDoc.data();
      return userData?['avatar'] ?? defaultAvatarUrl;
    } catch (e) {
      throw Exception('Error loading user avatar: $e');
    }
  }

  // Lấy tên người dùng
  Future<String> getUserName(String userId) async {
    try {
      final userDoc = await _firestore.collection('users').doc(userId).get();
      final userData = userDoc.data();
      return userData?['username'] ?? 'Người dùng';
    } catch (e) {
      throw Exception('Error loading user name: $e');
    }
  }

  // Lấy người dùng hiện tại
  Future<User?> getCurrentUser() async {
    return _auth.currentUser;
  }

  // Lấy danh sách bạn bè của user
  Future<List<String>> getFriendIds(String userId) async {
    final snapshot =
        await FirebaseFirestore.instance
            .collection('users')
            .doc(userId)
            .collection('friends')
            .get();

    return snapshot.docs.map((doc) => doc.id).toList();
  }
}
