  import 'package:firebase_core/firebase_core.dart';
  import 'package:firebase_auth/firebase_auth.dart';
  import 'package:flutter/material.dart';
import 'package:flutter_callkit_incoming/entities/android_params.dart';
  import 'package:flutter_callkit_incoming/entities/call_kit_params.dart';
import 'package:flutter_callkit_incoming/entities/ios_params.dart';
  import 'package:social_media/screens/auth/register_screen.dart';
  import 'package:social_media/services/auth_service.dart';
  import 'screens/auth/login_screen.dart';
  import 'screens/home/home_screen.dart';
  import 'options/firebase_options.dart';
  import 'package:flutter_dotenv/flutter_dotenv.dart';
  import 'package:cloud_firestore/cloud_firestore.dart';
  import 'package:firebase_messaging/firebase_messaging.dart';
  import 'package:flutter_callkit_incoming/flutter_callkit_incoming.dart';
  import 'package:uuid/uuid.dart';

  @pragma('vm:entry-point')
  Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
    if (message.data['type'] == 'call') {
      final callUUID = message.data['roomID'] ?? const Uuid().v4();

      CallKitParams callKitParams = CallKitParams(
        id: callUUID,
        nameCaller: message.data['callerName'],
        appName: 'Roomio',
        avatar: message.data['callerAvatar'],
        handle: 'Cuộc gọi đến',
        type: message.data['isVideo'] == 'true' ? 1 : 0,
        duration: 30000, // Reo trong 30s
        textAccept: 'Nghe',
        textDecline: 'Từ chối',

        // ĐÃ SỬA LẠI: Chữ 'A' viết hoa
        android: const AndroidParams(
          isCustomNotification: true,
          isShowLogo: false,
          ringtonePath: 'system_ringtone_default',
          backgroundColor: '#0955fa',
          backgroundUrl: 'assets/test.png',
          actionColor: '#4CAF50',
        ),

        // ĐÃ SỬA LẠI: Bỏ tiền tố CallKit
        ios: const IOSParams(
          iconName: 'CallKitIcon',
          handleType: 'generic',
          supportsVideo: true,
          maximumCallGroups: 2,
          maximumCallsPerCallGroup: 1,
          audioSessionMode: 'default',
          audioSessionActive: true,
          audioSessionPreferredSampleRate: 44100.0,
          audioSessionPreferredIOBufferDuration: 0.005,
          supportsDTMF: true,
          supportsHolding: true,
          supportsGrouping: false,
          ringtonePath: 'system_ringtone_default',
        ),
      );

      // Kích hoạt màn hình gọi native của hệ thống
      await FlutterCallkitIncoming.showCallkitIncoming(callKitParams);
    }
  }
  void main() async {
    WidgetsFlutterBinding.ensureInitialized();
    await dotenv.load(fileName: ".env");
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    // Yêu cầu quyền gửi thông báo
    FirebaseMessaging messaging = FirebaseMessaging.instance;
    await messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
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
        if (!mounted) return;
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
            // 1. XÓA CHỮ 'await' Ở ĐÂY ĐỂ TRÁNH KẸT MÀN HÌNH
            _updateStatus("online");

            // 2. THÊM DÒNG BẢO VỆ CONTEXT
            if (!mounted) return;

            // 3. VÀO THẲNG MÀN HÌNH CHÍNH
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