import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../services/chat_service.dart';
import '../chat/call_page.dart';

import '../home/home_content_screen.dart';
import '../chat/chat_screen.dart';
import '../profile/profile_screen.dart';
import '../friend/friend_screens.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;
  final ChatService _chatService = ChatService();

  // Các Screen
  final List<Widget> _screens = [
    const HomeContentScreen(),
    const FriendsScreen(),
    const ChatScreen(),
    const ProfileScreen()
  ];

  void _onPress(int value) {
    setState(() {
      _selectedIndex = value;
    });
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot>(
      // Đổi thành ChatService
      stream: _chatService.listenToIncomingCalls(),
      builder: (context, snapshot) {

        Widget mainAppContent = Scaffold(
          body: IndexedStack(
            index: _selectedIndex,
            children: _screens,
          ),
          bottomNavigationBar: BottomNavigationBar(
            currentIndex: _selectedIndex,
            onTap: _onPress,
            selectedItemColor: Colors.blueAccent,
            unselectedItemColor: Colors.black,
            type: BottomNavigationBarType.fixed,
            items: const <BottomNavigationBarItem>[
              BottomNavigationBarItem(icon: Icon(Icons.home), label: "Home"),
              BottomNavigationBarItem(icon: Icon(Icons.people), label: "Friend"),
              BottomNavigationBarItem(icon: Icon(Icons.chat), label: "Chat"),
              BottomNavigationBarItem(icon: Icon(Icons.person), label: "Profile"),
            ],
          ),
        );

        if (snapshot.hasData && snapshot.data!.exists) {
          final callData = snapshot.data!.data() as Map<String, dynamic>;

          if (callData['status'] == 'calling') {
            return Stack(
              children: [
                mainAppContent,

                IncomingCallOverlay(
                  callerID: callData['callerID'],
                  callerUsername: callData['callerName'],
                  callerAvatar: callData['callerAvatar'],
                  isVideoCall: callData['isVideo'],

                  onAccept: () async {
                    await _chatService.clearCallSignal(FirebaseAuth.instance.currentUser!.uid);

                    if (!context.mounted) return;
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => CallPage(
                          receiverID: callData['callerID'],
                          receiverUsername: callData['callerName'],
                          receiverAvatar: callData['callerAvatar'],
                          isVideoCall: callData['isVideo'],
                          isCaller: false,
                        ),
                      ),
                    );
                  },

                  onDecline: () async {
                    // Đổi thành ChatService
                    await ChatService().clearCallSignal(FirebaseAuth.instance.currentUser!.uid);
                  },
                ),
              ],
            );
          }
        }

        return mainAppContent;
      },
    );
  }
}