import 'dart:js_interop';

// index.html has already resolved the saved language and the browser default.
@JS('document.documentElement.lang')
external String get webStartupLanguage;
