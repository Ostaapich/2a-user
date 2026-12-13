import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:twoalogistic_shared/report_video_quality.dart';

import '../../../core/media/authenticated_video.dart';
import '../../../core/utils/locale_text.dart';
import 'photo_design.dart';
import '../../../core/ui/media_loading_indicator.dart';
import 'report_video_controls.dart';

typedef ReportVideoControllerFactory =
    Future<VideoPlayerController> Function(BuildContext context, String url);

Future<VideoPlayerController> _createReportVideoController(
  BuildContext context,
  String url,
) =>
    createAuthenticatedVideoController(context, url, progressivePlayback: true);

/// Only the visible gallery page may open a stream or own a playing decoder.
class PhotoReportVideoPlayer extends StatefulWidget {
  const PhotoReportVideoPlayer({
    super.key,
    required this.url,
    required this.active,
    this.controllerFactory = _createReportVideoController,
    this.reportLayout = false,
    this.expanded = false,
    this.onToggleFullscreen,
  });

  final String url;
  final bool active;
  final ReportVideoControllerFactory controllerFactory;
  final bool reportLayout;
  final bool expanded;
  final VoidCallback? onToggleFullscreen;

  @override
  State<PhotoReportVideoPlayer> createState() => _PhotoReportVideoPlayerState();
}

