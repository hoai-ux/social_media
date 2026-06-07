class NotificationModel {
  final String id;
  final String type;
  final String fromUserId;
  final String postId;
  final String message;
  final DateTime timestamp;
  final bool isRead;

  NotificationModel({
    required this.id,
    required this.type,
    required this.fromUserId,
    required this.postId,
    required this.message,
    required this.timestamp,
    required this.isRead,
  });

  factory NotificationModel.fromMap(String id, Map<String, dynamic> data) {
    return NotificationModel(
      id: id,
      type: data['type'],
      fromUserId: data['fromUserId'],
      postId: data['postId'],
      message: data['message'],
      timestamp: DateTime.fromMillisecondsSinceEpoch(data['timestamp']),
      isRead: data['isRead'] ?? false,
    );
  }
}
