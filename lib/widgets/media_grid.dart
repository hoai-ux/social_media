import 'package:flutter/material.dart';
import 'media_item_image.dart';
import 'media_item_video.dart';

class MediaGrid extends StatelessWidget {
  final List<String> mediaUrls;
  final Function(int) onTap;
  final Function(int)? onDelete;

  const MediaGrid({super.key, required this.mediaUrls, required this.onTap, required this.onDelete});

  bool _isVideo(String url) {
    return url.endsWith('.mp4') || url.endsWith('.mov') || url.endsWith('.avi');
  }

  @override
  Widget build(BuildContext context) {
    if (mediaUrls.isEmpty) return const SizedBox.shrink();

    if (mediaUrls.length == 1) {
      return GestureDetector(
        onTap: () => onTap(0),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: _isVideo(mediaUrls[0])
              ? VideoItem(videoUrl: mediaUrls[0])  // Hiển thị video
              : ImageItem(imageUrl: mediaUrls[0]),  // Hiển thị ảnh
        ),
      );
    }

    final itemCount = mediaUrls.length > 4 ? 4 : mediaUrls.length;

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: itemCount,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 4,
        mainAxisSpacing: 4,
      ),
      itemBuilder: (context, index) {
        // Nếu có nhiều hơn 4 media, hiển thị thêm phần còn lại
        if (index == 3 && mediaUrls.length > 4) {
          return GestureDetector(
            onTap: () => onTap(index),
            child: Stack(
              fit: StackFit.expand,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: _isVideo(mediaUrls[index])
                      ? VideoItem(videoUrl: mediaUrls[index])  // Hiển thị video
                      : ImageItem(imageUrl: mediaUrls[index]),  // Hiển thị ảnh
                ),
                Container(
                  color: Colors.black.withOpacity(0.5),
                  alignment: Alignment.center,
                  child: Text(
                    '+${mediaUrls.length - 4}',  // Hiển thị số lượng media còn lại
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        return GestureDetector(
          onTap: () => onTap(index),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: _isVideo(mediaUrls[index])
                ? VideoItem(videoUrl: mediaUrls[index])  // Hiển thị video
                : ImageItem(imageUrl: mediaUrls[index]),  // Hiển thị ảnh
          ),
        );
      },
    );
  }
}