class _PhotoReportVideoPlayerState extends State<PhotoReportVideoPlayer> {
  VideoPlayerController? _controller;
  VideoPlayerController? _opening;
  Future<void>? _closingWebPlayer;
  int _generation = 0;
  bool _started = false, _failed = false;
  Duration _position = Duration.zero;
  ReportVideoQuality? _quality;
  bool _compact = false;
  bool _originalRequested = false;
  bool? _resume;
  double _volume = 1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _startIfActive();
  }

  @override
  void didUpdateWidget(covariant PhotoReportVideoPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url || !widget.active) {
      _stopWatching();
      _releaseOpening();
      _compact = false;
      _originalRequested = false;
      _resume = null;
      _volume = 1;
      _generation++;
      final old = _controller;
      _position = oldWidget.url == widget.url
          ? old?.value.position ?? _position
          : Duration.zero;
      _controller = null;
      _started = false;
      _failed = false;
      if (old != null) _disposeController(old);
    }
    _startIfActive();
  }

  void _startIfActive() {
    if (!widget.active || _started) return;
    _started = true;
    unawaited(_initialize(++_generation));
  }

  bool _current(int generation) =>
      mounted && widget.active && generation == _generation;

  void _disposeController(VideoPlayerController player) {
    final closing = player.dispose();
    // A late cookie clear must not invalidate the replacement web stream.
    if (kIsWeb) _closingWebPlayer = closing;
    unawaited(closing);
  }

  void _releaseOpening() {
    final pending = _opening;
    _opening = null;
    if (pending != null) _disposeController(pending);
  }

  void _stopWatching() {
    _quality?.cancel();
    _quality = null;
    _controller?.removeListener(_observe);
  }

  void _observe() {
    final value = _controller?.value;
    if (value == null) return;
    _quality?.observe(
      position: value.position,
      playing: value.isPlaying && !value.isCompleted && !value.hasError,
    );
  }

  void _changeQuality(bool compact) {
    final old = _controller;
    if (old == null) return;
    _stopWatching();
    _resume = old.value.isPlaying && !old.value.isCompleted;
    _position = old.value.position;
    _volume = old.value.volume;
    _originalRequested = !compact;
    _compact = compact;
    setState(() => _controller = null);
    _disposeController(old);
    unawaited(_initialize(++_generation));
  }

  Widget _withQualityButton(Widget child) {
    if (!_compact || _controller == null) return child;
    return Stack(
      alignment: Alignment.center,
      children: [
        child,
        Positioned(
          top: 4,
          right: 4,
          child: IconButton.filledTonal(
            onPressed: () => _changeQuality(false),
            tooltip: tr(context, ru: 'Показать оригинал', zh: '查看原视频'),
            icon: const Icon(Icons.hd_outlined),
          ),
        ),
      ],
    );
  }

  Future<void> _initialize(int generation) async {
    VideoPlayerController? pending;
    try {
      final closing = _closingWebPlayer;
      if (closing != null) {
        _closingWebPlayer = null;
        await closing.timeout(const Duration(seconds: 10));
        if (!mounted || !widget.active || generation != _generation) return;
      }
      pending = _compact
          ? await createAuthenticatedVideoController(
              context,
              widget.url,
              progressivePlayback: true,
              compact: true,
            )
          : await widget.controllerFactory(context, widget.url);
      if (!_current(generation)) {
        await pending.dispose();
        return;
      }
      _opening = pending;
      await pending.initialize().timeout(const Duration(seconds: 30));
      if (!_current(generation)) return;
      await pending.setLooping(true);
      if (!_current(generation)) return;
      if (_position > Duration.zero) await pending.seekTo(_position);
      if (!_current(generation)) return;
      if (_volume != 1) {
        await pending.setVolume(_volume);
        if (!_current(generation)) return;
      }
      if (_resume ?? !widget.reportLayout) await pending.play();
      if (!_current(generation)) return;
      _opening = null;
      setState(() => _controller = pending);
      if (!_compact && !_originalRequested) {
        final player = pending;
        _quality = ReportVideoQuality(
          available: () => compactReportVideoAvailable(player),
          switchToCompact: () {
            if (_current(generation)) _changeQuality(true);
          },
        );
        player.addListener(_observe);
        _observe();
      }
    } catch (_) {
      if (!_current(generation)) return;
      _releaseOpening();
      if (_compact) {
        _compact = false;
        _originalRequested = true;
        unawaited(_initialize(++_generation));
        return;
      }
      setState(() {
        _failed = true;
      });
    }
  }

  @override
  void dispose() {
    _stopWatching();
    _generation++;
    _releaseOpening();
    unawaited(_controller?.dispose() ?? Future<void>.value());
    super.dispose();
  }

  Future<void> _togglePlayback(VideoPlayerController controller) async {
    try {
      if (controller.value.isPlaying) {
        await controller.pause();
      } else {
        await controller.play();
      }
    } catch (_) {
      if (!mounted || controller != _controller) return;
      _stopWatching();
      setState(() {
        _controller = null;
        _compact = false;
        _failed = true;
      });
      _disposeController(controller);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (widget.reportLayout) return _reportPlayer(context, controller);
    if (!widget.active) {
      return const Icon(Icons.play_circle_outline, color: Colors.white70);
    }
    if (_failed) {
      return IconButton(
        tooltip: tr(context, ru: 'Повторить загрузку видео', zh: '重试加载视频'),
        icon: const Icon(Icons.refresh_rounded, color: Colors.white),
        onPressed: () => setState(() {
          _failed = false;
          _started = false;
          _startIfActive();
        }),
      );
    }
    if (controller == null) {
      return const MediaLoadingIndicator();
    }
    return ValueListenableBuilder<VideoPlayerValue>(
      valueListenable: controller,
      builder: (context, value, _) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: _withQualityButton(
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _togglePlayback(controller),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    AspectRatio(
                      aspectRatio: value.aspectRatio > 0
                          ? value.aspectRatio
                          : 16 / 9,
                      child: _videoFrame(controller),
                    ),
                    if (value.isBuffering) const MediaLoadingIndicator(),
                    if (!value.isPlaying && !value.isBuffering)
                      const Icon(
                        Icons.play_arrow_rounded,
                        color: Colors.white,
                        size: 44,
                      ),
                  ],
                ),
              ),
            ),
          ),
          ReportVideoControls(controller: controller, active: widget.active),
        ],
      ),
    );
  }

  // The web platform view otherwise consumes taps when the play icon is hidden.
  Widget _videoFrame(VideoPlayerController controller) =>
      IgnorePointer(child: VideoPlayer(controller));

  Widget _reportPlayer(
    BuildContext context,
    VideoPlayerController? controller,
  ) {
    Widget frame;
    if (!widget.active) {
      frame = const PhotoDesignIcon('play', size: 22, color: Colors.white);
    } else if (_failed) {
      frame = IconButton(
        tooltip: tr(context, ru: 'Повторить загрузку видео', zh: '重试加载视频'),
        icon: const Icon(Icons.refresh_rounded, color: Colors.white),
        onPressed: () => setState(() {
          _failed = false;
          _started = false;
          _startIfActive();
        }),
      );
    } else if (controller == null) {
      frame = const MediaLoadingIndicator();
    } else {
      frame = ValueListenableBuilder<VideoPlayerValue>(
        valueListenable: controller,
        builder: (context, value, _) {
          final playLabel = value.isPlaying
              ? tr(context, ru: 'Пауза', zh: '暂停')
              : tr(context, ru: 'Воспроизвести видео', zh: '播放视频');
          return Semantics(
            button: true,
            label: playLabel,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _togglePlayback(controller),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Center(
                    child: AspectRatio(
                      aspectRatio: value.aspectRatio > 0
                          ? value.aspectRatio
                          : 1,
                      child: _videoFrame(controller),
                    ),
                  ),
                  if (value.isBuffering)
                    const Center(child: MediaLoadingIndicator()),
                  if (!value.isPlaying && !value.isBuffering)
                    Center(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: photoOverlayInk.withValues(alpha: .86),
                          shape: BoxShape.circle,
                        ),
                        child: const SizedBox.square(
                          dimension: 56,
                          child: Center(
                            child: PhotoDesignIcon(
                              'play',
                              size: 22,
                              color: Colors.white,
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

    final surface = ColoredBox(
      color: photoOverlayInk,
      child: Center(child: _withQualityButton(frame)),
    );
    return Stack(
      children: [
        Positioned.fill(
          top: widget.expanded ? 0 : 48,
          bottom: widget.expanded ? 52 : 92,
          child: widget.expanded
              ? surface
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: surface,
                      ),
                    ),
                  ),
                ),
        ),
        if (controller != null)
          Positioned(
            bottom: widget.expanded ? 0 : 66,
            left: 0,
            right: 0,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: ReportVideoControls(
                  controller: controller,
                  active: widget.active,
                  compact: true,
                  expanded: widget.expanded,
                  onToggleFullscreen: widget.onToggleFullscreen,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
