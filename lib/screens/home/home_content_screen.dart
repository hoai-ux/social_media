import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../profile/user_profile_screen.dart';
import '../../models/post_model.dart';
import '../../services/user_service.dart';
import '../../services/post_service.dart';
import '../../widgets/post_item_widget.dart';
import '../../widgets/search_bar_widget.dart';
import '../post/create_post_screen.dart';
import '../post/post_search_screen.dart';

class HomeContentScreen extends StatefulWidget {
  const HomeContentScreen({super.key});

  @override
  State<HomeContentScreen> createState() => _HomeContentScreenState();
}

class _HomeContentScreenState extends State<HomeContentScreen> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  final TextEditingController _searchController = TextEditingController();
  final String _defaultAvatarUrl =
      "https://cdn2.fptshop.com.vn/small/avatar_trang_1_cd729c335b.jpg";
  final UserService _userService = UserService();
  final PostService _postService = PostService();
  Stream<List<PostModel>>? _postsStream;

  String _avatarUrl = "";
  String _currentUserId = "";
  List<String> _friendIds = [];
  bool _isLoadingUser = true;

  @override
  void initState() {
    super.initState();
    _avatarUrl = _defaultAvatarUrl;
    _initUser();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _initUser() async {
    final user =
        FirebaseAuth.instance.currentUser ??
        await _userService.getCurrentUser();

    if (user != null) {
      _currentUserId = user.uid;

      try {
        final avatarUrl = await _userService.getUserAvatar(user.uid);
        final friends = await _userService.getFriendIds(user.uid);

        setState(() {
          _avatarUrl = avatarUrl.isNotEmpty ? avatarUrl : _defaultAvatarUrl;
          _friendIds = friends;
          _postsStream = _postService.getPostsStream();
          _isLoadingUser = false;
        });
      } catch (e) {
        debugPrint("Error loading user data: $e");
        setState(() => _isLoadingUser = false);
      }
    } else {
      setState(() => _isLoadingUser = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.blueAccent,
        title: SearchBarWidget(
          controller: _searchController,
          readOnly: true,
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SearchScreen()),
            );
          },
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.image, color: Colors.white),
            onPressed: () => _navigateToCreatePost(),
          ),
          IconButton(
            icon: const Icon(Icons.notifications_none, color: Colors.white),
            onPressed: () {},
          ),
        ],
      ),
      body: Column(
        children: [
          _buildPostInput(),
          Container(height: 10, color: Colors.grey[300]),
          Expanded(child: _buildPostsList()),
        ],
      ),
    );
  }

  void _navigateToCreatePost() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CreatePostScreen()),
    );
    if (result == true) {
      setState(() {
        _postsStream = _postService.getPostsStream();
      });
    }
  }

  Widget _buildPostInput() {
    return Padding(
      padding: const EdgeInsets.all(14.0),
      child: Row(
        children: [
          InkWell(
            onTap:
                () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => UserProfileScreen(userId: _currentUserId),
                  ),
                ),
            child: CircleAvatar(
              backgroundImage: CachedNetworkImageProvider(_avatarUrl),
              radius: 24,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: InkWell(
              onTap:
                  () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const CreatePostScreen()),
                  ),
              child: Text(
                'Hôm nay bạn thế nào?',
                style: TextStyle(fontSize: 16, color: Colors.grey[700]),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPostsList() {
    if (_isLoadingUser) return const Center(child: CircularProgressIndicator());

    return StreamBuilder<List<PostModel>>(
      stream: _postsStream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(),
          );
        }

        if (snapshot.hasError) {
          return Center(
            child: Text(
              'Đã có lỗi xảy ra: ${snapshot.error}',
            ),
          );
        }

        if (!snapshot.hasData || snapshot.data!.isEmpty) {
          return const Center(
            child: Text('Chưa có bài đăng nào'),
          );
        }

        final posts = snapshot.data!
            .where((post) {
          switch (post.visibility) {
            case 'public':
              return true;

            case 'friend':
              return _friendIds.contains(post.userId) ||
                  post.userId == _currentUserId;

            case 'private':
              return post.userId == _currentUserId;

            default:
              return false;
          }
        })
            .toList();

        return ListView.builder(
          cacheExtent: 1000,
          itemCount: posts.length,
          itemBuilder: (context, index) {
            return PostItemWidget(
              key: ValueKey(posts[index].postId),
              post: posts[index],
              currentUserId: _currentUserId,

              onPostEdited: () {},

              onPostDeleted: () {},
            );
          },
        );
      },
    );
  }
}
