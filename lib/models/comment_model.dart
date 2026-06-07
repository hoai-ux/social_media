import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class Comment {
  final String id;
  final String userId;
  final String content;
  final DateTime createdAt;

  // 1. Thêm các trường mới cho tính năng Like / Reply
  final List<String> likedUserIds;
  final String? parentId;
  final String? replyToUserName;

  Comment({
    required this.id,
    required this.userId,
    required this.content,
    required this.createdAt,
    this.likedUserIds = const [], // Khởi tạo mặc định là mảng rỗng
    this.parentId,
    this.replyToUserName,
  });

  // 2. Getter tiện ích để lấy nhanh số lượng Like
  int get likeCount => likedUserIds.length;

  factory Comment.fromDoc(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final Timestamp? timestamp = data['createdAt'];

    return Comment(
      id: doc.id,
      userId: data['userId'] ?? '',
      content: data['content'] ?? '',
      createdAt: timestamp != null ? timestamp.toDate() : DateTime.now(),

      // 3. Đọc thêm dữ liệu mới từ Firestore
      likedUserIds: List<String>.from(data['likedUserIds'] ?? []),
      parentId: data['parentId'],
      replyToUserName: data['replyToUserName'],
    );
  }

  // 4. Thêm hàm toJson để gọi khi add/update lên Firestore
  Map<String, dynamic> toJson() {
    return {
      'userId': userId,
      'content': content,
      'createdAt': Timestamp.fromDate(createdAt),
      'likedUserIds': likedUserIds,
      'parentId': parentId,
      'replyToUserName': replyToUserName,
    };
  }
}

class CommentOption {
  final String title;
  final IconData icon;

  CommentOption(this.title, this.icon);
}