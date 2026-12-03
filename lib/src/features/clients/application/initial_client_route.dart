/// Keeps a navigation target scoped to the client code used to open it.
class InitialClientRoute {
  String? _clientCode;
  String? _lastActiveCode;
  bool _resolved = false;

  bool get isResolved => _resolved;

  String? resolve({
    required String activeCode,
    required String? requestedCode,
    required Iterable<String> codes,
  }) {
    if (_resolved) return null;
    _lastActiveCode = activeCode;
    final requested = requestedCode?.trim().toUpperCase();
    final code = requested == activeCode.toUpperCase()
        ? activeCode
        : codes.where((code) => code.toUpperCase() == requested).firstOrNull ??
              activeCode;
    bind(code);
    return code == activeCode ? null : code;
  }

  bool matches(String? clientCode) =>
      _clientCode != null && _clientCode == clientCode;

  void bind(String clientCode) {
    _resolved = true;
    _clientCode = clientCode;
  }

  void onClientChanged(String? previous, String? next) {
    // A temporary null during authorization refresh is not a code selection.
    if (next == null) return;
    final lastActive = previous ?? _lastActiveCode;
    _lastActiveCode = next;
    if (next != lastActive && matches(lastActive)) {
      abandon();
    }
  }

  void abandon() {
    _resolved = true;
    _clientCode = null;
  }
}
