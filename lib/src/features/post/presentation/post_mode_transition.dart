import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../../core/ui/freight/freight_scene.dart';
import 'post_mode_labels.dart';

/// Only explicit mode switches play the scene. Back, deep links and navigation
/// within POST keep their normal route transitions.
abstract final class PostModeTransition {
  static void toPost(BuildContext context) =>
      _play(context, toPost: true, restorePrevious: false);

  static void toCargo(BuildContext context, {bool restorePrevious = false}) =>
      _play(context, toPost: false, restorePrevious: restorePrevious);

  // A second tap can arrive even before the first overlay frame is built.
  static final _active = Expando<OverlayEntry>();

  static void _play(
    BuildContext context, {
    required bool toPost,
    required bool restorePrevious,
  }) {
    final overlay = Overlay.of(context, rootOverlay: true);
    if (_active[overlay] != null) return;

    final router = GoRouter.of(context);
    void navigate() {
      if (toPost) {
        router.push<void>('/post');
      } else if (restorePrevious && router.canPop()) {
        router.pop();
      } else {
        router.go('/');
      }
    }

    if (MediaQuery.disableAnimationsOf(context)) {
      navigate();
      return;
    }

    final origin = ModalRoute.of(context);
    final location = router.routerDelegate.currentConfiguration;
    final title = (toPost ? postModeName : cargoModeName(context))
        .toUpperCase();
    void finish() {
      final entry = _active[overlay];
      if (entry == null) return;
      _active[overlay] = null;
      entry.remove();
      entry.dispose();
    }

    final entry = OverlayEntry(
      builder: (_) => _ModeJourney(
        toPost: toPost,
        title: title,
        onCovered: () {
          // Back or an external redirect may have already changed the route.
          if (!context.mounted ||
              origin?.isCurrent == false ||
              router.routerDelegate.currentConfiguration != location) {
            finish();
            return;
          }
          navigate();
        },
        onFinished: finish,
      ),
    );
    _active[overlay] = entry;
    overlay.insert(entry);
  }
}

class _ModeJourney extends StatefulWidget {
  const _ModeJourney({
    required this.toPost,
    required this.title,
    required this.onCovered,
    required this.onFinished,
  });

  final bool toPost;
  final String title;
  final VoidCallback onCovered;
  final VoidCallback onFinished;

  @override
  State<_ModeJourney> createState() => _ModeJourneyState();
}

class _ModeJourneyState extends State<_ModeJourney>
    with SingleTickerProviderStateMixin {
  late final AnimationController _progress;
  late final FreightScene _scene;
  bool _covered = false;

  @override
  void initState() {
    super.initState();
    _progress = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _scene = FreightScene(
      progress: _progress,
      toPost: widget.toPost,
      title: widget.title,
    );
    _progress.addListener(_advance);
    _progress.forward();
  }

  void _advance() {
    if (!_covered && _progress.value >= FreightScene.coveredAt) {
      _covered = true;
      widget.onCovered();
    }
    if (_progress.isCompleted) widget.onFinished();
  }

  @override
  void dispose() {
    _progress.dispose();
    _scene.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Positioned.fill(
    child: RepaintBoundary(
      key: const ValueKey('post.mode.transition'),
      child: Stack(
        fit: StackFit.expand,
        children: [
          const ModalBarrier(dismissible: false),
          Semantics(
            label: widget.title,
            child: CustomPaint(painter: _scene, willChange: true),
          ),
        ],
      ),
    ),
  );
}
