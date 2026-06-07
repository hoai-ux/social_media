import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class NotificationList extends StatelessWidget {
  final String currentUserId;

  const NotificationList({super.key, required this.currentUserId});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(currentUserId)
          .collection('notifications')
          .orderBy('timestamp', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return CircularProgressIndicator();

        final notifications = snapshot.data!.docs;

        return ListView.builder(
          itemCount: notifications.length,
          itemBuilder: (context, index) {
            var data = notifications[index].data() as Map<String, dynamic>;
            return ListTile(
              title: Text(data['content']),
              subtitle: Text(data['type']),
              trailing: data['read']
                  ? null
                  : Icon(Icons.circle, color: Colors.red, size: 10),
            );
          },
        );
      },
    );
  }
}
