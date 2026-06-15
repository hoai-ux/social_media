  import 'package:firebase_core/firebase_core.dart';
  import 'package:firebase_auth/firebase_auth.dart';
  import 'package:flutter/material.dart';
  import 'package:social_media/screens/auth/register_screen.dart';
  import 'package:social_media/services/auth_service.dart';
  import 'screens/auth/login_screen.dart';
  import 'screens/home/home_screen.dart';
  import 'options/firebase_options.dart';
  import 'package:flutter_dotenv/flutter_dotenv.dart';
  import 'package:cloud_firestore/cloud_firestore.dart';


  void main() async {
    WidgetsFlutterBinding.ensureInitialized();
    await dotenv.load(fileName: ".env");
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    //luu cuc bo du lieu.,
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: true,
      cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
    );

    runApp(const MyApp());
  }

  class MyApp extends StatelessWidget {
    const MyApp({super.key});

    @override
    Widget build(BuildContext context) {
      return MaterialApp(
        title: 'Mạng Xã Hội',
        theme: ThemeData(primarySwatch: Colors.blue),
        debugShowCheckedModeBanner: false,
        routes: {
          "/": (context) => const CheckUser(),
          "/home": (context) => const HomeScreen(),
          "/login": (context) => const LoginScreen(),
          "/register": (context) => const RegisterScreen(),
        },
      );
    }
  }

  class CheckUser extends StatefulWidget {
    const CheckUser({super.key});

    @override
    State<CheckUser> createState() => _CheckUserState();
  }

  class _CheckUserState extends State<CheckUser> with WidgetsBindingObserver {
    final _auth = FirebaseAuth.instance;

    @override
    void initState() {
      super.initState();
      WidgetsBinding.instance.addObserver(this);

      AuthService().isLoggedIn().then((isLoggedIn) async {
        if (!mounted) return; // THÊM DÒNG NÀY ĐỂ BẢO VỆ CONTEXT
        if (isLoggedIn) {
          final user = _auth.currentUser;
          if (user != null && !user.emailVerified) {
            await AuthService().logout();
            if (!mounted) return;
            Navigator.pushReplacementNamed(context, "/login");
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text("Email chưa được xác minh. Vui lòng kiểm tra email của bạn."),
              ),
            );
          } else {
            await _updateStatus("online"); //  cập nhật trạng thái khi mở app
            Navigator.pushReplacementNamed(context, "/home");
          }
        } else {
          Navigator.pushReplacementNamed(context, "/login");
        }
      });
    }

    @override
    void dispose() {
      WidgetsBinding.instance.removeObserver(this);
      _updateStatus("offline"); //  khi app bị dispose (đóng)
      super.dispose();
    }

    @override
    void didChangeAppLifecycleState(AppLifecycleState state) {
      if (_auth.currentUser == null) return;

      switch (state) {
        case AppLifecycleState.resumed:
          _updateStatus("online");
          break;
        case AppLifecycleState.paused:
        case AppLifecycleState.inactive:
        case AppLifecycleState.detached:
        case AppLifecycleState.hidden:
          _updateStatus("offline");
          break;
      }
    }

    Future<void> _updateStatus(String status) async {
      final user = _auth.currentUser;
      if (user != null) {
        print("Cập nhật trạng thái: $status");
        try {
          await FirebaseFirestore.instance
              .collection("users")
              .doc(user.uid)
              .update({"status": status});
        } catch (e) {
          // Optional: print or log error
        }
      }
    }

    @override
    Widget build(BuildContext context) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
  }