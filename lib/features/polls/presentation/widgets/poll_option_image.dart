import 'package:flutter/material.dart';

class PollImageThumbnail extends StatelessWidget {
  const PollImageThumbnail({super.key, required this.source});
  final String source;

  @override
  Widget build(BuildContext context) {
    void openImage() => showDialog<void>(
          context: context,
          builder: (_) => PollImageViewer(images: [source]),
        );
    return Tooltip(
      message: 'Ampliar imagem',
      child: Semantics(
        button: true,
        label: 'Ampliar imagem',
        onTap: openImage,
        child: GestureDetector(
          excludeFromSemantics: true,
          onTap: openImage,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: PollOptionImage(source: source, width: 44, height: 44),
          ),
        ),
      ),
    );
  }
}

class PollImageViewer extends StatelessWidget {
  const PollImageViewer({super.key, required this.images});
  final List<String> images;

  @override
  Widget build(BuildContext context) {
    final maxHeight =
        (MediaQuery.sizeOf(context).height - 64).clamp(0.0, 720.0);
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 520, maxHeight: maxHeight),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Align(
                alignment: Alignment.centerRight,
                child: IconButton(
                  tooltip: 'Fechar',
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                )),
            const SizedBox(height: 8),
            Flexible(
                child: SingleChildScrollView(
                    child: Column(children: [
              for (final image in images)
                Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: InteractiveViewer(
                          child: PollOptionImage(
                              source: image, fit: BoxFit.contain)),
                    )),
            ]))),
          ]),
        ),
      ),
    );
  }
}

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
