import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:social_media/services/auth_service.dart';
import '../profile/user_profile_screen.dart';
import '../auth/login_screen.dart';
import 'edit_profile_screen.dart';
import '../auth/change_password_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final AuthService _auth = AuthService();
    final uid = FirebaseAuth.instance.currentUser?.uid;

    if (uid == null) {
      return const Scaffold(body: Center(child: Text('Vui lòng đăng nhập')));
    }

    final theme = Theme.of(context);
    final fmt = DateFormat('dd/MM/yyyy');

    return Scaffold(
      appBar: AppBar(
        title: const Text("Hồ sơ cá nhân"),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.menu),
            onSelected: (value) async {
              if (value == 'edit') {
                final result = await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const EditProfileScreen(),
                  ),
                );

                if (result == true) {
                  // StreamBuilder tự refresh
                }
              } else if (value == 'change_password') {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const ChangePasswordScreen(),
                  ),
                );
              } else if (value == 'logout') {
                await _auth.logout();
                if (context.mounted) {
                  Navigator.pushAndRemoveUntil(
                    context,
                    MaterialPageRoute(builder: (_) => const LoginScreen()),
                    (route) => false,
                  );
                }
              }
            },
            itemBuilder:
                (context) => [
                  const PopupMenuItem(
                    value: 'edit',
                    child: ListTile(
                      leading: Icon(Icons.edit),
                      title: Text('Chỉnh sửa hồ sơ'),
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'change_password',
                    child: ListTile(
                      leading: Icon(Icons.lock_reset),
                      title: Text('Đổi mật khẩu'),
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'logout',
                    child: ListTile(
                      leading: Icon(Icons.logout),
                      title: Text('Đăng xuất'),
                    ),
                  ),
                ],
          ),
        ],
      ),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream:
            FirebaseFirestore.instance.collection('users').doc(uid).snapshots(),
        builder: (ctx, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snap.hasError) {
            return const Center(child: Text('Đã có lỗi xảy ra!'));
          }

          if (!snap.hasData || !snap.data!.exists) {
            return const Center(child: Text('Không tìm thấy hồ sơ'));
          }

          final data = snap.data!.data()!;
          final avatarUrl =
              data['avatar'] as String? ??
              'https://cdn2.fptshop.com.vn/small/avatar_trang_1_cd729c335b.jpg';
          final username = data['username'] as String? ?? '';
          final bio = data['bio'] as String? ?? '';
          final email = data['email'] as String? ?? '';
          final gender = data['gender'] as String? ?? '';
          final dobTs = data['dateOfBirth'] as Timestamp?;
          final joinedTs = data['created_at'] as Timestamp?;
          final dob = dobTs?.toDate();
          final joined = joinedTs?.toDate();

          return SingleChildScrollView(
            child: Column(
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.only(
                    bottomLeft: Radius.circular(32),
                    bottomRight: Radius.circular(32),
                  ),
                  child: Container(
                    height: 200,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Color(0xFF6D0EB5), Color(0xFF4059F1)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black26,
                          offset: Offset(0, 4),
                          blurRadius: 8,
                        ),
                      ],
                    ),
                  ),
                ),

                Container(
                  transform: Matrix4.translationValues(0, -60, 0),
                  padding: const EdgeInsets.only(bottom: 0),
                  child: Material(
                    shape: const CircleBorder(),
                    elevation: 8,
                    child: CircleAvatar(
                      radius: 60,
                      backgroundColor: Colors.white,
                      backgroundImage: NetworkImage(avatarUrl),
                    ),
                  ),
                ),

                Text(
                  username,
                  style: theme.textTheme.titleLarge!.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 8),

                if (bio.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Text(
                      bio,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium!.copyWith(
                        fontStyle: FontStyle.italic,
                        color: Colors.grey[700],
                      ),
                    ),
                  ),

                const SizedBox(height: 24),

                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: const [
                        BoxShadow(
                          color: Colors.black12,
                          blurRadius: 12,
                          offset: Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        _buildTile(
                          Icons.cake,
                          'Ngày sinh',
                          dob != null ? fmt.format(dob) : 'Chưa cập nhật',
                        ),
                        _divider(),
                        _buildTile(
                          Icons.wc,
                          'Giới tính',
                          gender == 'male'
                              ? 'Nam'
                              : gender == 'female'
                              ? 'Nữ'
                              : 'Chưa cập nhật',
                        ),
                        if (joined != null) ...[
                          _divider(),
                          _buildTile(
                            Icons.calendar_today,
                            'Ngày tham gia',
                            fmt.format(joined),
                          ),
                        ],
                        _divider(),
                        _buildTile(Icons.email, 'Email', email),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => UserProfileScreen(userId: uid),
                          ),
                        );
                      },
                      icon: const Icon(Icons.person),
                      label: const Text("Trang cá nhân"),
                      style: ElevatedButton.styleFrom(
                        shape: const StadiumBorder(),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        backgroundColor: Colors.indigoAccent,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 32),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildTile(IconData icon, String title, String subtitle) {
    return ListTile(
      leading: Icon(icon, color: Colors.deepPurple),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(subtitle),
    );
  }

  Widget _divider() => const Divider(height: 1, thickness: 1);
}
