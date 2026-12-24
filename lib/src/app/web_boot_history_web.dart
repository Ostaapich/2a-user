import 'dart:js_interop';

@JS('window.history')
external _History get _history;

extension type _History(JSObject _) implements JSObject {
  external JSAny? get state;
  external void replaceState(JSAny? data, String unused, String url);
}

void replaceWebBootAddress(String address) {
  try {
    _history.replaceState(_history.state, '', address);
  } catch (_) {
    // Restricted web views may block history updates. Still open the link.
  }
}
