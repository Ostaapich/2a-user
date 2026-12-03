import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// Brief paint feedback around an existing touch target, without handling taps.
class BubblePressFeedback extends StatefulWidget {
  const BubblePressFeedback({
    super.key,
    required this.child,
    this.enabled = true,
  });

  final Widget child;
  final bool enabled;

  @override
  State<BubblePressFeedback> createState() => _BubblePressFeedbackState();
}

class _BubblePressFeedbackState extends State<BubblePressFeedback> {
  bool _motionAllowed = false;
  int? _pointer;
  Offset _origin = Offset.zero;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _motionAllowed =
        TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context);
    if (!_motionAllowed) _pointer = null;
  }

  @override
  void didUpdateWidget(BubblePressFeedback oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled) _pointer = null;
  }

  void _press(PointerDownEvent event) {
    if (_pointer != null || (event.buttons & kPrimaryButton) == 0) return;
    setState(() {
      _pointer = event.pointer;
      _origin = event.position;
    });
  }

  void _move(PointerMoveEvent event) {
    if (event.pointer == _pointer &&
        (event.position - _origin).distanceSquared > kTouchSlop * kTouchSlop) {
      _release(event);
    }
  }

  void _release(PointerEvent event) {
    if (_pointer != event.pointer) return;
    setState(() => _pointer = null);
  }

  @override
  Widget build(BuildContext context) {
    final animated = widget.enabled && _motionAllowed;
    final pressed = animated && _pointer != null;
    return Listener(
      onPointerDown: animated ? _press : null,
      onPointerMove: animated ? _move : null,
      onPointerUp: animated ? _release : null,
      onPointerCancel: animated ? _release : null,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 1, end: pressed ? .975 : 1),
        duration: !animated
            ? Duration.zero
            : Duration(milliseconds: pressed ? 80 : 150),
        curve: Curves.easeOutCubic,
        builder: (context, scale, child) => Transform.scale(
          scale: scale,
          transformHitTests: false,
          child: child,
        ),
        child: widget.child,
      ),
    );
  }
}
