import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../screens/chat/chat_page.dart';
import '../../models/post_model.dart';
import '../../services/user_service.dart';
import '../../services/post_service.dart';
import '../../widgets/post_item_widget.dart';

class UserProfileScreen extends StatefulWidget {
  final String userId;

  const UserProfileScreen({super.key, required this.userId});

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  final UserService _userService = UserService();
  final PostService _postService = PostService();

  String? _friendRequestDocId;
  Map<String, dynamic>? _userData;
  List<PostModel> _userPosts = [];

  bool _isFriend = false;
  bool _loading = true;
  bool _requestSent = false;

  final String currentUserId = FirebaseAuth.instance.currentUser!.uid;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final isMyProfile = currentUserId == widget.userId;

      final userData = await _userService.getUserInfo(widget.userId);

      final friendSnapshot =
          await FirebaseFirestore.instance
              .collection('users')
              .doc(currentUserId)
              .collection('friends')
              .doc(widget.userId)
              .get();

      final isFriend = friendSnapshot.exists;

      final posts = await _postService.loadPostsByUserId(
        widget.userId,
        viewerId: currentUserId,
        isFriend: isMyProfile || isFriend,
      );

      final requestSnapshot =
          await FirebaseFirestore.instance
              .collection('friend_requests')
              .where('from', isEqualTo: currentUserId)
              .where('to', isEqualTo: widget.userId)
              .limit(1)
              .get();

      String? requestDocId;
      if (requestSnapshot.docs.isNotEmpty) {
        requestDocId = requestSnapshot.docs.first.id;
      }

