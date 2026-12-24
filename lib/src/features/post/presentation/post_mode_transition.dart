import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../../core/ui/freight/freight_scene.dart';
import '../../../core/utils/locale_text.dart';
import 'post_mode_labels.dart';

enum _Mode { post, cargo, shop }

/// Only explicit mode switches play the scene. Back, deep links and navigation
/// within POST keep their normal route transitions.
abstract final class PostModeTransition {
  static void toPost(BuildContext context) =>
      _play(context, _Mode.post, () => context.push<void>('/post'));

  static void toCargo(BuildContext context, {bool restorePrevious = false}) {
    final router = GoRouter.of(context);
    _play(context, _Mode.cargo, () {
      if (restorePrevious && router.canPop()) {
        router.pop();
      } else {
        router.go('/');
      }
    });
  }

  static bool inShop(BuildContext context) {
    final path = GoRouter.maybeOf(context)?.state.uri.path;
    return path == '/shop' || (path?.startsWith('/shop/') ?? false);
  }

  // Mobile entries push the store and the sidebar replaces the route.
  // Keep each caller's history and delivery context intact.
  static void toShop(BuildContext context, VoidCallback open) {
    if (inShop(context)) {
      open();
      return;
    }
    _play(context, _Mode.shop, open);
  }

  // Exit the entire store stack, including product and cart pages.
  static void fromShop(BuildContext context, {required bool post}) {
    final router = GoRouter.of(context);
    _play(context, post ? _Mode.post : _Mode.cargo, () {
      router.go(post ? '/post' : '/');
    });
  }

  // A second tap can arrive even before the first overlay frame is built.
  static final _active = Expando<OverlayEntry>();

  static void _play(BuildContext context, _Mode mode, VoidCallback navigate) {
    final overlay = Overlay.of(context, rootOverlay: true);
    if (_active[overlay] != null) return;

    if (MediaQuery.disableAnimationsOf(context)) {
      navigate();
      return;
    }

    final origin = ModalRoute.of(context);
    final delegate = GoRouter.maybeOf(context)?.routerDelegate;
    final location = delegate?.currentConfiguration;
    final title = switch (mode) {
      _Mode.post => postModeName,
      _Mode.cargo => cargoModeName(context),
      _Mode.shop => tr(context, ru: 'Магазин', zh: '商城'),
    };
    late final OverlayEntry entry;
    void finish() {
      if (_active[overlay] != entry) return;
      _active[overlay] = null;
      entry.remove();
      entry.dispose();
    }

    entry = OverlayEntry(
      builder: (_) => _ModeJourney(
        mode: mode,
        shopNavigation: mode == _Mode.shop ? delegate : null,
        title: title.toUpperCase(),
        onCovered: () {
          // Back or an external redirect may have already changed the route.
          if (!context.mounted ||
              origin?.isCurrent == false ||
              delegate?.currentConfiguration != location) {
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
    required this.mode,
    required this.shopNavigation,
    required this.title,
    required this.onCovered,
    required this.onFinished,
  });

  final _Mode mode;
  final GoRouterDelegate? shopNavigation;
  final String title;
  final VoidCallback onCovered;
  final VoidCallback onFinished;

  @override
  State<_ModeJourney> createState() => _ModeJourneyState();
}

class _ModeJourneyState extends State<_ModeJourney>
    with SingleTickerProviderStateMixin {
  late final AnimationController _progress;
  late final JourneyScene _scene;
  bool _covered = false;

  @override
  void initState() {
    super.initState();
    _progress = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: widget.mode == _Mode.shop ? 1280 : 1400),
    );
    _scene = widget.mode == _Mode.shop
        ? ShopScene(progress: _progress, title: widget.title)
        : FreightScene(
            progress: _progress,
            toPost: widget.mode == _Mode.post,
            title: widget.title,
          );
    _progress.addListener(_advance);
    widget.shopNavigation?.addListener(_onShopNavigation);
    _progress.forward();
  }

  // A quick back gesture can pop the store before the reveal finishes.
  // Release the barrier immediately so the previous screen responds to taps.
  void _onShopNavigation() {
    if (!_covered) return;
    final delegate = widget.shopNavigation!;
    if (delegate.currentConfiguration.isNotEmpty) {
      final uri = delegate.state.uri;
      if (uri.path == '/shop') {
        return;
      }
    }
    widget.onFinished();
  }

  void _advance() {
    if (!_covered && _progress.value >= JourneyScene.coveredAt) {
      _covered = true;
      widget.onCovered();
    }
    if (_progress.isCompleted) widget.onFinished();
  }

  @override
  void dispose() {
    widget.shopNavigation?.removeListener(_onShopNavigation);
    _progress.dispose();
    _scene.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Positioned.fill(
    child: RepaintBoundary(
      key: widget.mode == _Mode.shop
          ? const ValueKey('shop.mode.transition')
          : const ValueKey('post.mode.transition'),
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
