import 'package:flutter/material.dart';

class SearchBarWidget extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String>? onChanged;
  final FocusNode? focusNode;
  final bool readOnly;
  final VoidCallback? onTap;

  const SearchBarWidget({
    super.key,
    required this.controller,
    this.onChanged,
    this.focusNode,
    this.readOnly = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      decoration: BoxDecoration(
        color: Colors.blue[300],
        borderRadius: BorderRadius.circular(20),
      ),
      child: TextField(
        readOnly: readOnly,
        focusNode: focusNode,
        controller: controller,
        onTap: onTap,
        onChanged: (value) {
          if (onChanged != null) {
            onChanged!(value.trim());
          }
        },
        decoration: const InputDecoration(
          hintText: 'Tìm kiếm',
          hintStyle: TextStyle(color: Colors.white70),
          border: InputBorder.none,
          prefixIcon: Icon(Icons.search, color: Colors.white),
          contentPadding: EdgeInsets.symmetric(vertical: 10),
        ),
        style: const TextStyle(color: Colors.white),
      ),
    );
  }
}
