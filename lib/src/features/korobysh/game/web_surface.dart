import 'dart:async';
import 'dart:js_interop';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:twoalogisticcabineuser/src/core/utils/locale_text.dart';
import 'warehouse_viewport.dart';

@JS('Object.is')
external bool _same(JSObject? a, JSObject? b);

@JS('window')
external _Window get _window;

@JS('document.baseURI')
external String get _baseUri;

extension type _Window(JSObject _) implements JSObject {
  external void addEventListener(String name, JSFunction callback);
  external void removeEventListener(String name, JSFunction callback);
  external void postMessage(String data, String origin);
}

extension type _Message(JSObject _) implements JSObject {
  external String get origin;
  external JSObject? get source;
  external JSAny? get data;
}

extension type _Frame(JSObject _) implements JSObject {
  external _Window? get contentWindow;
  external void setAttribute(String key, String value);
}

// Resolve against Flutter's <base href>, including subdirectory deployments.
// Never carry over an account URL, route query, or cross-origin host.
Uri _asset(String page, Map<String, String> parameters) {
  final path = Uri.parse(
    _baseUri,
  ).resolve('assets/assets/korobysh/$page.html').path;
  return Uri.parse(
    Uri.base.origin,
  ).replace(path: path, queryParameters: parameters);
}

Widget surface(
  String model,
  String data,
  Widget still, {
  ValueChanged<String>? onEvent,
  WarehouseCamera? camera,
}) => _Surface(
  key: ValueKey(model),
  page: _asset('stage', {'model': model}),
  data: data,
  still: still,
  onEvent: onEvent,
  camera: camera,
);

Future<bool> openViewer(BuildContext context, Uri link) async {
  final query = link.queryParameters;
  final model = query['model'] == 'dragon' ? 'dragon' : 'warehouse';
  final page = _asset('viewer', {
    'model': model,
    'lang': isZh(context) ? 'zh' : 'ru',
    for (final key in ['wear', 'gear', 'design'])
      if (query[key] case final String value
          when RegExp(r'^\d{1,2}(,\d{1,2})*$').hasMatch(value))
        key: value,
  });
  await Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (viewerContext) => Scaffold(
        backgroundColor: const Color(0xffe5f1eb),
        body: SafeArea(
          child: Focus(
            autofocus: true,
            onKeyEvent: (node, event) {
              if (event is KeyDownEvent &&
                  event.logicalKey == LogicalKeyboardKey.escape) {
                unawaited(Navigator.of(viewerContext).maybePop());
                return KeyEventResult.handled;
              }
              return KeyEventResult.ignored;
            },
            child: _Surface(
              page: page,
              still: Image.asset(
                'assets/korobysh/$model.png',
                fit: BoxFit.contain,
              ),
            ),
          ),
        ),
      ),
    ),
  );
  return true;
}

class _Surface extends StatefulWidget {
  const _Surface({
    super.key,
    required this.page,
    required this.still,
    this.data,
    this.onEvent,
    this.camera,
  });

  final Uri page;
  final String? data;
  final Widget still;
  final ValueChanged<String>? onEvent;
  final WarehouseCamera? camera;
  bool get viewer => data == null;

  @override
  State<_Surface> createState() => _SurfaceState();
}

class _SurfaceState extends State<_Surface> {
  _Frame? frame;
  bool ready = false;
  bool failed = false;
  Timer? timeout;
  late final JSFunction listener = _message.toJS;

  @override
  void initState() {
    super.initState();
    _window.addEventListener('message', listener);
    timeout = Timer(const Duration(seconds: 20), _unavailable);
  }

  void _unavailable() {
    if (!mounted) return;
    timeout?.cancel();
    if (widget.viewer) _setInteractive(false);
    setState(() {
      ready = false;
      failed = true;
    });
    widget.onEvent?.call('stage-unavailable');
  }

  // A platform view can intercept DOM taps even below a Flutter overlay.
  // Keep Back usable while loading and after a failed frame.
  void _setInteractive(bool enabled) {
    frame?.setAttribute(
      'style',
      'border:0;width:100%;height:100%;pointer-events:${enabled ? 'auto' : 'none'}',
    );
  }

  void _sync() {
    final data = widget.data;
    if (ready && data != null) {
      frame?.contentWindow?.postMessage(data, widget.page.origin);
    }
  }

  void _message(_Message event) {
    final sender = event.source;
    if (!mounted ||
        event.origin != widget.page.origin ||
        sender == null ||
        !_same(sender, frame?.contentWindow)) {
      return;
    }
    final data = event.data;
    if (data == null || !data.typeofEquals('string')) return;
    final message = (data as JSString).toDart;
    switch (message) {
      case 'stage-ready':
        timeout?.cancel();
        if (widget.viewer) _setInteractive(true);
        setState(() {
          ready = true;
          failed = false;
        });
        _sync();
      case 'stage-unavailable':
        _unavailable();
      case 'close':
        if (widget.viewer && ModalRoute.of(context)?.isCurrent == true) {
          Navigator.of(context).pop();
        }
      default:
        if (!widget.viewer && message.startsWith('hit:')) {
          widget.onEvent?.call(message);
        }
    }
  }

  @override
  void didUpdateWidget(_Surface oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.data != oldWidget.data) _sync();
  }

  @override
  void dispose() {
    timeout?.cancel();
    _window.removeEventListener('message', listener);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      IgnorePointer(
        ignoring: !widget.viewer || !ready,
        child: HtmlElementView.fromTagName(
          tagName: 'iframe',
          onElementCreated: (element) {
            if (!mounted) return;
            final node = frame = _Frame(element as JSObject);
            if (widget.viewer) {
              node.setAttribute(
                'title',
                tr(context, ru: 'Склад в 3D', zh: '三维仓库'),
              );
            } else {
              node.setAttribute('aria-hidden', 'true');
              node.setAttribute('tabindex', '-1');
            }
            node.setAttribute('referrerpolicy', 'no-referrer');
            _setInteractive(false);
            node.setAttribute('src', widget.page.toString());
          },
        ),
      ),
      if (!ready) widget.still,
      if (ready && widget.camera != null)
        WarehouseCameraLink(
          camera: widget.camera!,
          send: (data) async {
            frame?.contentWindow?.postMessage(data, widget.page.origin);
          },
        ),
      if (widget.viewer && !ready)
        Align(
          alignment: Alignment.topLeft,
          child: Row(
            children: [
              const BackButton(color: Color(0xff163d35)),
              if (failed)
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
