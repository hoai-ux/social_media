import 'package:cloud_firestore/cloud_firestore.dart';

class FirestoreService {
  static Future<void> createInAppNotification({
    required String receiverId,
    required String senderId,
    required String type,
    required String content,
  }) async {
    await FirebaseFirestore.instance
        .collection('users')
        .doc(receiverId)
        .collection('notifications')
        .add({
      'senderId': senderId,
      'type': type,
      'content': content,
      'timestamp': FieldValue.serverTimestamp(),
      'read': false,
    });
  }
}
