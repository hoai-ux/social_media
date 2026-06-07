import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../../models/post_model.dart';
import '../../services/cloudinary_service.dart';
import '../../services/user_service.dart';

class EditPostScreen extends StatefulWidget {
  final PostModel post;
  final String postId;

  const EditPostScreen({super.key, required this.post, required this.postId});

  @override
  _EditPostScreenState createState() => _EditPostScreenState();
}

class _EditPostScreenState extends State<EditPostScreen> {
  final TextEditingController _contentController = TextEditingController();
  final FirebaseAuth _auth = FirebaseAuth.instance;
  bool _isLoading = false;
  String _visibility = 'public';

  final List<File> _selectedMedia = [];
  List<String> _existingMediaUrls = [];

  // Thêm biến lưu danh sách URL cần xóa
  final List<String> _mediaUrlsToDelete = [];

  final UserService _userService = UserService();
  Map<String, Map<String, dynamic>> userCache = {};
  Map<String, dynamic>? _userData;
  Map<String, dynamic>? _postData;

  @override
  void initState() {
    super.initState();
    _loadPostData();
    _loadUserData();
  }

  Future<void> _loadPostData() async {
    setState(() {
      _isLoading = true;
    });

    try {
      DocumentSnapshot postSnapshot =
      await FirebaseFirestore.instance
          .collection('posts')
          .doc(widget.postId)
          .get();

      if (postSnapshot.exists) {
        _postData = postSnapshot.data() as Map<String, dynamic>;
        _contentController.text = _postData?['content'] ?? '';
        _visibility = _postData?['visibility'] ?? 'public';

        // Tương thích ngược: Đọc 'mediaUrls' hoặc 'mediaUrl'
        List<String> mediaUrls = List<String>.from(
          _postData?['mediaUrls'] ?? _postData?['mediaUrl'] ?? [],
        );
        setState(() {
          _existingMediaUrls = mediaUrls;
        });
      }
    } catch (e) {
      print("Error loading post data: $e");
    } finally {
      if(mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _loadUserData() async {
    final user = _auth.currentUser;
    if (user != null) {
      _userData = await _getUserData(user.uid);
      if(mounted) setState(() {});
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

  Future<void> _pickMedia() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      allowedExtensions: ['jpg', 'jpeg', 'png'], // Đồng bộ với Create
      type: FileType.custom,
    );

    if (result != null && result.files.isNotEmpty) {
      List<File> selectedFiles =
      result.files
          .where((file) => file.path != null)
          .map((file) => File(file.path!))
          .toList();

      for (var file in selectedFiles) {
        bool isDuplicate = _selectedMedia.any(
              (existingFile) => existingFile.path == file.path,
        );
        if (!isDuplicate) {
          setState(() {
            _selectedMedia.add(file);
          });
        }
      }
    }
  }

  Future<void> _deleteMediaFromCloudinary(String mediaUrl) async {
    try {
      await deleteFromCloudinary(mediaUrl);
      print("Media deleted from Cloudinary: $mediaUrl");
    } catch (e) {
      print("Error deleting media: $e");
    }
  }

  Future<void> _updatePost() async {
    if (_contentController.text.isEmpty &&
        _selectedMedia.isEmpty &&
        _existingMediaUrls.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng nhập nội dung hoặc chọn ảnh')),
      );
      return;
    }

    setState(() => _isLoading = true);

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      setState(() => _isLoading = false);
      return;
    }

    try {
      // 1. Upload ảnh mới
      List<String> newMediaUrls = await _uploadMedia(widget.postId);

      // 2. Gộp ảnh cũ (chưa bị xóa) và ảnh mới
      List<String> allMediaUrls = [..._existingMediaUrls, ...newMediaUrls];

      // 3. Cập nhật bài viết
      PostModel updatedPost = widget.post.copyWith(
        content: _contentController.text,
        mediaUrls: allMediaUrls, // Dùng mediaUrls số nhiều
        visibility: _visibility,
      );

      await FirebaseFirestore.instance
          .collection('posts')
          .doc(widget.postId)
          .update(updatedPost.toJson());

      // 4. Xóa ảnh thực sự khỏi Cloudinary (Chỉ khi đã lưu Database thành công)
      for (String url in _mediaUrlsToDelete) {
        await _deleteMediaFromCloudinary(url);
      }
      _mediaUrlsToDelete.clear();

      if(!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bài viết đã được cập nhật!')),
      );
      Navigator.pop(context, updatedPost);
    } catch (e) {
      print("Error updating post: $e");
      if(!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Đã có lỗi xảy ra')));
    } finally {
      if(mounted) setState(() => _isLoading = false);
    }
  }

  Future<List<String>> _uploadMedia(String postId) async {
    if (_selectedMedia.isEmpty) return [];

    List<String> urls = [];
    try {
      for (File file in _selectedMedia) {
        String? url = await uploadImageToCloudinary(file, postId);
        if (url != null) {
          urls.add(url);
        }
      }
    } catch (e) {
      print('Error uploading media: $e');
    }

    return urls;
  }
  // Chuyển URL sang danh sách chờ xóa thay vì xóa ngay
  void _removeExistingMedia(int index) {
    if (index >= 0 && index < _existingMediaUrls.length) {
      setState(() {
        _mediaUrlsToDelete.add(_existingMediaUrls[index]);
        _existingMediaUrls.removeAt(index);
      });
    }
  }

  void _removeSelectedMedia(int index) {
    if (index >= 0 && index < _selectedMedia.length) {
      setState(() {
        _selectedMedia.removeAt(index);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Chỉnh sửa bài viết'),
        actions: [
          IconButton(
            icon: const Icon(Icons.save),
            onPressed: _isLoading ? null : _updatePost,
          ),
        ],
      ),
      body:
          _isLoading
              ? const Center(child: CircularProgressIndicator())
              : Padding(
                padding: const EdgeInsets.all(16.0),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            backgroundImage: NetworkImage(
                              _userData?['avatar'] ?? '',
                            ),
                            radius: 28,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _userData?['username'] ?? '',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 18,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.blue.shade50,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    visibilityMap[_visibility] ??
                                        Text(
                                          "Chọn quyền",
                                          style: TextStyle(
                                            color: Colors.blue,
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                    IconButton(
                                      icon: Icon(
                                        Icons.arrow_drop_down,
                                        color: Colors.blue,
                                      ),
                                      onPressed: _showVisibilityDialog,
                                    ),
                                  ],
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
                          hintText: 'Chỉnh sửa nội dung bài viết...',
                          border: InputBorder.none,
                        ),
                        maxLines: null,
                      ),
                      const SizedBox(height: 12),

                      // Hiển thị ảnh cũ (từ URL Firebase)
                      if (_existingMediaUrls.isNotEmpty)
                        SizedBox(
                          height: 250,
                          child: ListView.builder(
                            scrollDirection: Axis.horizontal,
                            itemCount: _existingMediaUrls.length,
                            itemBuilder: (context, index) {
                              return Padding(
                                padding: const EdgeInsets.only(right: 12),
                                child: Stack(
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: Image.network(
                                        _existingMediaUrls[index],
                                        width: 250,
                                        height: 250,
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                    Positioned(
                                      top: 8,
                                      right: 8,
                                      child: GestureDetector(
                                        onTap:
                                            () => _removeExistingMedia(index),
                                        child: Container(
                                          decoration: BoxDecoration(
                                            color: Colors.black.withOpacity(
                                              0.5,
                                            ),
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(
                                            Icons.close,
                                            color: Colors.white,
                                            size: 24,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),

                      const SizedBox(height: 12),

                      // Hiển thị ảnh mới đã chọn (_selectedMedia)
                      if (_selectedMedia.isNotEmpty)
                        SizedBox(
                          height: 250,
                          child: ListView.builder(
                            scrollDirection: Axis.horizontal,
                            itemCount: _selectedMedia.length,
                            itemBuilder: (context, index) {
                              return Padding(
                                padding: const EdgeInsets.only(right: 12),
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
                                    Positioned(
                                      top: 8,
                                      right: 8,
                                      child: GestureDetector(
                                        onTap:
                                            () => _removeSelectedMedia(index),
                                        child: Container(
                                          decoration: BoxDecoration(
                                            color: Colors.black.withOpacity(
                                              0.5,
                                            ),
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(
                                            Icons.close,
                                            color: Colors.white,
                                            size: 24,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),

                      const SizedBox(height: 12),
                      ElevatedButton.icon(
                        onPressed: _pickMedia,
                        icon: const Icon(Icons.photo),
                        label: const Text('Chọn ảnh mới'),
                      ),
                    ],
                  ),
                ),
              ),
    );
  }

  final Map<String, Widget> visibilityMap = {
    'public': Row(
      children: [
        Icon(Icons.public, color: Colors.blue),
        SizedBox(width: 8),
        Text(
          "Công khai",
          style: TextStyle(
            color: Colors.blue,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    ),
    'private': Row(
      children: [
        Icon(Icons.lock, color: Colors.blue),
        SizedBox(width: 8),
        Text(
          "Chỉ mình tôi",
          style: TextStyle(
            color: Colors.blue,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    ),
    'friend': Row(
      children: [
        Icon(Icons.people, color: Colors.blue),
        SizedBox(width: 8),
        Text(
          "Bạn bè",
          style: TextStyle(
            color: Colors.blue,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    ),
  };

  void _showVisibilityDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text('Chọn quyền xem bài đăng'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Public
              ListTile(
                title: Row(
                  children: [
                    Icon(Icons.public, color: Colors.blue),
                    SizedBox(width: 8),
                    Text("Công khai"),
                  ],
                ),
                subtitle: Text("Bài viết sẽ được tất cả mọi người thấy."),
                leading: Radio<String>(
                  value: "public",
                  groupValue: _visibility,
                  onChanged: (String? value) {
                    setState(() {
                      _visibility = value!;
                    });
                    Navigator.pop(context);
                  },
                ),
              ),

              // Private
              ListTile(
                title: Row(
                  children: [
                    Icon(Icons.lock, color: Colors.red),
                    SizedBox(width: 8),
                    Text("Chỉ mình tôi"),
                  ],
                ),
                subtitle: Text("Chỉ bạn mới có thể thấy bài viết này."),
                leading: Radio<String>(
                  value: "private",
                  groupValue: _visibility,
                  onChanged: (String? value) {
                    setState(() {
                      _visibility = value!;
                    });
                    Navigator.pop(context);
                  },
                ),
              ),

              // Friends
              ListTile(
                title: Row(
                  children: [
                    Icon(Icons.people, color: Colors.green),
                    SizedBox(width: 8),
                    Text("Bạn bè"),
                  ],
                ),
                subtitle: Text("Chỉ bạn bè của bạn mới có thể thấy bài viết."),
                leading: Radio<String>(
                  value: "friend",
                  groupValue: _visibility,
                  onChanged: (String? value) {
                    setState(() {
                      _visibility = value!;
                    });
                    Navigator.pop(context);
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
