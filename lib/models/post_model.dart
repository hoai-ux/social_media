import 'package:cloud_firestore/cloud_firestore.dart';

class PostModel {
  final String postId;
  final String userId;
  final String userName;
  final String userAvatar;
  String content;
  final String visibility;
  final DateTime createdAt;
  final List<String> mediaUrls;

  final int likeCount;
  final List<String> likedUserIds;
  int commentCount;

  PostModel({
    required this.postId,
    required this.userId,
    required this.userName,
    required this.userAvatar,
    required this.content,
    required this.visibility,
    required this.mediaUrls,
    required this.createdAt,
    required this.likeCount,
    required this.likedUserIds,
    required this.commentCount,
  });

  PostModel copyWith({
    String? postId,
    String? userId,
    String? userName,
    String? userAvatar,
    String? content,
    String? visibility,
    List<String>? mediaUrls,
    DateTime? createdAt,
    int? likeCount,
    List<String>? likedUserIds,
    int? commentCount,
  }) {
    return PostModel(
      postId: postId ?? this.postId,
      userId: userId ?? this.userId,
      userName: userName ?? this.userName,
      userAvatar: userAvatar ?? this.userAvatar,
      content: content ?? this.content,
      visibility: visibility ?? this.visibility,
      mediaUrls: mediaUrls ?? this.mediaUrls,
      createdAt: createdAt ?? this.createdAt,
      likeCount: likeCount ?? this.likeCount,
      likedUserIds: likedUserIds ?? this.likedUserIds,
      commentCount: commentCount ?? this.commentCount,
    );
  }

  String removeVietnameseAccents(String str) {
    const withAccents =
        'àáảãạâầấẩẫậăằắẳẵặèéẻẽẹêềếểễệìíỉĩịòóỏõọôồốổỗộơờớởỡợùúủũụưừứửữựỳýỷỹỵđ';
    const withoutAccents =
        'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyyd';

    String result = str;
    for (int i = 0; i < withAccents.length; i++) {
      result = result.replaceAll(withAccents[i], withoutAccents[i]);
      result = result.replaceAll(
        withAccents[i].toUpperCase(),
        withoutAccents[i].toUpperCase(),
      );
    }
    return result;
  }

  List<String> generateSearchKeywords(String content) {
    final noAccentContent = removeVietnameseAccents(content.toLowerCase());
    return noAccentContent
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .toList();
  }

  // Convert post -> json
  Map<String, dynamic> toJson() {
    return {
      'postId': postId,
      'userId': userId,
      'userName': userName,
      'userAvatar': userAvatar,
      'content': content,
      'visibility': visibility,
      'mediaUrls': mediaUrls, // Đã đổi thành số nhiều
      'createdAt': Timestamp.fromDate(createdAt),
      'likeCount': likeCount,
      'likedUserIds': likedUserIds,
      'commentCount': commentCount,
      'searchKeywords': generateSearchKeywords(content),
    };
  }

  // Conver json -> post
  factory PostModel.fromJson(Map<String, dynamic> json) {
    return PostModel(
      postId: json['postId'] ?? '',
      userId: json['userId'] ?? '',
      userName: json['userName'] ?? '',
      userAvatar: json['userAvatar'] ?? '',
      content: json['content'] ?? '',
      visibility: json['visibility'] ?? 'public',

      // SỬA LẠI ĐOẠN NÀY: Ép kiểu an toàn từng phần tử sang String
      mediaUrls: (json['mediaUrls'] as List<dynamic>?)?.map((e) => e.toString()).toList() ??
          (json['mediaUrl'] as List<dynamic>?)?.map((e) => e.toString()).toList() ??
          [],

      createdAt: json['createdAt'] != null
          ? (json['createdAt'] as Timestamp).toDate()
          : DateTime.now(),
      likeCount: json['likeCount'] ?? 0,

      // SỬA LẠI ĐOẠN NÀY TƯƠNG TỰ
      likedUserIds: (json['likedUserIds'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],

      commentCount: json['commentCount'] ?? 0,
    );
  }

  List<String> mergeMediaUrls(List<String> newMediaUrls) {
    return [...mediaUrls, ...newMediaUrls];
  }
}