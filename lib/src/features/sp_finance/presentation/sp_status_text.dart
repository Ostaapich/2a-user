import 'package:flutter/widgets.dart';
import '../data/sp_localized_labels.dart';
import '../../../core/utils/locale_text.dart';

/// Display metadata mirrors the existing SP API codes; never changes their values.
String spStatusText(BuildContext context, String value, {String? fallback}) {
  return spDisplayStatus(
    value,
    AppCopy.languageOf(context),
    fallback: fallback,
  );
}
