import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

class ImagePickerField extends StatefulWidget {
  final void Function(File?) onImageSelected;
  final File? initialImage;
  final double size;
  final String? defaultImageUrl;
  final bool isCircle;

  const ImagePickerField({
    super.key,
    required this.onImageSelected,
    this.initialImage,
    this.size = 80,
    this.defaultImageUrl,
    this.isCircle = true,
  });

  @override
  State<ImagePickerField> createState() => _ImagePickerFieldState();
}

class _ImagePickerFieldState extends State<ImagePickerField> {
  File? _image;
  final picker = ImagePicker();

  Future<void> _pickImage() async {
    final XFile? picked = await picker.pickImage(source: ImageSource.gallery);
    if (picked != null) {
      final file = File(picked.path);
      setState(() {
        _image = file;
      });
      widget.onImageSelected(file);
    }
  }

  @override
  Widget build(BuildContext context) {
    final displayImage = _image ?? widget.initialImage;
    final defaultUrl = widget.defaultImageUrl;

    final imageWidget =
        displayImage != null
            ? Image.file(displayImage, fit: BoxFit.cover)
            : (defaultUrl != null
                ? Image.network(defaultUrl, fit: BoxFit.cover)
                : const Icon(Icons.image, size: 40, color: Colors.white70));

    return GestureDetector(
      onTap: _pickImage,
      child: ClipOval(
        child: Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(border: Border.all(color: Colors.grey)),
          clipBehavior: Clip.antiAlias,
          child: imageWidget,
        ),
      ),
    );
  }
}
