import 'package:flutter/material.dart';
import 'chat_list_tab.dart';

class ChatScreen extends StatelessWidget {
  const ChatScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Tin nhắn'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Đoạn chat'),
              Tab(text: 'Nhóm'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            ChatListTab(),
            const Center(child: Text("Tính năng nhóm đang phát triển")),
          ],
        ),
      ),
    );
  }
}
