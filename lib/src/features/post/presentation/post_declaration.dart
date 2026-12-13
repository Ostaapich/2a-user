part of 'post_forms.dart';

Future<void> _storeDeclaration(
  PostApi api,
  int code,
  String number,
  List<PostRecord> declaration,
) async {
  try {
    await api.create('track', {
      'track': {
        'clientCodeId': code,
        'trackNumber': number,
        'declaration': declaration,
      },
    });
  } on DioException catch (error) {
    final status = error.response?.statusCode;
    if (status != null && status != 408 && status < 500) rethrow;
    // A timeout can follow a successful commit. Confirm the exact saved lines.
    try {
      final page = await api.page('tracks', codeId: code, search: number);
      final row = postRows(page['items'])
          .where(
            (row) =>
                row['trackNumber'] == number && row['clientCodeId'] == code,
          )
          .firstOrNull;
      final saved = postRows(row?['declaration']);
      if (saved.length == declaration.length &&
          saved.indexed.every(
            (entry) => mapEquals(entry.$2, declaration[entry.$1]),
          )) {
        return;
      }
    } catch (_) {
      // Retain the original network failure and leave the draft available.
    }
    rethrow;
  }
}

bool _validProductUrl(String value) {
  if (value.isEmpty) return true;
  final uri = Uri.tryParse(value);
  return value.length <= 512 &&
      uri != null &&
      ['https', 'http'].contains(uri.scheme) &&
      uri.host.isNotEmpty;
}

bool _validDeclaration(PostRecord track) {
  final items = postRows(track['declaration']);
  if (items.isEmpty ||
      items.length > 50 ||
      items.length != (track['declaration'] as List).length) {
    return false;
  }
  return items.every((item) {
    final quantity = item['quantity'];
    final amount = item['unitValueCny'];
    if (item['name'] is! String ||
        (item['nativeName'] != null && item['nativeName'] is! String) ||
        (item['productUrl'] != null && item['productUrl'] is! String)) {
      return false;
    }
    final name = (item['name'] as String).trim();
    return name.isNotEmpty &&
        name.length <= 150 &&
        (item['nativeName']?.toString().length ?? 0) <= 150 &&
        RegExp(
          r'^[a-zA-Z]{2}$',
        ).hasMatch(item['originCountry']?.toString() ?? '') &&
        quantity is int &&
        quantity > 0 &&
        quantity <= 1000 &&
        amount is num &&
        amount >= 0.01 &&
        amount <= 1000000 &&
        _validProductUrl(item['productUrl']?.toString().trim() ?? '');
  });
}

List<_DeclarationFields> _initialItems(PostRecord? track) {
  final saved = postRows(track?['declaration']);
  final rows = saved.isNotEmpty
      ? saved
      : postRows(track?['suggestedDeclaration']);
  return rows.isEmpty
      ? [_DeclarationFields({})]
      : rows.map(_DeclarationFields.new).toList();
}

class _DeclarationFields {
  _DeclarationFields(PostRecord data)
    : fields = {
        'name': TextEditingController(text: data['name']?.toString()),
        'nativeName': TextEditingController(
          text: data['nativeName']?.toString(),
        ),
        'originCountry': TextEditingController(
          text: data['originCountry']?.toString() ?? 'CN',
        ),
        'quantity': TextEditingController(text: '${data['quantity'] ?? 1}'),
        'unitValueCny': TextEditingController(
          text: data['unitValueCny']?.toString(),
        ),
        'productUrl': TextEditingController(
          text: data['productUrl']?.toString(),
        ),
      };

  final Map<String, TextEditingController> fields;
  String text(String key) => fields[key]!.text.trim();
  PostRecord toJson() => {
    'name': text('name'),
    'nativeName': text('nativeName'),
    'originCountry': text('originCountry').toUpperCase(),
    'quantity': int.tryParse(text('quantity')),
    'unitValueCny': double.tryParse(text('unitValueCny').replaceAll(',', '.')),
    if (text('productUrl').isNotEmpty) 'productUrl': text('productUrl'),
  };
  Timer? _timer;
  String? _auto;
  Future<void>? _pending;
  int _revision = 0;
  bool failed = false;
  bool get translating => _pending != null;
  bool get scheduled => _timer?.isActive ?? false;

  void manualChange() {
    _timer?.cancel();
    _revision++;
    _auto = null;
    _pending = null;
    failed = false;
  }

  void schedule(PostApi api, VoidCallback refresh) {
    if (_auto != null && text('nativeName') == _auto) {
      fields['nativeName']!.clear();
    }
    manualChange();
    if (!_canTranslate) return;
    _timer = Timer(const Duration(milliseconds: 650), () {
      unawaited(translate(api, refresh));
      refresh();
    });
  }

  bool get _canTranslate =>
      text('nativeName').isEmpty &&
      RegExp(r'[а-яА-ЯёЁ]').hasMatch(text('name'));

  Future<void> translate(PostApi api, VoidCallback refresh) {
    _timer?.cancel();
    if (!_canTranslate || failed) return Future.value();
    return _pending ??= _request(api, refresh, _revision);
  }

  Future<void> _request(PostApi api, VoidCallback refresh, int revision) async {
    String? translated;
    try {
      translated = await api
          .translateTitle(text('name'))
          .timeout(const Duration(seconds: 4));
    } catch (_) {
      // The optional translation must never block a manual declaration.
    }
    if (revision != _revision) return;
    _pending = null;
    failed = translated == null;
    if (translated != null && text('nativeName').isEmpty) {
      fields['nativeName']!.text = translated;
      _auto = translated;
    }
    refresh();
  }

  void dispose() {
    manualChange();
    for (final input in fields.values) {
      input.dispose();
    }
  }
}
