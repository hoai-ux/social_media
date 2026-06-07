import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:social_media/services/cloudinary_service.dart';
import '../../services/auth_service.dart';
import '../auth/login_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  bool _isLoading = false;
  String? _error;

  File? _selectedImage;
  FilePickerResult? _pickerResult;

  String _gender = 'male';
  int? _day, _month, _year;

  late final List<int> _days;
  late final List<int> _years;

  bool _obscurePassword = true;
  bool _obscureConfirm = true;

  final AuthService _authService = AuthService();
  final String _defaultAvatar =
      'https://cdn2.fptshop.com.vn/small/avatar_trang_1_cd729c335b.jpg';

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _days = List.generate(31, (i) => i + 1);
    _years = List.generate(83, (i) => now.year - 18 - i);
  }

  @override
  void dispose() {
    _usernameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  void _pickImage() async {
    _pickerResult = await FilePicker.platform.pickFiles(
      allowMultiple: false,
      type: FileType.custom,
      allowedExtensions: ['jpg', 'jpeg', 'png'],
    );
    if (_pickerResult != null) {
      // Lưu ý: Nếu chạy trên Web, path sẽ là null và gây lỗi ở đây.
      setState(() {
        _selectedImage = File(_pickerResult!.files.single.path!);
      });
    }
  }

  Future<String> _uploadAvatar(String uid) async {
    if (_selectedImage == null) return _defaultAvatar;
    final url = await uploadToCloudinary(_pickerResult);
    return url.isNotEmpty ? url : _defaultAvatar;
  }

  // Đồng bộ style Textfield với màn hình Login
  InputDecoration _fieldDec(String label, {Widget? suffix}) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: Colors.black54),
      filled: true,
      fillColor: Colors.grey.shade100,
      suffixIcon: suffix,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.blue.shade400, width: 2),
      ),
      contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
    );
  }

  Widget _buildDropdown<T>({
    required String label,
    required T? value,
    required List<DropdownMenuItem<T>> items,
    required void Function(T?) onChanged,
  }) {
    return DropdownButtonFormField<T>(
      isExpanded: true, // 1. BẮT BUỘC THÊM: Ép text bên trong tự động cắt ngắn (ellipsis) thay vì đẩy viền
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Colors.black54, fontSize: 13), // Thu nhỏ text label một chút
        filled: true,
        fillColor: Colors.grey.shade100,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.blue.shade400, width: 2),
        ),
        // 2. QUAN TRỌNG: Giảm padding ngang từ 16 xuống 8 để 3 ô có không gian thở
        contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      ),
      initialValue: value,
      items: items,
      onChanged: onChanged,
      // 3. Rút gọn câu thông báo lỗi để tránh việc hiển thị chữ làm vỡ layout
      validator: (v) => v == null ? 'Chọn' : null,
      dropdownColor: Colors.white,
    );
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;
    if (_passwordCtrl.text.trim() != _confirmCtrl.text.trim()) {
      setState(() => _error = 'Mật khẩu không khớp!');
      return;
    }
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final res = await _authService.createAccountWithEmail(
        _emailCtrl.text.trim(),
        _passwordCtrl.text.trim(),
      );
      if (res != 'Account Created') {
        setState(() {
          _error = res;
          _isLoading = false;
        });
        return;
      }

      final user = FirebaseAuth.instance.currentUser!;
      final avatarUrl = await _uploadAvatar(user.uid);
      final dob = DateTime(_year!, _month!, _day!);

      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'email': user.email,
        'username': _usernameCtrl.text.trim(),
        'avatar': avatarUrl,
        'gender': _gender,
        'dateOfBirth': Timestamp.fromDate(dob),
        'status': 'offline',
        'created_at': Timestamp.now(),
      });

      await user.sendEmailVerification();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('✅ Đã gửi email xác minh đến ${user.email}')),
      );
      await Future.delayed(const Duration(seconds: 2));
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
            (route) => false,
      );
    } on FirebaseAuthException catch (e) {
      setState(() => _error = 'Đăng ký thất bại: ${e.message}');
    } catch (_) {
      setState(() => _error = 'Lỗi không xác định, thử lại sau.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Đăng ký tài khoản', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Background Gradient đồng bộ Login
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.blue.shade800, Colors.lightBlue.shade300],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
          ),

          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 80),
              child: Card(
                elevation: 8,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                color: Colors.white.withValues(alpha: 0.95),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      children: [
                        const Text(
                          'Tạo tài khoản mới',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                        const SizedBox(height: 24),

                        // Avatar picker
                        GestureDetector(
                          onTap: _pickImage,
                          child: Stack(
                            alignment: Alignment.bottomRight,
                            children: [
                              CircleAvatar(
                                radius: 48,
                                backgroundColor: Colors.grey.shade200,
                                backgroundImage: _selectedImage != null
                                    ? FileImage(_selectedImage!)
                                    : NetworkImage(_defaultAvatar) as ImageProvider,
                              ),
                              if (_selectedImage == null)
                                Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: const BoxDecoration(
                                    color: Colors.blue,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(Icons.camera_alt, size: 20, color: Colors.white),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),

                        TextFormField(
                          controller: _usernameCtrl,
                          decoration: _fieldDec('Tên người dùng'),
                          validator: (v) => v == null || v.isEmpty ? 'Không để trống' : null,
                        ),
                        const SizedBox(height: 16),

                        TextFormField(
                          controller: _emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          decoration: _fieldDec('Email'),
                          validator: (v) => v != null && v.contains('@') ? null : 'Email không hợp lệ',
                        ),
                        const SizedBox(height: 16),

                        TextFormField(
                          controller: _passwordCtrl,
                          obscureText: _obscurePassword,
                          decoration: _fieldDec(
                            'Mật khẩu',
                            suffix: IconButton(
                              icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility, color: Colors.black54),
                              onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                            ),
                          ),
                          validator: (v) => v != null && v.length >= 6 ? null : 'Ít nhất 6 ký tự',
                        ),
                        const SizedBox(height: 16),

                        TextFormField(
                          controller: _confirmCtrl,
                          obscureText: _obscureConfirm,
                          decoration: _fieldDec(
                            'Xác nhận mật khẩu',
                            suffix: IconButton(
                              icon: Icon(_obscureConfirm ? Icons.visibility_off : Icons.visibility, color: Colors.black54),
                              onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm),
                            ),
                          ),
                          validator: (v) => v != null && v.length >= 6 ? null : 'Ít nhất 6 ký tự',
                        ),
                        const SizedBox(height: 20),

                        // Gender chips
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            ChoiceChip(
                              label: const Text('Nam'),
                              selected: _gender == 'male',
                              selectedColor: Colors.blue.shade100,
                              onSelected: (_) => setState(() => _gender = 'male'),
                            ),
                            const SizedBox(width: 16),
                            ChoiceChip(
                              label: const Text('Nữ'),
                              selected: _gender == 'female',
                              selectedColor: Colors.pink.shade100,
                              onSelected: (_) => setState(() => _gender = 'female'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),

                        // DOB dropdowns
                        Row(
                          children: [
                            Expanded(
                              child: _buildDropdown<int>(
                                label: 'Ngày',
                                value: _day,
                                items: _days.map((d) => DropdownMenuItem(value: d, child: Text('$d'))).toList(),
                                onChanged: (v) => setState(() => _day = v),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _buildDropdown<int>(
                                label: 'Tháng',
                                value: _month,
                                items: List.generate(12, (i) => i + 1).map((m) => DropdownMenuItem(value: m, child: Text('$m'))).toList(),
                                onChanged: (v) => setState(() => _month = v),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _buildDropdown<int>(
                                label: 'Năm',
                                value: _year,
                                items: _years.map((y) => DropdownMenuItem(value: y, child: Text('$y'))).toList(),
                                onChanged: (v) => setState(() => _year = v),
                              ),
                            ),
                          ],
                        ),

                        if (_error != null) ...[
                          const SizedBox(height: 16),
                          Text(_error!, style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                        ],
                        const SizedBox(height: 24),

                        SizedBox(
                          width: double.infinity,
                          child: _isLoading
                              ? const Center(child: CircularProgressIndicator())
                              : ElevatedButton(
                            onPressed: _register,
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              backgroundColor: Colors.blue.shade700,
                              elevation: 2,
                            ),
                            child: const Text('Đăng ký', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}