String normalizeAuthEmail(String value) => value.trim().toLowerCase();

bool isValidAuthEmail(String value) =>
    RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value.trim());

bool isAuthClientCode(String value) =>
    value.length <= 64 &&
    RegExp(r'^[a-zA-Z0-9]+(?:-[a-zA-Z0-9]+)+$').hasMatch(value.trim());

bool isAuthCabinetDomain(String value) {
  final raw = value.trim();
  if (raw.length > 253 || raw.contains(RegExp(r'\s'))) return false;
  final uri = Uri.tryParse(raw.contains('://') ? raw : 'https://$raw');
  if (uri == null ||
      (uri.scheme != 'http' && uri.scheme != 'https') ||
      uri.userInfo.isNotEmpty ||
      uri.hasQuery ||
      uri.hasFragment) {
    return false;
  }
  return RegExp(
    r'^(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$',
    caseSensitive: false,
  ).hasMatch(uri.host);
}

/// Uses the deadline, so suspension and delayed timer callbacks do not extend it.
int verificationSecondsLeft(DateTime expiresAt, {DateTime? now}) {
  final millis = expiresAt.difference(now ?? DateTime.now()).inMilliseconds;
  return millis <= 0 ? 0 : (millis / 1000).ceil();
}

// Keep shipment identifiers in one path segment. POST uses UUIDs, while
// numeric shipment links are also used by existing routes.
final _postDestination = RegExp(
  r'^/post(?:/(?:passport|support|invoices|shipments/'
  r'(?:[1-9]\d*|[0-9a-fA-F]{8}(?:-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12})))?$',
);

bool isPostDestinationPath(String path) => _postDestination.hasMatch(path);

/// One in-memory return address. External URLs and authentication screens are
/// never accepted; the router's own destination still validates entity access.
class PendingAuthDestination {
  String? _location;

  void remember(Uri uri) {
    if (uri.hasScheme || uri.hasAuthority || uri.hasFragment) return;
    if (!uri.path.startsWith('/') || uri.path.contains('\\')) return;
    const roots = {
      'photos',
      'tracks',
      'invoices',
      'support',
      'training',
      'calculator',
      'search-nocode',
      'payment-chat',
      'news',
      'profile',
      'rules',
      'referral',
      'partner-program',
      'tariffs',
      'shop',
      'sp-finance',
      'garage',
      'self-buyout',
      'purchase-blanks',
    };
    if (!isPostDestinationPath(uri.path) &&
        (uri.pathSegments.isEmpty || !roots.contains(uri.pathSegments.first))) {
      return;
    }
    _location = uri.toString();
  }

  String? get location => _location;

  void didNavigate(Uri uri) {
    if (uri.toString() == _location) _location = null;
  }
}
