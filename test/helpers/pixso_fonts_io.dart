import 'package:flutter/services.dart';

void enableAppFonts() {}
void restoreTestFonts() {}
Future<ByteData> loadFontAsset(String asset) => rootBundle.load(asset);
