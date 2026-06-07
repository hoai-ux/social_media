import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../../models/post_model.dart';
import '../../services/cloudinary_service.dart';
import '../../services/user_service.dart';
import '../../services/post_service.dart';

class CreatePostScreen extends StatefulWidget {
  const CreatePostScreen({super.key});

  @override
  _CreatePostScreenState createState() => _CreatePostScreenState();
}

class _CreatePostScreenState extends State<CreatePostScreen> {
  final TextEditingController _contentController = TextEditingController();
  final FirebaseAuth _auth = FirebaseAuth.instance;

  final UserService _userService = UserService();
  final PostService _postService = PostService();

  bool _isLoading = false;
  String _visibility = 'public';
  Map<String, Map<String, dynamic>> userCache = {};

  List<File> _selectedMedia = [];
  List<PlatformFile>? _pickerFiles;

  Map<String, dynamic>? _userData;

  bool _isDisposed = false;

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _contentController.dispose();
    super.dispose();
  }

  Future<void> _loadUserData() async {
    final user = _auth.currentUser;
    if (user != null) {
      _userData = await _getUserData(user.uid);
      if (!mounted || _isDisposed) return;
      setState(() {});
    }
  }

  Future<Map<String, dynamic>> _getUserData(String userId) async {
    if (userCache.containsKey(userId)) {
      return userCache[userId]!;
    } else {
      final data = await _userService.getUserInfo(userId);
      userCache[userId] = data;
      return data;
    }
  }

  void _pickMedia() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      allowedExtensions: ['jpg', 'jpeg', 'png'], // Đồng bộ ở cả 2 màn hình
      type: FileType.custom,
    );

    if (result != null && result.files.isNotEmpty) {
      List<File> selectedFiles =
      result.files
          .where((file) => file.path != null)
          .map((file) => File(file.path!))
          .toList();

      if (!mounted || _isDisposed) return;
      setState(() {
        _pickerFiles = result.files;
        _selectedMedia = selectedFiles;
      });
    }
  }

  Future<List<String>> _uploadMedia(String postId) async {
    if (_selectedMedia.isEmpty) return [];

    List<String> urls = [];
    try {
      for (File file in _selectedMedia) {
        String? url = await uploadImageToCloudinary(file, postId);
        if (url != null) urls.add(url);
      }
    } catch (e) {
      print('Error uploading media: $e');
    }
    return urls;
  }

  Future<void> _createPost() async {
    if ((_contentController.text.isEmpty && _selectedMedia.isEmpty) ||
        _userData == null) {
      return;
    }

    if (!mounted || _isDisposed) return;
    setState(() => _isLoading = true);

    final user = _auth.currentUser;
    if (user == null) return;

    try {
      final postId = FirebaseFirestore.instance.collection('posts').doc().id;
      final mediaUrls = await _uploadMedia(postId);

      final post = PostModel(
        postId: postId,
        userId: user.uid,
        userAvatar: _userData?['avatar'] ?? '',
        userName: _userData?['username'] ?? '',
        content: _contentController.text,
        visibility: _visibility,
        createdAt: Timestamp.now().toDate(),
        mediaUrls: mediaUrls,
        commentCount: 0,
        likeCount: 0,
        likedUserIds: [],
      );

      await _postService.createPost(post);
      _contentController.clear();

      if (!mounted || _isDisposed) return;
      setState(() {
        _selectedMedia.clear();
        _pickerFiles = null;
      });

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Bài đăng đã được tạo!')));

      if (!mounted || _isDisposed) return;
      Navigator.pop(context, true);
    } catch (e) {
      print("Error creating post: $e");
      if (!mounted || _isDisposed) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Đã có lỗi xảy ra')));
    } finally {
      if (!mounted || _isDisposed) return;
      setState(() => _isLoading = false);
    }
  }

  void _showVisibilityDialog() {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text('Chọn quyền xem bài đăng'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildVisibilityOption(
                  'public',
                  Icons.public,
                  'Công khai',
                  'Bài viết sẽ được tất cả mọi người thấy.',
                  Colors.blue,
                ),
                _buildVisibilityOption(
                  'private',
                  Icons.lock,
                  'Chỉ mình tôi',
                  'Chỉ bạn mới có thể thấy bài viết này.',
                  Colors.red,
                ),
                _buildVisibilityOption(
                  'friend',
                  Icons.people,
                  'Bạn bè',
                  'Chỉ bạn bè của bạn mới có thể thấy bài viết.',
                  Colors.green,
                ),
              ],
            ),
          ),
    );
  }

  Widget _buildVisibilityOption(
    String value,
    IconData icon,
    String title,
    String subtitle,
    Color color,
  ) {
    return ListTile(
      title: Row(
        children: [Icon(icon, color: color), SizedBox(width: 8), Text(title)],
      ),
      subtitle: Text(subtitle),
      leading: Radio<String>(
        value: value,
        groupValue: _visibility,
        onChanged: (value) {
          if (!mounted || _isDisposed) return;
          setState(() => _visibility = value!);
          Navigator.pop(context);
        },
      ),
    );
  }

  Widget _buildMediaPreview() {
    if (_selectedMedia.isEmpty) return SizedBox.shrink();

    if (_selectedMedia.length == 1) {
      return Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.file(
              _selectedMedia[0],
              width: MediaQuery.of(context).size.width,
              height: 250,
              fit: BoxFit.cover,
            ),
          ),
          _buildRemoveButton(() {
            if (!mounted || _isDisposed) return;
            setState(() {
              _selectedMedia.clear();
              _pickerFiles?.clear();
            });
          }),
        ],
      );
    }

    return SizedBox(
      height: 250,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: _selectedMedia.length,
        itemBuilder:
            (context, index) => Padding(
              padding: EdgeInsets.only(
                right: index == _selectedMedia.length - 1 ? 0 : 12,
              ),
              child: Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.file(
                      _selectedMedia[index],
                      width: 250,
                      height: 250,
                      fit: BoxFit.cover,
                    ),
                  ),
                  _buildRemoveButton(() {
                    if (!mounted || _isDisposed) return;
                    setState(() {
                      _selectedMedia.removeAt(index);
                      _pickerFiles?.removeAt(index);
                    });
                  }),
                ],
              ),
            ),
      ),
    );
  }

  Widget _buildRemoveButton(VoidCallback onTap) {
    return Positioned(
      top: 8,
      right: 8,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.5),
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.close, color: Colors.white, size: 24),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tạo bài viết'),
        actions: [
          IconButton(
            icon: const Icon(Icons.send),
            onPressed: _isLoading ? null : _createPost,
          ),
        ],
      ),
      resizeToAvoidBottomInset: true,
      body:
          _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _userData == null
              ? const Center(child: Text("Đang tải thông tin người dùng..."))
              : SingleChildScrollView(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          backgroundImage: NetworkImage(_userData!['avatar']),
                          radius: 28,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _userData!['username'],
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 18,
                                ),
                              ),
                              const SizedBox(height: 4),
                              GestureDetector(
                                onTap: _showVisibilityDialog,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.blue.shade50,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        _visibility == 'public'
                                            ? Icons.public
                                            : _visibility == 'private'
                                            ? Icons.lock
                                            : Icons.people,
                                        color: Colors.blue,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        _visibility == 'public'
                                            ? "Công khai"
                                            : _visibility == 'private'
                                            ? "Chỉ mình tôi"
                                            : "Bạn bè",
                                        style: const TextStyle(
                                          fontSize: 14,
                                          color: Colors.blue,
                                        ),
                                      ),
                                      const Icon(
                                        Icons.arrow_drop_down,
                                        color: Colors.blue,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _contentController,
                      decoration: const InputDecoration(
                        hintText: 'Bạn đang nghĩ gì?',
                        border: InputBorder.none,
                      ),
                      maxLines: null,
                    ),
                    const SizedBox(height: 12),
                    _buildMediaPreview(),
                    ElevatedButton.icon(
                      onPressed: _pickMedia,
                      icon: const Icon(Icons.photo),
                      label: const Text('Chọn ảnh'),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
    );
  }
}
