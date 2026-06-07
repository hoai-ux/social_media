import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class FriendSearchTab extends StatefulWidget {
  const FriendSearchTab({super.key});

  @override
  State<FriendSearchTab> createState() => _FriendSearchTabState();
}

class _FriendSearchTabState extends State<FriendSearchTab> {
  final TextEditingController _ctrl = TextEditingController();
  List<QueryDocumentSnapshot<Map<String, dynamic>>>? _results;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final q = _ctrl.text.trim();
    if (q.isEmpty) {
      setState(() {
        _error = 'Hãy nhập tên hoặc email trước khi tìm';
        _results = null;
      });
      return;
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      setState(() {
        _error = 'Bạn cần đăng nhập để tìm bạn';
        _results = null;
      });
      return;
    }
    final me = user.uid;

    setState(() {
      _loading = true;
      _error = null;
      _results = null;
    });

    try {
      final byName = await FirebaseFirestore.instance
          .collection('users')
          .where('username', isEqualTo: q)
          .get();

      final byEmail = await FirebaseFirestore.instance
          .collection('users')
          .where('email', isEqualTo: q)
          .get();

      final merged = <QueryDocumentSnapshot<Map<String, dynamic>>>{
        ...byName.docs,
        ...byEmail.docs,
      }
          .where((doc) => doc.id != me) // loại bỏ chính mình
          .toList();

      setState(() {
        _results = merged;
      });
    } catch (e) {
      setState(() {
        _error = 'Lỗi khi tìm kiếm: $e';
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<bool> _alreadyRequestedOrFriend(String targetUid) async {
    final me = FirebaseAuth.instance.currentUser!.uid;
    // Chỉ check những request đang pending
    final req = await FirebaseFirestore.instance
        .collection('friend_requests')
        .where('from', isEqualTo: me)
        .where('to', isEqualTo: targetUid)
        .where('status', isEqualTo: 'pending')
        .get();
    if (req.docs.isNotEmpty) return true;

    // Kiểm tra sub-collection friends
    final fr = await FirebaseFirestore.instance
        .collection('users')
        .doc(me)
        .collection('friends')
        .doc(targetUid)
        .get();
    return fr.exists;
  }

  Future<void> _sendRequest(String toUid) async {
    final from = FirebaseAuth.instance.currentUser!.uid;
    try {
      await FirebaseFirestore.instance.collection('friend_requests').add({
        'from': from,
        'to': toUid,
        'status': 'pending',
        'created': Timestamp.now(),
      });
      setState(() {}); // để nút chuyển sang "Đã gửi"
    } catch (e) {
      setState(() {
        _error = 'Gửi lời mời thất bại: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Search bar
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _ctrl,
                  decoration: const InputDecoration(
                    labelText: 'Tên hoặc email',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.search),
                onPressed: _loading ? null : _search,
              ),
            ],
          ),
        ),

        // Error message
        if (_error != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              _error!,
              style: const TextStyle(color: Colors.red),
            ),
          ),

        // Content
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : (_results == null
                  ? const Center(child: Text('Nhập rồi bấm tìm'))
                  : (_results!.isEmpty
                      ? const Center(child: Text('Không tìm thấy kết quả'))
                      : ListView.builder(
                          itemCount: _results!.length,
                          itemBuilder: (ctx, i) {
                            final doc = _results![i];
                            final data = doc.data();
                            return FutureBuilder<bool>(
                              future: _alreadyRequestedOrFriend(doc.id),
                              builder: (c2, s2) {
                                final disabled = s2.data ?? false;
                                return ListTile(
                                  leading: CircleAvatar(
                                    backgroundImage: data['avatar'] != null
                                        ? NetworkImage(data['avatar'])
                                        : null,
                                    child: data['avatar'] == null
                                        ? const Icon(Icons.person)
                                        : null,
                                  ),
                                  title: Text(data['username'] ?? ''),
                                  subtitle: Text(data['email'] ?? ''),
                                  trailing: ElevatedButton(
                                    onPressed:
                                        disabled ? null : () => _sendRequest(doc.id),
                                    child:
                                        Text(disabled ? 'Đã gửi' : 'Kết bạn'),
                                  ),
                                );
                              },
                            );
                          },
                        ))),
        ),
      ],
    );
  }
}