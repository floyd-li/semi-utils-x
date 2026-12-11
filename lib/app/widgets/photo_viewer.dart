// 全屏图片查看器（选片缩略图 / 编辑渲染结果共用）：
// PageView 左右滑动 + 单页捏合缩放 + 双击 1x↔2.5x 切换 + 页码/说明。

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

class PhotoViewerPage {
  const PhotoViewerPage({required this.child, this.caption});

  final Widget child; // 建议 Image(fit: BoxFit.contain) / RawImage
  final String? caption;
}

/// 打开全屏查看器（黑色背景；系统返回/右上关闭均可退出）。
Future<void> showPhotoViewer(
  BuildContext context, {
  required List<PhotoViewerPage> pages,
  int initialIndex = 0,
}) {
  return showDialog<void>(
    context: context,
    useSafeArea: true,
    barrierColor: Colors.black,
    builder: (_) => _PhotoViewerDialog(
      pages: pages,
      initialIndex: initialIndex.clamp(0, pages.length - 1),
    ),
  );
}

class _PhotoViewerDialog extends StatefulWidget {
  const _PhotoViewerDialog({required this.pages, required this.initialIndex});

  final List<PhotoViewerPage> pages;
  final int initialIndex;

  @override
  State<_PhotoViewerDialog> createState() => _PhotoViewerDialogState();
}

class _PhotoViewerDialogState extends State<_PhotoViewerDialog> {
  late final PageController _controller;

  var _index = 0;

  @override
  void initState() {
    super.initState();
    _controller = PageController(initialPage: widget.initialIndex);
    _index = widget.initialIndex;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pages = widget.pages;
    final caption = pages[_index].caption;
    return Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: Stack(
        children: [
          PageView.builder(
            controller: _controller,
            itemCount: pages.length,
            onPageChanged: (i) => setState(() => _index = i),
            itemBuilder: (context, i) =>
                _ZoomablePage(child: pages[i].child),
          ),
          // 顶部条：关闭 + 说明 + 页码
          SafeArea(
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.of(context).pop(),
                ),
                Expanded(
                  child: Text(
                    caption ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Colors.white, fontSize: 13),
                  ),
                ),
                if (pages.length > 1)
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: Text(
                      '${_index + 1} / ${pages.length}',
                      style: const TextStyle(
                          color: Colors.white70, fontSize: 13),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 单页：捏合缩放 + 双击 1x↔2.5x。
class _ZoomablePage extends StatefulWidget {
  const _ZoomablePage({required this.child});

  final Widget child;

  @override
  State<_ZoomablePage> createState() => _ZoomablePageState();
}

class _ZoomablePageState extends State<_ZoomablePage>
    with SingleTickerProviderStateMixin {
  final _transformation = TransformationController();
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 180),
  );
  Animation<Matrix4>? _animCurve;
  TapDownDetails? _lastDoubleTapDown;

  @override
  void initState() {
    super.initState();
    _anim.addListener(() {
      final curve = _animCurve;
      if (curve != null) _transformation.value = curve.value;
    });
  }

  @override
  void dispose() {
    _transformation.dispose();
    _anim.dispose();
    super.dispose();
  }

  void _handleDoubleTap() {
    const zoomed = 2.5;
    final controller = _transformation;
    final current = controller.value;
    if (current != Matrix4.identity()) {
      // 已缩放 → 回 1x
      _animCurve = Matrix4Tween(begin: current, end: Matrix4.identity())
          .animate(CurvedAnimation(parent: _anim, curve: Curves.easeOut));
    } else {
      // 1x → 以双击位置为中心放大
      final position =
          _lastDoubleTapDown?.localPosition ?? Offset.zero;
      final end = Matrix4.identity()
        ..translateByDouble(
            -position.dx * (zoomed - 1), -position.dy * (zoomed - 1), 0, 1)
        ..scaleByDouble(zoomed, zoomed, zoomed, 1);
      _animCurve = Matrix4Tween(begin: Matrix4.identity(), end: end)
          .animate(CurvedAnimation(parent: _anim, curve: Curves.easeOut));
    }
    _anim
      ..reset()
      ..forward();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onDoubleTapDown: (d) => _lastDoubleTapDown = d,
      onDoubleTap: _handleDoubleTap,
      child: InteractiveViewer(
        transformationController: _transformation,
        maxScale: 5,
        child: Center(child: widget.child),
      ),
    );
  }
}
