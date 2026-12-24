import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:twoalogisticcabineuser/src/core/utils/locale_text.dart';

import 'warehouse_art.dart';

/// The WebGL camera and Flutter hit targets use the same normalized view.
class WarehouseCamera extends TransformationController {
  WarehouseCamera(this.size);

  Size size;

  // On a small phone the scene gains space once the welcome card closes.
  // Preserve the point under the camera in normalized coordinates.
  void resize(Size next) {
    if (next == size) return;
    final matrix = value.clone();
    if (!size.isEmpty && !next.isEmpty) {
      matrix.storage[12] *= next.width / size.width;
      matrix.storage[13] *= next.height / size.height;
    }
    size = next;
    value = matrix;
  }

  String get message {
    if (size.isEmpty) return '{"viewport":[1,0,0]}';
    final m = value.storage;
    return jsonEncode({
      'viewport': [m[0], m[12] / size.width, m[13] / size.height],
    });
  }

  Widget preview(Widget child) => ClipRect(
    child: ValueListenableBuilder(
      valueListenable: this,
      child: child,
      builder: (_, matrix, still) => Transform(transform: matrix, child: still),
    ),
  );
}

/// Mount only on a ready platform view. A slow WebView receives the latest
/// position once the pending call returns, never a backlog of stale positions.
class WarehouseCameraLink extends StatefulWidget {
  const WarehouseCameraLink({
    super.key,
    required this.camera,
    required this.send,
  });
  final WarehouseCamera camera;
  final Future<void> Function(String) send;

  @override
  State<WarehouseCameraLink> createState() => _CameraLinkState();
}

class _CameraLinkState extends State<WarehouseCameraLink> {
  int? _frame;
  bool _sending = false;
  String? _last;

  @override
  void initState() {
    super.initState();
    widget.camera.addListener(_schedule);
    if (!widget.camera.value.isIdentity()) _schedule();
  }

  @override
  void didUpdateWidget(WarehouseCameraLink oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.camera != widget.camera) {
      oldWidget.camera.removeListener(_schedule);
      widget.camera.addListener(_schedule);
      _schedule();
    }
  }

  void _schedule() {
    if (_sending || _frame != null) return;
    _frame = SchedulerBinding.instance.scheduleFrameCallback((_) {
      _frame = null;
      unawaited(_flush());
    });
  }

  Future<void> _flush() async {
    final payload = widget.camera.message;
    if (_last == payload) return;
    _last = payload;
    _sending = true;
    try {
      await widget.send(payload);
    } finally {
      _sending = false;
      if (mounted && widget.camera.message != payload) _schedule();
    }
  }

  @override
  void dispose() {
    widget.camera.removeListener(_schedule);
    if (_frame case final id?) {
      SchedulerBinding.instance.cancelFrameCallbackWithId(id);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

/// Only the transparent tap layer scales in Flutter. The platform view keeps
/// its native size so WebGL renders detail at the display's actual resolution.
class WarehouseViewport extends StatefulWidget {
  const WarehouseViewport({
    super.key,
    required this.size,
    required this.scene,
    required this.targets,
    required this.owner,
    required this.enabled,
  });
  final Size size;
  final Object owner;
  final bool enabled;
  final Widget Function(WarehouseCamera camera) scene;
  final Widget targets;

  @override
  State<WarehouseViewport> createState() => _ViewportState();
}

class _ViewportState extends State<WarehouseViewport> {
  late WarehouseCamera _camera = WarehouseCamera(widget.size);
  int _reset = 0;

  @override
  void didUpdateWidget(WarehouseViewport oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.owner != oldWidget.owner ||
        widget.enabled != oldWidget.enabled) {
      _camera.dispose();
      _camera = WarehouseCamera(widget.size);
    } else {
      _camera.resize(widget.size);
    }
  }

  @override
  void dispose() {
    _camera.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      widget.scene(_camera),
      if (widget.enabled) ...[
        InteractiveViewer(
          key: ValueKey((_camera, widget.size, _reset)),
          transformationController: _camera,
          minScale: 1,
          maxScale: 3,
          child: widget.targets,
        ),
        Positioned(
          top: 6,
          right: 10,
          child: ValueListenableBuilder(
            valueListenable: _camera,
            builder: (context, matrix, _) => matrix.storage[0] <= 1.001
                ? const SizedBox.shrink()
                : IconButton.filled(
                    key: const ValueKey('warehouse-fit'),
                    tooltip: tr(
                      context,
                      ru: 'Показать весь склад',
                      zh: '查看仓库全景',
                    ),
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0xf7ffffff),
                      foregroundColor: warehouseInk,
                      minimumSize: const Size.square(44),
                    ),
                    onPressed: () {
                      // Recreate just the gesture layer to stop an active fling.
                      _camera.value = Matrix4.identity();
                      setState(() => _reset++);
                    },
                    icon: const Icon(Icons.fit_screen_rounded),
                  ),
          ),
        ),
      ] else
        widget.targets,
    ],
  );
}
