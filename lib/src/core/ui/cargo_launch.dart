import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../app/theme/web_cjk_font.dart';
import '../utils/locale_text.dart';
import 'freight/freight_scene.dart';

/// One shot spans storage, the authentication route and the first client code.
/// The app keeps its slot, its Navigator and its focus throughout the reveal.
class CargoLaunch extends StatefulWidget {
  const CargoLaunch({super.key, required this.child, this.skip = false});

  final Widget child;
  final bool skip;

  static void dismissAfterFrame(BuildContext context) {
    final launch = context.findAncestorStateOfType<_CargoLaunchState>();
    if (launch == null || launch._finished) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (launch.mounted) launch._finish();
    });
  }

  @override
  State<CargoLaunch> createState() => _CargoLaunchState();
}

class _CargoLaunchState extends State<CargoLaunch> {
  final _waiting = <_CargoLaunchPendingState>{};
  late bool _finished = widget.skip;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) _finished = true;
  }

  @override
  void didUpdateWidget(CargoLaunch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.skip) _finished = true;
  }

  void _finish() {
    if (!_finished) setState(() => _finished = true);
  }

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.center,
    fit: StackFit.expand,
    children: [
      widget.child,
      if (!_finished)
        _LaunchLayer(
          loadingLabel: () => _waiting.lastOrNull?.label,
          onFinish: _finish,
        ),
    ],
  );
}

/// Only full-page startup placeholders participate. Register synchronously,
/// then sample on frame ticks, so replacing one placeholder with another in
/// the same frame doesn't expose either of them or restart the crane.
class CargoLaunchPending extends StatefulWidget {
  const CargoLaunchPending({super.key, required this.child});
  final Widget child;

  @override
  State<CargoLaunchPending> createState() => _CargoLaunchPendingState();
}

class _CargoLaunchPendingState extends State<CargoLaunchPending> {
  _CargoLaunchState? _launch;
  late String label;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    label = cargoLoadingLabel(context);
    _launch = context.findAncestorStateOfType<_CargoLaunchState>();
    _launch?._waiting.add(this);
  }

  @override
  void dispose() {
    _launch?._waiting.remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

String cargoLoadingLabel(BuildContext context) =>
    tr(context, ru: 'Загрузка кабинета…', zh: '正在加载个人中心…');

class _LaunchLayer extends StatefulWidget {
  const _LaunchLayer({required this.loadingLabel, required this.onFinish});

  final String? Function() loadingLabel;
  final VoidCallback onFinish;

  @override
  State<_LaunchLayer> createState() => _LaunchLayerState();
}

class _LaunchLayerState extends State<_LaunchLayer>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const _duration = 900.0;
  static const _cruiseAt = FreightLaunch.reveal * _duration;
  static const _exitDuration = 180.0;
  final _frame = ValueNotifier<FreightFrame>(const FreightFrame());
  late final FreightLaunch _scene = FreightLaunch(_frame);
  late final Ticker _ticker;
  bool _landed = false;
  bool _cruising = false;
  double? _readyAt;
  String? _label;
  bool _hideStatus = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _label = widget.loadingLabel();
    _ticker = createTicker(_advance)..start();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      _finish();
    }
  }

  void _advance(Duration elapsed) {
    final ms = elapsed.inMicroseconds / 1000;
    final loading = widget.loadingLabel();
    if (loading != null && loading != _label) setState(() => _label = loading);

    // A quick start uses the original 900 ms shot. On a slow start the road
    // keeps moving; once ready only a short wipe remains, never another intro.
    if (ms >= _cruiseAt && _readyAt == null) {
      if (loading == null) {
        _readyAt = ms;
      } else {
        _cruising = true;
      }
    }
    final extra = _cruising ? (_readyAt ?? ms) - _cruiseAt : 0.0;
    final t = _cruising
        ? FreightLaunch.reveal +
              (1 - FreightLaunch.reveal) *
                  (ms - (_readyAt ?? ms)) /
                  _exitDuration
        : ms / _duration;
    if (t >= 1) {
      _finish();
      return;
    }
    if (!_landed && t >= FreightLaunch.contact) {
      _landed = true;
      if (t < FreightLaunch.contact + .12 &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed &&
          !kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.iOS ||
              defaultTargetPlatform == TargetPlatform.android)) {
        unawaited(_impact());
      }
    }
    if (t > FreightLaunch.reveal && !_hideStatus && _label != null) {
      setState(() => _hideStatus = true);
    }
    _frame.value = FreightFrame(progress: t, cruise: extra / _duration);
  }

  Future<void> _impact() async {
    try {
      await HapticFeedback.lightImpact();
    } on PlatformException {
      // Haptics are optional and must not affect startup.
    } on MissingPluginException {
      // The host has no haptic implementation.
    }
  }

  void _finish() {
    _ticker.stop();
    widget.onFinish();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    key: const ValueKey('cargo.launch.scene'),
    onPointerDown: (_) => _finish(),
    child: RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        alignment: Alignment.center,
        children: [
          CustomPaint(painter: _scene, willChange: true),
          if (_label case final label?)
            AnimatedOpacity(
              opacity: _hideStatus ? 0 : 1,
              duration: const Duration(milliseconds: 80),
              child: CargoLoadingStatus(label: label, frame: _frame),
            ),
        ],
      ),
    ),
  );
}

/// The same caption and indeterminate stripe appear before Flutter on the web.
/// In reduced motion and after skipping, a still illustration keeps the status
/// readable until the actual destination replaces it.
class CargoLoadingStatus extends StatelessWidget {
  const CargoLoadingStatus({
    super.key,
    required this.label,
    required this.frame,
  });

  final String label;
  final ValueListenable<FreightFrame> frame;

  @override
  Widget build(BuildContext context) {
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    return IgnorePointer(
      child: ExcludeSemantics(
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x00070d19), Color(0xff070d19)],
              stops: [.8, .9],
            ),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final bottom = (constraints.maxHeight * .1 - 23).clamp(
                safeBottom < 17 ? 17.0 : safeBottom,
                double.infinity,
              );
              return Padding(
                padding: EdgeInsets.fromLTRB(12, 0, 12, bottom),
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          label,
                          textDirection: TextDirection.ltr,
                          style: const TextStyle(
                            inherit: false,
                            fontFamily: 'Gilroy',
                            fontFamilyFallback: webCjkFallback,
                            fontSize: 14,
                            height: 1.43,
                            fontWeight: FontWeight.w500,
                            color: Color(0xffffffff),
                          ),
                        ),
                        const SizedBox(height: 10),
                        CustomPaint(
                          size: const Size(132, 3),
                          painter: _LoadingStripe(frame),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _LoadingStripe extends CustomPainter {
  _LoadingStripe(this.frame) : super(repaint: frame);
  final ValueListenable<FreightFrame> frame;

  @override
  void paint(Canvas canvas, Size size) {
    final track = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(2),
    );
    final segment = size.width / 3;
    final elapsed = frame.value.progress + frame.value.cruise;
    final position = frame is AlwaysStoppedAnimation<FreightFrame>
        ? .5
        : Curves.easeInOut.transform(elapsed * .75 % 1);
    canvas.save();
    canvas.clipRRect(track);
    canvas.drawColor(const Color(0x40ffffff), BlendMode.srcOver);
    canvas.drawRRect(
      RRect.fromLTRBR(
        -segment,
        0,
        0,
        size.height,
        const Radius.circular(2),
      ).shift(Offset(4 * segment * position, 0)),
      Paint()..color = const Color(0xffffb944),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LoadingStripe oldDelegate) => frame != oldDelegate.frame;
}
