import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class FriendRequestsTab extends StatelessWidget {
  const FriendRequestsTab({super.key});

  Future<void> _respond(String requestId, String fromUid, bool accept) async {
    final toUid = FirebaseAuth.instance.currentUser!.uid;
    final ref = FirebaseFirestore.instance
        .collection('friend_requests')
        .doc(requestId);

    // 1) Cập nhật status
    await ref.update({'status': accept ? 'accepted' : 'rejected'});

    if (accept) {
      // 2) thêm vào friends subcollection cả hai chiều
      final batch = FirebaseFirestore.instance.batch();
      final now = Timestamp.now();
      batch.set(
        FirebaseFirestore.instance
            .collection('users')
            .doc(toUid)
            .collection('friends')
            .doc(fromUid),
        {'since': now},
      );
      batch.set(
        FirebaseFirestore.instance
            .collection('users')
            .doc(fromUid)
            .collection('friends')
            .doc(toUid),
        {'since': now},
      );
      await batch.commit();
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = FirebaseAuth.instance.currentUser!.uid;
    return StreamBuilder<QuerySnapshot>(
      stream:
          FirebaseFirestore.instance
              .collection('friend_requests')
              .where('to', isEqualTo: me)
              .where('status', isEqualTo: 'pending')
              .snapshots(),
      builder: (ctx, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final docs = snap.data!.docs;
        if (docs.isEmpty) {
          return const Center(child: Text('Không có lời mời nào'));
        }
        return ListView.builder(
          itemCount: docs.length,
          itemBuilder: (c, i) {
            final doc = docs[i];
            final fromUid = doc['from'] as String;
            return FutureBuilder<DocumentSnapshot>(
              future:
                  FirebaseFirestore.instance
                      .collection('users')
                      .doc(fromUid)
                      .get(),
              builder: (c2, s2) {
                if (!s2.hasData || !s2.data!.exists) {
                  return const ListTile(
                    title: Text('Người dùng không tồn tại'),
                  );
                }
                final u = s2.data!.data() as Map<String, dynamic>;
                return ListTile(
                  leading: CircleAvatar(
                    backgroundImage: NetworkImage(u['avatar']),
                  ),
                  title: Text(u['username']),
                  subtitle: Text(u['email']),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.check, color: Colors.green),
                        onPressed: () => _respond(doc.id, fromUid, true),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.red),
                        onPressed: () => _respond(doc.id, fromUid, false),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}
