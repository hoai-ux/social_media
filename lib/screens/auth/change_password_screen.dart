import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _currentCtrl = TextEditingController();
  final _newCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  bool _loading = false;
  String? _error;

  // Ẩn hiện mật khẩu
  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;

  @override
  void dispose() {
    _currentCtrl.dispose();
    _newCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _changePassword() async {
    if (!_formKey.currentState!.validate()) return;
    if (_newCtrl.text.trim() != _confirmCtrl.text.trim()) {
      setState(() => _error = 'Mật khẩu mới không khớp');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final user = FirebaseAuth.instance.currentUser!;
      final cred = EmailAuthProvider.credential(
        email: user.email!,
        password: _currentCtrl.text.trim(),
      );
      await user.reauthenticateWithCredential(cred);
      await user.updatePassword(_newCtrl.text.trim());

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('🔒 Đổi mật khẩu thành công!')),
      );
      Navigator.pop(context);
    } on FirebaseAuthException catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(() => _error = 'Có lỗi xảy ra. Vui lòng thử lại.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  InputDecoration _inputDecoration({
    required String label,
    required bool obscure,
    required VoidCallback toggle,
  }) {
    return InputDecoration(
      labelText: label,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      suffixIcon: IconButton(
        icon: Icon(
          obscure ? Icons.visibility : Icons.visibility_off,
        ),
        onPressed: toggle,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      // Gradient AppBar hoặc đơn giản
      appBar: AppBar(
        title: const Text('Đổi mật khẩu'),
        centerTitle: true,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          child: Column(
            children: [
              // Icon header
              Icon(
                Icons.lock_reset,
                size: 72,
                color: theme.primaryColor,
              ),
              const SizedBox(height: 16),
              Text(
                'Đổi mật khẩu',
                style: theme.textTheme.titleLarge!
                    .copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 24),

              // Card chứa form
              Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                elevation: 4,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      children: [
                        // Mật khẩu hiện tại
                        TextFormField(
                          controller: _currentCtrl,
                          decoration: _inputDecoration(
                            label: 'Mật khẩu hiện tại',
                            obscure: _obscureCurrent,
                            toggle: () => setState(
                                () => _obscureCurrent = !_obscureCurrent),
                          ),
                          obscureText: _obscureCurrent,
                          validator: (v) => v == null || v.isEmpty
                              ? 'Nhập mật khẩu hiện tại'
                              : null,
                        ),
                        const SizedBox(height: 16),

                        // Mật khẩu mới
                        TextFormField(
                          controller: _newCtrl,
                          decoration: _inputDecoration(
                            label: 'Mật khẩu mới',
                            obscure: _obscureNew,
                            toggle: () =>
                                setState(() => _obscureNew = !_obscureNew),
                          ),
                          obscureText: _obscureNew,
                          validator: (v) => (v != null && v.length < 6)
                              ? 'Phải ít nhất 6 ký tự'
                              : null,
                        ),
                        const SizedBox(height: 16),

                        // Xác nhận mật khẩu mới
                        TextFormField(
                          controller: _confirmCtrl,
                          decoration: _inputDecoration(
                            label: 'Xác nhận mật khẩu mới',
                            obscure: _obscureConfirm,
                            toggle: () => setState(
                                () => _obscureConfirm = !_obscureConfirm),
                          ),
                          obscureText: _obscureConfirm,
                          validator: (v) => (v != null && v.length < 6)
                              ? 'Phải ít nhất 6 ký tự'
                              : null,
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // Error message
              if (_error != null)
                Text(
                  _error!,
                  style: const TextStyle(color: Colors.red),
                  textAlign: TextAlign.center,
                ),

              const SizedBox(height: 12),

              // Button / Loading
              SizedBox(
                width: double.infinity,
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : ElevatedButton(
                        onPressed: _changePassword,
                        style: ElevatedButton.styleFrom(
                          shape: const StadiumBorder(),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        child: const Text('Đổi mật khẩu'),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
