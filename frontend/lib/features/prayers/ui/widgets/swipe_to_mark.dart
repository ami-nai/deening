import 'package:flutter/material.dart';

/// Wraps a prayer screen's icon (sun/moon) so it can be dragged horizontally.
/// The icon follows the finger; releasing past a rightward threshold fires
/// [onMark]. Otherwise it springs back to center. When [marked], dragging is
/// off and a check badge sits on the icon. When not [enabled], it stays put.
class SwipeToMark extends StatefulWidget {
  final Widget icon;
  final Future<void> Function() onMark;
  final bool marked;
  final bool enabled;

  const SwipeToMark({
    super.key,
    required this.icon,
    required this.onMark,
    this.marked = false,
    this.enabled = true,
  });

  @override
  State<SwipeToMark> createState() => _SwipeToMarkState();
}

class _SwipeToMarkState extends State<SwipeToMark>
    with SingleTickerProviderStateMixin {
  static const double _maxDrag = 160;
  static const double _threshold = 100;

  late final AnimationController _controller;

  bool _busy = false;
  bool _held = false;
  double _dragDx = 0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
    )..addListener(() {
        if (mounted) setState(() {});
      });
  }

  @override
  void didUpdateWidget(SwipeToMark oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The mark landed: bring the icon home so the check badge sits on it.
    if (!oldWidget.marked && widget.marked) {
      _held = false;
      _animateBack();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _locked => _busy || widget.marked || !widget.enabled;

  void _onDragUpdate(DragUpdateDetails details) {
    if (_locked) return;
    _controller.stop();
    _dragDx = (_dragDx + (details.primaryDelta ?? 0)).clamp(0.0, _maxDrag);
    _controller.value = _dragDx / _maxDrag;
  }

  Future<void> _onDragEnd(DragEndDetails details) async {
    if (_locked) {
      if (!_busy) _animateBack();
      return;
    }

    final velocity = details.primaryVelocity ?? 0;
    if (velocity >= 350 || _dragDx >= _threshold) {
      _held = true;
      setState(() => _busy = true);
      try {
        await widget.onMark();
      } finally {
        if (mounted) {
          setState(() {
            _busy = false;
            _held = false;
          });
          _animateBack();
        }
      }
    } else {
      _animateBack();
    }
  }

  void _animateBack() {
    _dragDx = 0;
    _controller.animateTo(0, curve: Curves.easeOutBack);
  }

  @override
  Widget build(BuildContext context) {
    final dx = _held ? _maxDrag : _controller.value * _maxDrag;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragUpdate: _onDragUpdate,
      onHorizontalDragEnd: _onDragEnd,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Transform.translate(
            offset: Offset(dx, 0),
            child: widget.icon,
          ),
          if (_busy && !widget.marked) const CircularProgressIndicator(),
          if (widget.marked)
            Positioned(
              right: 0,
              bottom: 0,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 420),
                curve: Curves.easeOutBack,
                builder: (context, scale, child) =>
                    Transform.scale(scale: scale, child: child),
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(color: Color(0x33000000), blurRadius: 12),
                    ],
                  ),
                  child: const Icon(Icons.check_rounded,
                      color: Color(0xFF2E9E6A), size: 28),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
