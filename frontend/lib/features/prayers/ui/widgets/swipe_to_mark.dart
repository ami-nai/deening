import 'package:flutter/material.dart';

/// Wraps a prayer screen's icon (sun/moon) so it can be dragged horizontally.
/// The icon follows the finger; releasing past a rightward threshold fires
/// [onMark]. Otherwise it springs back to center.
class SwipeToMark extends StatefulWidget {
  final Widget icon;
  final Future<void> Function() onMark;

  const SwipeToMark({super.key, required this.icon, required this.onMark});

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
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDragUpdate(DragUpdateDetails details) {
    if (_busy) return;
    _controller.stop();
    _dragDx = (_dragDx + (details.primaryDelta ?? 0)).clamp(0.0, _maxDrag);
    _controller.value = _dragDx / _maxDrag;
  }

  Future<void> _onDragEnd(DragEndDetails details) async {
    if (_busy) return;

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
          if (_busy) const CircularProgressIndicator(),
        ],
      ),
    );
  }
}