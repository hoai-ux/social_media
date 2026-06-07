import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../services/cloudinary_service.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _firestore = FirebaseFirestore.instance;
  final _formKey = GlobalKey<FormState>();
  final _usernameCtrl = TextEditingController();
  final _bioCtrl = TextEditingController();

  String _gender = 'male';
  final String _defaultAvatar =
      'https://cdn2.fptshop.com.vn/small/avatar_trang_1_cd729c335b.jpg';
  int? _selectedDay, _selectedMonth, _selectedYear;

  late final List<int> _days;
  late final List<int> _years;

  bool _loading = true, _saving = false;
  String? _error;

  File? _selectedImage;
  FilePickerResult? _pickerResult;
  String? _avatarUrl;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _days = List.generate(31, (i) => i + 1);
    _years = List.generate(100, (i) => now.year - i);
    _loadUserProfile();
  }

  Future<void> _loadUserProfile() async {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    try {
      final doc = await _firestore.collection('users').doc(uid).get();

      if (!doc.exists) {
        setState(() {
          _error = 'Không tìm thấy hồ sơ của bạn.';
          _loading = false;
        });
        return;
      }

      final data = doc.data()!;
      setState(() {
        _usernameCtrl.text = data['username'] as String? ?? '';
        _bioCtrl.text = data['bio'] as String? ?? '';
        _gender = data['gender'] as String? ?? 'male';
        _avatarUrl = data['avatar'] as String?;

        final dobTs = data['dateOfBirth'] as Timestamp?;
        if (dobTs != null) {
          final dt = dobTs.toDate();
          _selectedDay = dt.day;
          _selectedMonth = dt.month;
          _selectedYear = dt.year;
        }

        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = 'Lỗi khi tải hồ sơ: $e';
        _loading = false;
      });
    }
  }

  void _pickImage() async {
    _pickerResult = await FilePicker.platform.pickFiles(
      allowMultiple: false,
      type: FileType.custom,
      allowedExtensions: ['jpg', 'jpeg', 'png'],
    );
    if (_pickerResult != null) {
      setState(() {
        _selectedImage = File(_pickerResult!.files.single.path!);
      });
    }
  }

  Future<String> _uploadAvatar(String uid) async {
    if (_selectedImage == null) {
      return _avatarUrl != null && _avatarUrl!.isNotEmpty
          ? _avatarUrl!
          : _defaultAvatar;
    }
    final url = await uploadToCloudinary(_pickerResult);
    return url.isNotEmpty
        ? url
        : (_avatarUrl != null && _avatarUrl!.isNotEmpty
        ? _avatarUrl!
        : _defaultAvatar);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedDay == null || _selectedMonth == null || _selectedYear == null) {
      setState(() => _error = 'Chọn ngày/tháng/năm sinh');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final user = FirebaseAuth.instance.currentUser!;
      final uid = user.uid;

      final avatarUrl = await _uploadAvatar(uid);
      final dob = DateTime(_selectedYear!, _selectedMonth!, _selectedDay!);
      final newUsername = _usernameCtrl.text.trim();

      final updateData = {
        'username': newUsername,
        'bio': _bioCtrl.text.trim(),
        'gender': _gender,
        'dateOfBirth': Timestamp.fromDate(dob),
        'avatar': avatarUrl,
      };

      // Cập nhật Profile
      await _firestore.collection('users').doc(uid).update(updateData);

      // Cập nhật Posts (Fix lỗi giới hạn 500 docs của Firebase Batch)
      final posts = await _firestore.collection('posts').where('userId', isEqualTo: uid).get();

      WriteBatch batch = _firestore.batch();
      int count = 0;

      for (final post in posts.docs) {
        batch.update(post.reference, {
          'userName': updateData['username'],
          'userAvatar': updateData['avatar'],
        });

        count++;
        // Firebase giới hạn 500 thao tác mỗi batch. Phải commit và tạo batch mới nếu vượt quá.
        if (count % 400 == 0) {
          await batch.commit();
          batch = _firestore.batch();
        }
      }

      final userPostsDocRef = _firestore.collection('user_posts').doc(uid);
      batch.set(
        userPostsDocRef,
        {'name': updateData['username']},
        SetOptions(merge: true),
      );

      await batch.commit();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('✅ Cập nhật hồ sơ thành công')),
      );

      Navigator.pop(context, true);

    } catch (e) {
      debugPrint('SAVE ERROR: $e');
      if (mounted) {
        setState(() => _error = 'Lỗi: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  // Decoration gốc cho các ô Text (Padding ngang rộng để đẹp)
  InputDecoration _decoration(String label) => InputDecoration(
    labelText: label,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
  );

  // Decoration RIÊNG cho Dropdown (Ép padding ngang nhỏ lại để không tràn viền)
  InputDecoration _dropdownDecoration(String label) => InputDecoration(
    labelText: label,
    labelStyle: const TextStyle(fontSize: 13),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
  );

  @override
  void dispose() {
    _usernameCtrl.dispose();
    _bioCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final email = FirebaseAuth.instance.currentUser!.email!;

    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Chỉnh sửa hồ sơ')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          children: [
            // Header gradient có nút Back
            ClipRRect(
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(32),
                bottomRight: Radius.circular(32),
              ),
              child: Container(
                height: 140,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF6D0EB5), Color(0xFF4059F1)],
                  ),
                  boxShadow: [
                    BoxShadow(color: Colors.black26, blurRadius: 6, offset: Offset(0, 4)),
                  ],
                ),
                child: SafeArea(
                  child: Stack(
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: IconButton(
                          icon: const Icon(Icons.arrow_back, color: Colors.white),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ),
                      Center(
                        child: Text(
                          'Chỉnh sửa hồ sơ',
                          style: theme.textTheme.titleLarge!.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Avatar picker
            GestureDetector(
              onTap: _pickImage,
              child: CircleAvatar(
                radius: 48,
                backgroundImage: _selectedImage != null
                    ? FileImage(_selectedImage!)
                    : (_avatarUrl != null && _avatarUrl!.isNotEmpty
                    ? NetworkImage(_avatarUrl!)
                    : NetworkImage(_defaultAvatar))
                as ImageProvider,
                child: _selectedImage == null ? const Icon(Icons.camera_alt, size: 32) : null,
              ),
            ),
            const SizedBox(height: 16),

            // Form card
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Card(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                elevation: 4,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      children: [
                        // Email (readonly)
                        TextFormField(
                          initialValue: email,
                          decoration: _decoration('Email'),
                          readOnly: true,
                        ),
                        const SizedBox(height: 16),
                        // Username
                        TextFormField(
                          controller: _usernameCtrl,
                          decoration: _decoration('Tên hiển thị'),
                          validator: (v) => v == null || v.isEmpty ? 'Không để trống' : null,
                        ),
                        const SizedBox(height: 16),
                        // Bio
                        TextFormField(
                          controller: _bioCtrl,
                          decoration: _decoration('Bio'),
                          maxLines: 3,
                        ),
                        const SizedBox(height: 16),

                        // Gender
                        Row(
                          children: [
                            const Text('Giới tính:'),
                            const SizedBox(width: 12),
                            ChoiceChip(
                              label: const Text('Nam'),
                              selected: _gender == 'male',
                              onSelected: (_) => setState(() => _gender = 'male'),
                            ),
                            const SizedBox(width: 8),
                            ChoiceChip(
                              label: const Text('Nữ'),
                              selected: _gender == 'female',
                              onSelected: (_) => setState(() => _gender = 'female'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        // Date of Birth (ĐÃ FIX TRÀN VIỀN)
                        Row(
                          children: [
                            Expanded(
                              child: DropdownButtonFormField<int>(
                                isExpanded: true, // Ép text co lại nếu quá dài
                                decoration: _dropdownDecoration('Ngày'), // Dùng padding nhỏ
                                initialValue: _selectedDay,
                                items: _days.map((d) => DropdownMenuItem(value: d, child: Text('$d'))).toList(),
                                onChanged: (v) => setState(() => _selectedDay = v),
                                validator: (v) => v == null ? 'Chọn' : null,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: DropdownButtonFormField<int>(
                                isExpanded: true,
                                decoration: _dropdownDecoration('Tháng'),
                                initialValue: _selectedMonth,
                                items: List.generate(12, (i) => i + 1).map((m) => DropdownMenuItem(value: m, child: Text('$m'))).toList(),
                                onChanged: (v) => setState(() => _selectedMonth = v),
                                validator: (v) => v == null ? 'Chọn' : null,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: DropdownButtonFormField<int>(
                                isExpanded: true,
                                decoration: _dropdownDecoration('Năm'),
                                initialValue: _selectedYear,
                                items: _years.map((y) => DropdownMenuItem(value: y, child: Text('$y'))).toList(),
                                onChanged: (v) => setState(() => _selectedYear = v),
                                validator: (v) => v == null ? 'Chọn' : null,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),

                        // Save button
                        SizedBox(
                          width: double.infinity,
                          child: _saving
                              ? const Center(child: CircularProgressIndicator())
                              : ElevatedButton(
                            onPressed: _save,
                            style: ElevatedButton.styleFrom(
                              shape: const StadiumBorder(),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              backgroundColor: const Color(0xFF4059F1),
                              foregroundColor: Colors.white,
                            ),
                            child: const Text('Lưu thay đổi', style: TextStyle(fontWeight: FontWeight.bold)),
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Cancel button
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(context),
                            style: OutlinedButton.styleFrom(
                              shape: const StadiumBorder(),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                            child: const Text('Hủy'),
                          ),
                        ),

                        if (_error != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            _error!,
                            style: const TextStyle(color: Colors.red),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}