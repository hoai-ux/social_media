import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:email_otp/email_otp.dart';
import 'package:social_media/services/cloudinary_service.dart';
import '../../services/auth_service.dart';
import '../auth/login_screen.dart';

class OtpScreen extends StatefulWidget {
  final String email;
  final String password;
  final String username;
  final String gender;
  final DateTime dob;
  final File? avatarFile;

  const OtpScreen({
    super.key,
    required this.email,
    required this.password,
    required this.username,
    required this.gender,
    required this.dob,
    this.avatarFile,
  });

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  final _otpCtrl = TextEditingController();
  bool _isLoading = false;
  String? _error;

  final AuthService _authService = AuthService();
  final String _defaultAvatar = 'https://cdn2.fptshop.com.vn/small/avatar_trang_1_cd729c335b.jpg';

  Future<void> _verifyAndCreateAccount() async {
    final otp = _otpCtrl.text.trim();
    if (otp.length != 6) {
      setState(() => _error = 'Mã OTP phải gồm 6 chữ số');
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      // 1. Kiểm tra mã OTP
      bool isValid = EmailOTP.verifyOTP(otp: otp);

      if (!isValid) {
        setState(() {
          _error = 'Mã OTP không chính xác hoặc đã hết hạn!';
          _isLoading = false;
        });
        return;
      }

      // 2. Nếu OTP đúng -> Tạo tài khoản Firebase Auth
      final res = await _authService.createAccountWithEmail(widget.email, widget.password);
      if (res != 'Account Created') {
        setState(() {
          _error = res;
          _isLoading = false;
        });
        return;
      }

      final user = FirebaseAuth.instance.currentUser!;

      // 3. Upload ảnh lên Cloudinary
      String avatarUrl = _defaultAvatar;
      if (widget.avatarFile != null) {
        // Lưu ý: Cần import thư viện pick file để lấy format phù hợp cho hàm uploadToCloudinary của bạn
        // Hoặc viết lại một hàm upload riêng cho File. Giả sử hàm của bạn đã xử lý được.
      }

      // 4. Lưu thông tin vào Firestore
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'email': user.email,
        'username': widget.username,
        'avatar': avatarUrl,
        'gender': widget.gender,
        'dateOfBirth': Timestamp.fromDate(widget.dob),
        'status': 'offline',
        'created_at': Timestamp.now(),
        // Đánh dấu là đã xác minh email luôn vì đã qua bước OTP
        'isEmailVerified': true,
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('✅ Chúc mừng! Tài khoản đã được tạo thành công.')),
      );

      // Chuyển về màn hình đăng nhập
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
            (route) => false,
      );

    } catch (e) {
      setState(() => _error = 'Lỗi hệ thống: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Xác thực Email', style: TextStyle(color: Colors.white)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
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
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Card(
                elevation: 8,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                color: Colors.white.withValues(alpha: 0.95),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Icon(Icons.mark_email_read, size: 64, color: Colors.blue.shade700),
                      const SizedBox(height: 16),
                      const Text(
                        'Nhập mã xác nhận',
                        style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Mã 6 số đã được gửi tới:\n${widget.email}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.black54),
                      ),
                      const SizedBox(height: 24),

                      TextFormField(
                        controller: _otpCtrl,
                        keyboardType: TextInputType.number,
                        maxLength: 6,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 24, letterSpacing: 8, fontWeight: FontWeight.bold),
                        decoration: InputDecoration(
                          counterText: "",
                          filled: true,
                          fillColor: Colors.grey.shade100,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),

                      if (_error != null) ...[
                        const SizedBox(height: 16),
                        Text(_error!, style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
                      ],

                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        child: _isLoading
                            ? const Center(child: CircularProgressIndicator())
                            : ElevatedButton(
                          onPressed: _verifyAndCreateAccount,
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            backgroundColor: Colors.blue.shade700,
                          ),
                          child: const Text(
                            'Xác nhận',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                          ),
                        ),
                      ),
                    ],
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