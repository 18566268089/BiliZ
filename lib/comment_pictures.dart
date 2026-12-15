import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'community_data.dart';

class CommentPictures extends StatelessWidget {
  const CommentPictures(this.pictures, {super.key, this.compact = false});
  final List<ReplyPicture> pictures;
  final bool compact;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final single = pictures.length == 1 && !compact;
      final columns = !compact && (pictures.length == 2 || pictures.length == 4)
          ? 2
          : 3;
      final width = math.min(constraints.maxWidth, compact ? 210.0 : 360.0);
      final side = single
          ? math.min(width, 220.0)
          : (width - (columns - 1) * 6) / columns;
      final first = pictures.first;
      final aspect = first.height > 0 && first.width > 0
          ? (first.width / first.height).clamp(.75, 2.0)
          : 1.0;
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: SizedBox(
          width: width,
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (
                int i = 0;
                i < (compact ? math.min(3, pictures.length) : pictures.length);
                i++
              )
                Semantics(
                  button: true,
                  label: '查看评论图片 ${i + 1}',
                  child: GestureDetector(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => _Gallery(pictures, i),
                        fullscreenDialog: true,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox(
                        width: side,
                        height: single ? side / aspect : side,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            _Picture(pictures[i].url),
                            if (compact && i == 2 && pictures.length > 3)
                              ColoredBox(
                                color: Colors.black45,
                                child: Center(
                                  child: Text(
                                    '+${pictures.length - 3}',
                                    style: const TextStyle(color: Colors.white),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}

class _Picture extends StatefulWidget {
  const _Picture(this.url, {this.full = false});
  final String url;
  final bool full;
  @override
  State<_Picture> createState() => _PictureState();
}

class _PictureState extends State<_Picture> {
  int retry = 0;
  @override
  Widget build(BuildContext context) {
    final full = widget.full;
    final limit = full ? 4096 : 640;
    final image = ResizeImage(
      NetworkImage(
        widget.url,
        headers: const {'Referer': 'https://www.bilibili.com/'},
      ),
      width: limit,
      height: limit,
      policy: ResizeImagePolicy.fit,
    );
    return ColoredBox(
      color: full
          ? Colors.black
          : Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Image(
        key: ValueKey((widget.url, retry)),
        image: image,
        fit: full ? BoxFit.contain : BoxFit.cover,
        frameBuilder: (_, child, frame, sync) => frame != null || sync
            ? child
            : const Center(
                child: Icon(Icons.image_outlined, color: Colors.grey),
              ),
        errorBuilder: (_, error, trace) => Center(
          child: full
              ? TextButton.icon(
                  onPressed: () async {
                    await image.evict();
                    if (mounted) setState(() => retry++);
                  },
                  icon: const Icon(Icons.refresh),
                  label: const Text('图片加载失败，点击重试'),
                  style: TextButton.styleFrom(foregroundColor: Colors.white),
                )
              : const Icon(Icons.broken_image_outlined, color: Colors.grey),
        ),
      ),
    );
  }
}

class _Gallery extends StatefulWidget {
  const _Gallery(this.pictures, this.start);
  final List<ReplyPicture> pictures;
  final int start;
  @override
  State<_Gallery> createState() => _GalleryState();
}

class _GalleryState extends State<_Gallery> {
  late int index = widget.start;
  late final pages = PageController(initialPage: widget.start);
  bool zoomed = false;
  @override
  void dispose() {
    pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(
      backgroundColor: Colors.black,
      foregroundColor: Colors.white,
      leading: const CloseButton(),
      centerTitle: true,
      title: Text('${index + 1} / ${widget.pictures.length}'),
    ),
    body: SafeArea(
      child: PageView.builder(
        controller: pages,
        itemCount: widget.pictures.length,
        physics: zoomed ? const NeverScrollableScrollPhysics() : null,
        onPageChanged: (i) => setState(() => index = i),
        itemBuilder: (_, i) => _ZoomPicture(widget.pictures[i].url, (value) {
          if (i == index && value != zoomed) setState(() => zoomed = value);
        }),
      ),
    ),
  );
}

class _ZoomPicture extends StatefulWidget {
  const _ZoomPicture(this.url, this.onZoom);
  final String url;
  final ValueChanged<bool> onZoom;
  @override
  State<_ZoomPicture> createState() => _ZoomPictureState();
}

class _ZoomPictureState extends State<_ZoomPicture> {
  final transform = TransformationController();
  Offset point = Offset.zero;
  bool get zoomed => transform.value.getMaxScaleOnAxis() > 1.01;
  @override
  void dispose() {
    transform.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    onDoubleTapDown: (details) => point = details.localPosition,
    onDoubleTap: () {
      transform.value = zoomed
          ? Matrix4.identity()
          : (Matrix4.identity()
              ..translateByDouble(-point.dx, -point.dy, 0, 1)
              ..scaleByDouble(2, 2, 1, 1));
      widget.onZoom(zoomed);
    },
    child: InteractiveViewer(
      transformationController: transform,
      maxScale: 6,
      onInteractionEnd: (_) => widget.onZoom(zoomed),
      child: SizedBox.expand(child: _Picture(widget.url, full: true)),
    ),
  );
}
