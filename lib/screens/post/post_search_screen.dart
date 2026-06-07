import 'package:flutter/material.dart';
import '../../widgets/search_bar_widget.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({Key? key}) : super(key: key);

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    // Focus tự động khi màn hình vừa load
    WidgetsBinding.instance.addPostFrameCallback((_) {
      FocusScope.of(context).requestFocus(_focusNode);
    });
  }

  final FocusNode _focusNode = FocusNode();

  @override
  void dispose() {
    _searchController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onSearchChanged(String keyword) {
    // Xử lý tìm kiếm ở đây
    print("Từ khóa tìm kiếm: $keyword");
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.blueAccent,
        title: SearchBarWidget(
          controller: _searchController,
          onChanged: _onSearchChanged,
          focusNode: _focusNode,
        ),
      ),
      body: Container(
        // Hiển thị kết quả search ở đây
      ),
    );
  }
}
