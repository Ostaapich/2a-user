import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:twoalogisticcabineuser/src/core/utils/locale_text.dart';
import 'warehouse_viewport.dart';

const _assets = 'assets/korobysh';
const _viewType = 'com.twoalogistic.user/korobysh';
bool get _supported => Platform.isAndroid || Platform.isIOS;

Widget surface(
  String model,
  String data,
  Widget still, {
  ValueChanged<String>? onEvent,
  WarehouseCamera? camera,
}) {
  if (!_supported) return still;
  return _Surface(
    key: ValueKey(model),
    model: model,
    data: data,
    still: still,
    onEvent: onEvent,
    camera: camera,
  );
}

Future<bool> openViewer(BuildContext context, Uri link) async {
  final query = link.queryParameters;
  final model = query['model'] == 'dragon' ? 'dragon' : 'warehouse';
  final options = Uri(
    queryParameters: {
      'model': model,
      'lang': isZh(context) ? 'zh' : 'ru',
      for (final key in ['wear', 'gear', 'design'])
        if (query[key] case final String value
            when RegExp(r'^\d{1,2}(,\d{1,2})*$').hasMatch(value))
          key: value,
    },
  );
  await Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        backgroundColor: const Color(0xffe5f1eb),
        body: SafeArea(
          child: _Surface(
            model: model,
            query: options.query,
            still: Image.asset('$_assets/$model.png', fit: BoxFit.contain),
          ),
        ),
      ),
    ),
  );
  return true;
}

// Encode the multi-megabyte, self-contained scene outside the UI isolate.
typedef _Page = ({
  String model,
  String? query,
  String html,
  Map<String, Uint8List> models,
});

String _embedModels(_Page page) {
  const marker = '/*KOROBYSH_BOOT*/';
  if (!page.html.contains(marker)) throw const FormatException();
  final bytes = page.models.map(
    (id, model) => MapEntry(id, base64Encode(model)),
  );
  return page.html.replaceFirst(
    marker,
    'window.korobyshModel=${jsonEncode(page.model)};'
    'window.korobyshQuery=${jsonEncode(page.query)};'
    'window.korobyshBytes=${jsonEncode(bytes)};',
  );
}

class _Surface extends StatefulWidget {
  const _Surface({
    super.key,
    required this.model,
    required this.still,
    this.data,
    this.query,
    this.onEvent,
    this.camera,
  });

  final String model;
  final String? data, query;
  final Widget still;
  final ValueChanged<String>? onEvent;
  final WarehouseCamera? camera;
  bool get viewer => query != null;

  @override
  State<_Surface> createState() => _SurfaceState();
}

class _SurfaceState extends State<_Surface> {
  static final _viewerGestures = <Factory<OneSequenceGestureRecognizer>>{
    Factory<EagerGestureRecognizer>(EagerGestureRecognizer.new),
  };

  MethodChannel? _channel;
  Timer? _timeout;
  bool _ready = false;
  bool _failed = !_supported;
  int _attempt = 0;

  // An open WebView keeps its own copy of the embedded scene across hot reload.
  @override
  void reassemble() {
    super.reassemble();
    final channel = _channel;
    if (channel == null || (!_ready && !_failed)) return;
    _failed = false;
    rootBundle.evict('$_assets/${widget.viewer ? 'viewer' : 'stage'}.html');
    _ready = false;
    _timeout?.cancel();
    _timeout = Timer(const Duration(seconds: 20), _unavailable);
    unawaited(_load(channel));
  }

  @override
  void initState() {
    super.initState();
    if (_supported) {
      _timeout = Timer(const Duration(seconds: 20), _unavailable);
    }
  }

  void _created(int id) {
    if (!mounted) return;
    _channel?.setMethodCallHandler(null);
    final channel = _channel = MethodChannel('$_viewType/$id');
    channel.setMethodCallHandler((call) async {
      if (!mounted || _channel != channel || call.method != 'event') return;
      if (call.arguments case final String message) _event(message);
    });
    unawaited(_load(channel));
  }

