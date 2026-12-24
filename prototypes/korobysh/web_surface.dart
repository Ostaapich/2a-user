import 'dart:js_interop';
export 'external_viewer.dart';
import 'package:flutter/widgets.dart';

@JS('Object.is')
external bool _same(JSObject? a, JSObject? b);

@JS('window')
external _Window get _window;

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

Widget surface(
  String origin,
  String model,
  String data,
  Widget still, {
  ValueChanged<String>? onEvent,
}) => _Surface(origin, model, data, still, onEvent);

class _Surface extends StatefulWidget {
  const _Surface(this.origin, this.model, this.data, this.still, this.onEvent);
  final ValueChanged<String>? onEvent;
  final String origin, data;
  final String model;
  final Widget still;

  @override
  State<_Surface> createState() => _SurfaceState();
}

class _SurfaceState extends State<_Surface> {
  _Frame? frame;
  bool ready = false;
  late final JSFunction listener = _message.toJS;

  @override
  void initState() {
    super.initState();
    _window.addEventListener('message', listener);
  }

  void _message(_Message event) {
    if (!mounted ||
        event.origin != widget.origin ||
        frame == null ||
        !_same(event.source, frame?.contentWindow)) {
      return;
    }
    final data = event.data;
    if (data == null || !data.typeofEquals('string')) return;
    final message = (data as JSString).toDart;
    if (message == 'stage-ready') {
      frame?.contentWindow?.postMessage(widget.data, widget.origin);
      setState(() => ready = true);
    } else if (message == 'stage-unavailable') {
      setState(() => ready = false);
    }
    widget.onEvent?.call(message);
  }

  @override
  void didUpdateWidget(_Surface oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (ready && widget.data != oldWidget.data) {
      frame?.contentWindow?.postMessage(widget.data, widget.origin);
    }
  }

  @override
  void dispose() {
    _window.removeEventListener('message', listener);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      IgnorePointer(
        child: HtmlElementView.fromTagName(
          tagName: 'iframe',
          onElementCreated: (element) {
            frame = _Frame(element as JSObject)
              ..setAttribute('aria-hidden', 'true')
              ..setAttribute('tabindex', '-1')
              ..setAttribute(
                'style',
                'border:0;width:100%;height:100%;pointer-events:none',
              )
              ..setAttribute(
                'src',
                '${widget.origin}/stage.html?model=${widget.model}',
              );
          },
        ),
      ),
      if (!ready) widget.still,
    ],
  );
}