      setState(() {
        _userData = userData;
        _userPosts = posts;
        _isFriend = isFriend;
        _requestSent = !isFriend && requestDocId != null;
        _friendRequestDocId = requestDocId;
        _loading = false;
      });
    } catch (e) {
      print("Lỗi khi tải dữ liệu trang cá nhân: $e");
      setState(() => _loading = false);
    }
  }

  Future<void> _unfriend() async {
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUserId)
          .collection('friends')
          .doc(widget.userId)
          .delete();

      await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.userId)
          .collection('friends')
          .doc(currentUserId)
          .delete();

      setState(() => _isFriend = false);

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Đã hủy kết bạn.')));
    } catch (e) {
      print("Lỗi khi hủy kết bạn: $e");
    }
  }

  Future<void> _sendFriendRequest() async {
    try {
      final docRef = await FirebaseFirestore.instance
          .collection('friend_requests')
          .add({
            'from': currentUserId,
            'to': widget.userId,
            'status': 'pending',
            'created': Timestamp.now(),
          });

      setState(() {
        _requestSent = true;
        _friendRequestDocId = docRef.id;
      });

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Đã gửi lời mời kết bạn.')));
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Lỗi khi gửi lời mời: $e')));
    }
  }

  Future<void> _cancelFriendRequest() async {
    if (_friendRequestDocId == null) return;

    try {
      await FirebaseFirestore.instance
          .collection('friend_requests')
          .doc(_friendRequestDocId)
          .delete();

      setState(() {
        _requestSent = false;
        _friendRequestDocId = null;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã thu hồi lời mời kết bạn.')),
      );
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Lỗi khi thu hồi lời mời: $e')));
    }
  }

  void _messageUser() {
    if (_userData == null) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (context) => ChatPage(
              receiverID: widget.userId,
              receiverUsername: _userData!['username'] ?? 'Người dùng',
              receiverAvatar: _userData!['avatar'],
            ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final isMyProfile = currentUserId == widget.userId;
    final avatarUrl = _userData?['avatar'] ?? '';
    final username = _userData?['username'] ?? 'Người dùng';

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _loadData,
        child: CustomScrollView(
          slivers: [
            SliverAppBar(
              expandedHeight: 350, // 1. TĂNG CHIỀU CAO TỪ 300 -> 350
              pinned: true,
              elevation: 0,
              backgroundColor: const Color(0xFF4059F1),
              automaticallyImplyLeading: true,
              flexibleSpace: LayoutBuilder(
                builder: (context, constraints) {
                  final top = constraints.biggest.height;
                  final collapsed =
                      top <= kToolbarHeight + MediaQuery.of(context).padding.top + 30;

                  return Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Color(0xFF6D0EB5),
                          Color(0xFF4059F1),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: SafeArea(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        alignment: collapsed ? Alignment.centerLeft : Alignment.center,
                        padding: EdgeInsets.only(
                          top: collapsed ? 0 : 24, // Tăng padding top để đẩy content xuống một chút
                          left: collapsed ? 56 : 16,
                          right: 16,
                          bottom: 16,
                        ),
                        child: collapsed
                            ? Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            CircleAvatar(
                              radius: 18,
                              backgroundImage: NetworkImage(avatarUrl),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                username,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (!isMyProfile)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    onPressed: _messageUser,
                                    icon: const Icon(
                                      Icons.message,
                                      color: Colors.white,
                                    ),
                                  ),
                                  IconButton(
                                    onPressed: _isFriend
                                        ? _unfriend
                                        : (_requestSent
                                        ? _cancelFriendRequest
                                        : _sendFriendRequest),
                                    icon: Icon(
                                      _isFriend
                                          ? Icons.person_remove
                                          : (_requestSent
                                          ? Icons.hourglass_top
                                          : Icons.person_add),
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                          ],
                        )
                        // 2. BỌC TRONG SINGLE CHILDS CROLL VIEW ĐỂ CHỐNG TRÀN VIỀN TUYỆT ĐỐI
                            : SingleChildScrollView(
                          physics: const NeverScrollableScrollPhysics(),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              CircleAvatar(
                                radius: 48, // 3. Thu nhỏ avatar lại một xíu (từ 55 -> 48)
                                backgroundColor: Colors.white,
                                child: CircleAvatar(
                                  radius: 45,
                                  backgroundImage: NetworkImage(avatarUrl),
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                username,
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 12),
                              if (!isMyProfile) _buildFriendButtons(),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: 16),
                child: _userPosts.isEmpty
                    ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(40),
                    child: Text("Chưa có bài viết nào."),
                  ),
                )
                    : ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  itemCount: _userPosts.length,
                  itemBuilder: (context, index) {
                    final post = _userPosts[index];

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: PostItemWidget(
                        post: post,
                        currentUserId: currentUserId,
                        onPostDeleted: _loadData,
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFriendButtons() {
    // Thay Row bằng Wrap để nếu màn hình quá hẹp, các nút sẽ tự động rớt xuống dòng thay vì gây lỗi đỏ tràn viền
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 12, // Khoảng cách ngang
      runSpacing: 12, // Khoảng cách dọc khi rớt dòng
      children: [
        ElevatedButton.icon(
          onPressed: _messageUser,
          icon: const Icon(Icons.message),
          label: const Text("Nhắn tin"),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: Colors.deepPurple,
            shape: const StadiumBorder(),
          ),
        ),
        if (_isFriend)
          OutlinedButton.icon(
            onPressed: _unfriend,
            icon: const Icon(Icons.person_remove),
            label: const Text("Hủy kết bạn"),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: const BorderSide(color: Colors.white),
              shape: const StadiumBorder(),
            ),
          )
        else if (_requestSent)
          ElevatedButton.icon(
            onPressed: _cancelFriendRequest,
            icon: const Icon(Icons.hourglass_top),
            label: const Text("Hủy lời mời"),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.grey,
              foregroundColor: Colors.white,
              shape: const StadiumBorder(),
            ),
          )
        else
          ElevatedButton.icon(
            onPressed: _sendFriendRequest,
            icon: const Icon(Icons.person_add),
            label: const Text("Kết bạn"),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: Colors.deepPurple,
              shape: const StadiumBorder(),
            ),
          ),
      ],
    );
  }
}