  Future<void> _load(MethodChannel channel) async {
    try {
      final page = widget.viewer ? 'viewer' : 'stage';
      final ids = widget.viewer ? ['warehouse', 'dragon'] : [widget.model];
      final models = <String, Uint8List>{};
      for (final id in ids) {
        final bytes = await rootBundle.load('$_assets/$id.glb');
        if (!mounted || _channel != channel) return;
        models[id] = bytes.buffer.asUint8List(
          bytes.offsetInBytes,
          bytes.lengthInBytes,
        );
      }
      final html = await rootBundle.loadString('$_assets/$page.html');
      if (!mounted || _channel != channel) return;
      final content = await compute(_embedModels, (
        model: widget.model,
        query: widget.query,
        html: html,
        models: models,
      ));
      if (!mounted || _channel != channel) return;
      await channel.invokeMethod<void>('load', content);
    } on Object {
      // Missing assets throw FlutterError, and the native view can disappear.
      if (_channel == channel) _unavailable();
    }
  }

  void _event(String message) {
    switch (message) {
      case 'stage-ready':
        _timeout?.cancel();
        setState(() {
          _ready = true;
          _failed = false;
        });
        unawaited(_sync());
      case 'stage-unavailable':
        _unavailable();
      case 'close':
        if (widget.viewer && ModalRoute.of(context)?.isCurrent == true) {
          Navigator.of(context).pop();
        }
      default:
        if (_ready && !widget.viewer && message.startsWith('hit:')) {
          widget.onEvent?.call(message);
        }
    }
  }

  void _unavailable() {
    if (!mounted || _failed) return;
    _timeout?.cancel();
    setState(() {
      _ready = false;
      _failed = true;
    });
    widget.onEvent?.call('stage-unavailable');
    // The WebView process can be reclaimed or its platform channel lost.
    // Recreate it once, leaving the preview in place on persistent failure.
    if (_attempt == 0) {
      _timeout = Timer(const Duration(milliseconds: 800), () {
        if (!mounted || !_failed) return;
        _channel?.setMethodCallHandler(null);
        _channel = null;
        setState(() {
          _attempt++;
          _failed = false;
        });
        _timeout = Timer(const Duration(seconds: 20), _unavailable);
      });
    }
  }

  Future<void> _sync([String? viewport]) async {
    final data = viewport ?? widget.data;
    final channel = _channel;
    if (!_ready || data == null || channel == null) return;
    try {
      await channel.invokeMethod<void>('state', data);
    } on Exception {
      if (_channel == channel) _unavailable();
    }
  }

  @override
  void didUpdateWidget(_Surface oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.data != widget.data) unawaited(_sync());
  }

  @override
  void dispose() {
    _timeout?.cancel();
    _channel?.setMethodCallHandler(null);
    _channel = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final gestures = widget.viewer ? _viewerGestures : null;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (_supported)
          IgnorePointer(
            key: ValueKey(_attempt),
            ignoring: !widget.viewer || !_ready,
            child: Opacity(
              // UIKit treats near-zero alpha as hidden. WKWebView then reports
              // a zero-width viewport and cannot draw the first frame. The
              // still above the view covers it until stage-ready arrives.
              opacity: Platform.isIOS || _ready ? 1 : .001,
              child: Platform.isAndroid
                  ? AndroidView(
                      viewType: _viewType,
                      onPlatformViewCreated: _created,
                      gestureRecognizers: gestures,
                    )
                  : UiKitView(
                      viewType: _viewType,
                      onPlatformViewCreated: _created,
                      gestureRecognizers: gestures,
                    ),
            ),
          ),
        if (!_ready) widget.still,
        if (_ready && widget.camera != null)
          WarehouseCameraLink(camera: widget.camera!, send: _sync),
        if (widget.viewer && !_ready)
          Align(
            alignment: Alignment.topLeft,
            child: Row(
              children: [
                const BackButton(color: Color(0xff163d35)),
                if (_failed)
                  Expanded(
                    child: Text(
                      tr(
                        context,
                        ru: '3D недоступно. Показано изображение.',
                        zh: '三维视图暂不可用，已显示图片。',
                      ),
                      style: const TextStyle(color: Color(0xff163d35)),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
