  import 'dart:async';
  import 'package:flutter/material.dart';
  import 'package:flutter/services.dart';
  import 'package:cloud_firestore/cloud_firestore.dart';
  import 'package:firebase_auth/firebase_auth.dart';
  import 'package:flutter_dotenv/flutter_dotenv.dart';
  import 'package:zego_uikit_prebuilt_call/zego_uikit_prebuilt_call.dart';
  import '../../services/chat_service.dart';
  
  // ─────────────────────────────────────────────────────────────
  //  Cấu hình ZegoCloud — đọc từ file .env
  // ─────────────────────────────────────────────────────────────
  class ZegoConfig {
    static int get appID {
      final raw = dotenv.env['ZEGO_ID'] ?? '';
      final parsed = int.tryParse(raw);
      if (parsed == null) {
        throw StateError(
          '[ZegoConfig] ZEGO_ID không hợp lệ trong .env (giá trị: "$raw"). '
              'Phải là số nguyên.',
        );
      }
      return parsed;
    }
  
    static String get appSign {
      final sign = dotenv.env['ZEGO_APP_SIGN'] ?? '';
      if (sign.isEmpty) {
        throw StateError(
          '[ZegoConfig] ZEGO_APP_SIGN chưa được đặt trong .env.',
        );
      }
      return sign;
    }
  
    static bool get isValid {
      try {
        appID;
        appSign;
        return true;
      } catch (_) {
        return false;
      }
    }
  }
  
  // ─────────────────────────────────────────────────────────────
  //  CallPage — màn hình gọi thoại / video hoàn chỉnh
  // ─────────────────────────────────────────────────────────────
  class CallPage extends StatefulWidget {
    final String receiverID;
    final String receiverUsername;
    final String? receiverAvatar;
    final bool isVideoCall;
    final bool isCaller;
  
    const CallPage({
      super.key,
      required this.receiverID,
      required this.receiverUsername,
      this.receiverAvatar,
      required this.isVideoCall,
      required this.isCaller,
    });
  
    @override
    State<CallPage> createState() => _CallPageState();
  }
  
  class _CallPageState extends State<CallPage> with WidgetsBindingObserver {
    // ── Trạng thái ──────────────────────────────────────────────
    bool _callSaved = false;
    bool _callStarted = false;
    final Stopwatch _stopwatch = Stopwatch();
    Timer? _durationTimer;
    Timer? _timeoutTimer;
  
    // ── Firebase / Service ───────────────────────────────────────
    late final ChatService _chatService;
    late final String _callerID;
    late final String _roomID;
  
    // ─────────────────────────────────────────────────────────────
    @override
    void initState() {
      super.initState();
      WidgetsBinding.instance.addObserver(this);
      HapticFeedback.heavyImpact(); // rung khi màn hình mở
  
      _chatService = ChatService();
      _callerID = FirebaseAuth.instance.currentUser!.uid;
      _roomID = _chatService.getChatRoomID(_callerID, widget.receiverID);
  
      // THAY ĐỔI 1: Đổi timeout từ 60 giây xuống 20 giây cho cả gọi thoại và video
      _timeoutTimer = Timer(const Duration(seconds: 20), () {
        if (!_callStarted && mounted) _handleCallEnd(isMissed: true);
      });
  
      _startDurationTracking();
    }
  
    void _startDurationTracking() {
      _stopwatch.start();
      _durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    }
  
    // ── Kết thúc & lưu lịch sử ──────────────────────────────────
    Future<void> _handleCallEnd({bool isMissed = false, bool shouldPop = true}) async {
      if (_callSaved) return;
      _callSaved = true;

      _stopwatch.stop();
      _timeoutTimer?.cancel();
      _durationTimer?.cancel();

      // 1. Xóa tín hiệu gọi để bên kia tắt thông báo ngay lập tức (Giải quyết lỗi treo màn hình)
      if (widget.isCaller) {
        await ChatService().clearCallSignal(widget.receiverID);
      }

      // 2. CHỈ NGƯỜI GỌI mới lưu lịch sử vào Firebase (Giải quyết lỗi nhân đôi tin nhắn)
      if (widget.isCaller) {
        final duration = _stopwatch.elapsed;
        final durationStr = '${duration.inMinutes.toString().padLeft(2, '0')}:${(duration.inSeconds % 60).toString().padLeft(2, '0')}';

        try {
          await FirebaseFirestore.instance.collection('chat_rooms').doc(_roomID).collection('messages').add({
            'senderID': _callerID,
            'receiverID': widget.receiverID,
            'message': widget.isVideoCall ? 'Cuộc gọi video' : 'Cuộc gọi thoại',
            'type': 'call',
            'callStatus': isMissed ? 'missed' : 'completed',
            'callDuration': isMissed ? '0:00' : durationStr,
            'timestamp': FieldValue.serverTimestamp(),
            'status': 'sent',
            'hideFor': [],
          });
        } catch (e) {
          debugPrint('[CallPage] Lỗi lưu lịch sử: $e');
        }
      }

      if (mounted && shouldPop) Navigator.of(context).pop();
    }
  
    @override
    void didChangeAppLifecycleState(AppLifecycleState state) {
      if (state == AppLifecycleState.detached) {
        _handleCallEnd(isMissed: !_callStarted);
      }
    }
  
    @override
    void dispose() {
      WidgetsBinding.instance.removeObserver(this);
      _timeoutTimer?.cancel();
      _durationTimer?.cancel();
      _stopwatch.stop();
      super.dispose();
    }
  
    // ── Build ────────────────────────────────────────────────────
    @override
    Widget build(BuildContext context) {
      if (!ZegoConfig.isValid) {
        return _buildMissingConfigScreen();
      }
  
      return ZegoUIKitPrebuiltCall(
        appID: ZegoConfig.appID,
        appSign: ZegoConfig.appSign,
        userID: _callerID,
        userName: (FirebaseAuth.instance.currentUser?.displayName != null &&
            FirebaseAuth.instance.currentUser!.displayName!.trim().isNotEmpty)
            ? FirebaseAuth.instance.currentUser!.displayName!
            : 'User_$_callerID', // Thêm tiền tố để tên hiển thị thân thiện hơn thay vì chỉ hiện chuỗi ID
        callID: _roomID,
        events: ZegoUIKitPrebuiltCallEvents(
          onCallEnd: (event, defaultAction) {
            _handleCallEnd(shouldPop: false, isMissed: !_callStarted);
            defaultAction.call();
          },
          onHangUpConfirmation: (event, defaultAction) => _showHangUpDialog(context),
          user: ZegoCallUserEvents(
            onEnter: (user) {
              if (!_callStarted) {
                _callStarted = true;
                _timeoutTimer?.cancel();
                HapticFeedback.mediumImpact();
              }
            },
          ),
        ),
        config: widget.isVideoCall
            ? _videoCallConfig()
            : _voiceCallConfig(),
      );
    }
  
    ZegoUIKitPrebuiltCallConfig _videoCallConfig() {
      final config = ZegoUIKitPrebuiltCallConfig.oneOnOneVideoCall();
      config.audioVideoView.showSoundWavesInAudioMode = true;
      config.bottomMenuBar.buttons = [
        ZegoCallMenuBarButtonName.toggleCameraButton,
        ZegoCallMenuBarButtonName.switchCameraButton,
        ZegoCallMenuBarButtonName.hangUpButton,
        ZegoCallMenuBarButtonName.toggleMicrophoneButton,
        ZegoCallMenuBarButtonName.switchAudioOutputButton,
      ];
      return config;
    }
  
    ZegoUIKitPrebuiltCallConfig _voiceCallConfig() {
      final config = ZegoUIKitPrebuiltCallConfig.oneOnOneVoiceCall();
      config.bottomMenuBar.buttons = [
        ZegoCallMenuBarButtonName.toggleMicrophoneButton,
        ZegoCallMenuBarButtonName.hangUpButton,
        ZegoCallMenuBarButtonName.switchAudioOutputButton,
      ];
      return config;
    }
  
    Future<bool> _showHangUpDialog(BuildContext ctx) async {
      final result = await showDialog<bool>(
        context: ctx,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: const Color(0xFF1C1C1E),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text(
            'Kết thúc cuộc gọi?',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          content: const Text(
            'Bạn có chắc muốn kết thúc cuộc gọi này không?',
            style: TextStyle(color: Colors.white70),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Tiếp tục', style: TextStyle(color: Colors.blueAccent)),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Kết thúc', style: TextStyle(color: Colors.redAccent)),
            ),
          ],
        ),
      );
      return result ?? false;
    }
  
    Widget _buildMissingConfigScreen() {
      return Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.warning_amber_rounded, color: Colors.orangeAccent, size: 64),
                const SizedBox(height: 20),
                const Text(
                  'Chưa cấu hình ZegoCloud',
                  style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Vui lòng điền App ID và App Sign trong ZegoConfig.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white54),
                ),
                const SizedBox(height: 32),
                ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
                  child: const Text('Quay lại'),
                ),
              ],
            ),
          ),
        ),
      );
    }
  }
  
  // ─────────────────────────────────────────────────────────────
  //  IncomingCallOverlay — Widget hiện thông báo cuộc gọi đến
  // ─────────────────────────────────────────────────────────────
  class IncomingCallOverlay extends StatefulWidget {
    final String callerID;
    final String callerUsername;
    final String? callerAvatar;
    final bool isVideoCall;
    final VoidCallback onAccept;
    final VoidCallback onDecline;
  
    const IncomingCallOverlay({
      super.key,
      required this.callerID,
      required this.callerUsername,
      this.callerAvatar,
      required this.isVideoCall,
      required this.onAccept,
      required this.onDecline,
    });
  
    @override
    State<IncomingCallOverlay> createState() => _IncomingCallOverlayState();
  }
  
  class _IncomingCallOverlayState extends State<IncomingCallOverlay>
      with SingleTickerProviderStateMixin {
    late final AnimationController _pulseController;
    late final Animation<double> _pulseAnim;
    Timer? _autoDeclineTimer;
  
    // THAY ĐỔI 2: Đổi từ 30 giây xuống 20 giây để khớp với CallPage
    int _secondsLeft = 20;
  
    @override
    void initState() {
      super.initState();
  
      _startVibration();
  
      _pulseController = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1200),
      )..repeat(reverse: true);
      _pulseAnim = Tween<double>(begin: 1.0, end: 1.15).animate(
        CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
      );
  
      // Đếm ngược tự động từ chối sau 20s
      _autoDeclineTimer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted) { t.cancel(); return; }
        setState(() => _secondsLeft--);
        if (_secondsLeft <= 0) {
          t.cancel();
          widget.onDecline();
        }
      });
    }
  
    Future<void> _startVibration() async {
      for (int i = 0; i < 5; i++) {
        await Future.delayed(const Duration(milliseconds: 600));
        if (!mounted) break;
        HapticFeedback.heavyImpact();
      }
    }
  
    @override
    void dispose() {
      _pulseController.dispose();
      _autoDeclineTimer?.cancel();
      super.dispose();
    }
  
    @override
    Widget build(BuildContext context) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Column(
            children: [
              const SizedBox(height: 60),
  
              Text(
                widget.isVideoCall ? 'Cuộc gọi video đến' : 'Cuộc gọi thoại đến',
                style: const TextStyle(color: Colors.white54, fontSize: 16),
              ),
              const SizedBox(height: 32),
  
              ScaleTransition(
                scale: _pulseAnim,
                child: Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.greenAccent.withOpacity(0.6), width: 3),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.greenAccent.withOpacity(0.25),
                        blurRadius: 30,
                        spreadRadius: 10,
                      ),
                    ],
                  ),
                  child: CircleAvatar(
                    radius: 60,
                    backgroundImage: widget.callerAvatar != null && widget.callerAvatar!.isNotEmpty
                        ? NetworkImage(widget.callerAvatar!) : null,
                    backgroundColor: Colors.grey[800],
                    child: widget.callerAvatar == null || widget.callerAvatar!.isEmpty
                        ? const Icon(Icons.person, size: 56, color: Colors.white54) : null,
                  ),
                ),
              ),
              const SizedBox(height: 24),
  
              Text(
                widget.callerUsername,
                style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
  
              Text(
                'Tự động từ chối sau ${_secondsLeft}s',
                style: TextStyle(color: Colors.white.withOpacity(0.4), fontSize: 13),
              ),
  
              const Spacer(),
  
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 40),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _ActionButton(
                      icon: Icons.call_end,
                      color: Colors.redAccent,
                      label: 'Từ chối',
                      onTap: widget.onDecline,
                    ),
                    _ActionButton(
                      icon: widget.isVideoCall ? Icons.videocam : Icons.call,
                      color: Colors.greenAccent,
                      label: 'Bắt máy',
                      onTap: widget.onAccept,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }
  }
  
  class _ActionButton extends StatelessWidget {
    final IconData icon;
    final Color color;
    final String label;
    final VoidCallback onTap;
  
    const _ActionButton({
      required this.icon,
      required this.color,
      required this.label,
      required this.onTap,
    });
  
    @override
    Widget build(BuildContext context) {
      return Column(
        children: [
          GestureDetector(
            onTap: onTap,
            child: Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                boxShadow: [BoxShadow(color: color.withOpacity(0.4), blurRadius: 16, spreadRadius: 2)],
              ),
              child: Icon(icon, color: Colors.white, size: 32),
            ),
          ),
          const SizedBox(height: 10),
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 13)),
        ],
      );
    }
  }