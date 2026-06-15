import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../profile/user_profile_screen.dart';
import 'package:cached_network_image/cached_network_image.dart';

class FriendsListTab extends StatelessWidget {
  const FriendsListTab({super.key});

  @override
  Widget build(BuildContext context) {
    final currentUid = FirebaseAuth.instance.currentUser!.uid;

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(currentUid)
          .collection('friends')
          .orderBy('since', descending: true)
          .snapshots(), // Vì bạn đã bật persistenceEnabled ở main, snapshots() này sẽ tự động đọc từ cache khi mất mạng
      builder: (ctx, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final docs = snap.data?.docs ?? [];
        if (docs.isEmpty) {
          return const Center(child: Text('Chưa có bạn bè nào'));
        }

        return ListView.builder(
          itemCount: docs.length,
          itemBuilder: (ctx, i) {
            final friendUid = docs[i].id;
            final sinceDate = (docs[i]['since'] as Timestamp).toDate();

            return StreamBuilder<DocumentSnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .doc(friendUid)
                  .snapshots(),
              builder: (c2, snap2) {
                if (snap2.connectionState == ConnectionState.waiting) {
                  return const ListTile(
                    leading: CircleAvatar(child: Icon(Icons.person)),
                    title: Text('Đang tải...'),
                  );
                }
                if (!snap2.hasData || !snap2.data!.exists) {
                  return const ListTile(
                    title: Text('Người dùng không tồn tại'),
                  );
                }

                final data = snap2.data!.data()! as Map<String, dynamic>;
                final bool isOnline = data['status'] == 'online';

                return ListTile(
                  leading: Stack(
                    children: [
                      // 🔴 THAY ĐỔI: Dùng CachedNetworkImageProvider để lưu cache ảnh
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: Colors.grey.shade200, // Thêm màu nền khi ảnh đang tải
                        backgroundImage: data['avatar'] != null
                            ? CachedNetworkImageProvider(data['avatar'])
                            : null,
                        child: data['avatar'] == null
                            ? const Icon(Icons.person, color: Colors.grey)
                            : null,
                      ),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          width: 14,
                          height: 14,
                          decoration: BoxDecoration(
                            color: isOnline ? Colors.green : Colors.grey.shade400,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                        ),
                      ),
                    ],
                  ),
                  title: Text(
                    data['username'] ?? 'No name',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    isOnline
                        ? 'Đang hoạt động'
                        : 'Bạn từ ${sinceDate.day}/${sinceDate.month}/${sinceDate.year}',
                    style: TextStyle(
                      color: isOnline ? Colors.green.shade700 : Colors.grey.shade600,
                      fontSize: 13,
                    ),
                  ),
                  onTap: () => _showFriendDetail(context, friendUid),
                );
              },
            );
          },
        );
      },
    );
  }

  void _showFriendDetail(BuildContext context, String friendUid) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) {
        return FutureBuilder<DocumentSnapshot>(
          // Lấy dữ liệu 1 lần. Nếu máy đang mất mạng, hàm get() này mặc định cũng sẽ
          // tự lôi dữ liệu từ bộ nhớ cache cục bộ ra, bạn không cần phải viết thêm logic!
          future: FirebaseFirestore.instance
              .collection('users')
              .doc(friendUid)
              .get(),
          builder: (ctx, snap) {
            if (snap.connectionState == ConnectionState.waiting) {
              return const SizedBox(
                height: 200,
                child: Center(child: CircularProgressIndicator()),
              );
            }
            if (!snap.hasData || !snap.data!.exists) {
              return const SizedBox(
                height: 200,
                child: Center(child: Text('Không tìm thấy người dùng')),
              );
            }

            final data = snap.data!.data()! as Map<String, dynamic>;
            final dobTs = data['dateOfBirth'] as Timestamp?;
            final dob = dobTs?.toDate();
            final gender = data['gender'] as String? ?? '';
            final isOnline = data['status'] == 'online';

            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Stack(
                    children: [
                      // 🔴 THAY ĐỔI: Dùng CachedNetworkImageProvider cho ảnh ở BottomSheet
                      CircleAvatar(
                        radius: 44,
                        backgroundColor: Colors.grey.shade200,
                        backgroundImage: data['avatar'] != null
                            ? CachedNetworkImageProvider(data['avatar'])
                            : null,
                        child: data['avatar'] == null
                            ? const Icon(Icons.person, size: 40, color: Colors.grey)
                            : null,
                      ),
                      Positioned(
                        right: 4,
                        bottom: 4,
                        child: Container(
                          width: 18,
                          height: 18,
                          decoration: BoxDecoration(
                            color: isOnline ? Colors.green : Colors.grey.shade400,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 3),
                          ),
                        ),
                      ),
                    ],
                  ),

                  // ... (Phần code hiển thị Text, Nút bấm bên dưới giữ nguyên y hệt như cũ) ...
                  const SizedBox(height: 16),
                  Text(
                    data['username'] ?? '',
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    isOnline ? 'Đang hoạt động' : 'Ngoại tuyến',
                    style: TextStyle(fontSize: 14, color: isOnline ? Colors.green : Colors.grey, fontWeight: FontWeight.w500),
                  ),

                  if ((data['bio'] as String?)?.isNotEmpty ?? false) ...[
                    const SizedBox(height: 12),
                    Text(
                      data['bio']!,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey.shade800),
                    ),
                  ],
                  const SizedBox(height: 16),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (dob != null) ...[
                        const Icon(Icons.cake, size: 18, color: Colors.blueAccent),
                        const SizedBox(width: 6),
                        Text('${dob.day}/${dob.month}/${dob.year}'),
                      ],
                      if (gender.isNotEmpty) ...[
                        const SizedBox(width: 16),
                        Icon(
                            gender == 'male' ? Icons.male : Icons.female,
                            size: 18,
                            color: gender == 'male' ? Colors.blue : Colors.pink
                        ),
                        const SizedBox(width: 6),
                        Text(gender == 'male' ? 'Nam' : 'Nữ'),
                      ],
                    ],
                  ),
                  const SizedBox(height: 24),

                  ElevatedButton.icon(
                    icon: const Icon(Icons.person),
                    label: const Text('Trang cá nhân', style: TextStyle(fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        )
                    ),
                    onPressed: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => UserProfileScreen(userId: friendUid),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 12),

                  OutlinedButton.icon(
                    icon: const Icon(Icons.person_remove, color: Colors.redAccent),
                    label: const Text('Hủy kết bạn', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
                    style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        side: const BorderSide(color: Colors.redAccent),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        )
                    ),
                    onPressed: () async {
                      final confirm = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Xác nhận'),
                          content: const Text('Bạn có chắc muốn hủy kết bạn?'),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: const Text('Hủy', style: TextStyle(color: Colors.grey)),
                            ),
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, true),
                              child: const Text('Đồng ý', style: TextStyle(color: Colors.red)),
                            ),
                          ],
                        ),
                      );
                      if (confirm != true) return;

                      try {
                        final me = FirebaseAuth.instance.currentUser!.uid;
                        final them = friendUid;
                        final batch = FirebaseFirestore.instance.batch();

                        // Xóa dữ liệu bạn bè 2 chiều
                        batch.delete(
                          FirebaseFirestore.instance
                              .collection('users')
                              .doc(me)
                              .collection('friends')
                              .doc(them),
                        );
                        batch.delete(
                          FirebaseFirestore.instance
                              .collection('users')
                              .doc(them)
                              .collection('friends')
                              .doc(me),
                        );

                        // Xóa luôn các lời mời kết bạn tồn đọng
                        final req1 = await FirebaseFirestore.instance
                            .collection('friend_requests')
                            .where('from', isEqualTo: me)
                            .where('to', isEqualTo: them)
                            .get();
                        final req2 = await FirebaseFirestore.instance
                            .collection('friend_requests')
                            .where('from', isEqualTo: them)
                            .where('to', isEqualTo: me)
                            .get();

                        for (var d in [...req1.docs, ...req2.docs]) {
                          batch.delete(d.reference);
                        }

                        await batch.commit();

                        if (context.mounted) {
                          Navigator.pop(context);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Đã hủy kết bạn')),
                          );
                        }
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Lỗi: $e'))
                          );
                        }
                      }
                    },
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            );
          },
        );
      },
    );
  }
}