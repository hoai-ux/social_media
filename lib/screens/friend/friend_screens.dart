import 'package:flutter/material.dart';
import 'friend_requests_tab.dart';
import 'friends_list_tab.dart';
import 'friend_search_tab.dart';

class FriendsScreen extends StatelessWidget {
  const FriendsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Bạn bè'),
          bottom: const TabBar(tabs: [
            Tab(text: 'Danh sách'),
            Tab(text: 'Lời mời'),
            Tab(text: 'Tìm kiếm'),
          ]),
        ),
        body: const TabBarView(children: [
          FriendsListTab(),
          FriendRequestsTab(),
          FriendSearchTab(),
        ]),
      ),
    );
  }
}
