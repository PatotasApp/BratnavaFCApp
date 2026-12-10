import 'package:flutter/material.dart';

class PollOptionImage extends StatelessWidget {
  const PollOptionImage(
      {super.key,
      required this.source,
      this.width,
      this.height,
      this.fit = BoxFit.cover});
  final String source;
  final double? width;
  final double? height;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    Widget error() => SizedBox(
        width: width,
        height: height,
        child: const Icon(Icons.broken_image_outlined));
    if (source.startsWith('data:')) {
      try {
        final data = Uri.parse(source).data;
        if (data == null ||
            !data.isBase64 ||
            !data.mimeType.startsWith('image/')) return error();
        return Image.memory(data.contentAsBytes(),
            width: width,
            height: height,
            fit: fit,
            errorBuilder: (_, __, ___) => error());
      } catch (_) {
        return error();
      }
    }
    return Image.network(source,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (_, __, ___) => error());
  }
}
