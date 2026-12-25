import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:intl/intl.dart';

import '../../../core/utils/locale_text.dart';
import '../domain/photo_item.dart';

const photoOverlayInk = Color(0xFF151411);

class PhotoDesignIcon extends StatelessWidget {
  const PhotoDesignIcon(this.name, {super.key, this.size = 19, this.color});

  final String name;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    'assets/images/cargo_photos/$name.svg',
    width: size,
    height: size,
    colorFilter: color == null
        ? null
        : ColorFilter.mode(color!, BlendMode.srcIn),
    excludeFromSemantics: true,
  );
}

String photoDateLabel(BuildContext context, DateTime date) => DateFormat(
  tr(context, ru: 'd MMMM yyyy', zh: 'yyyy年M月d日'),
  Localizations.localeOf(context).languageCode,
).format(date);

String photoShipmentLabel(BuildContext context, PhotoItem item) {
  final track = item.trackingNumber?.trim();
  if (track != null && track.isNotEmpty) return track;
  final assembly = item.assemblyNumber?.trim();
  if (assembly != null && assembly.isNotEmpty) {
    return tr(
      context,
      ru: 'Сборка $assembly',
      en: 'Shipment $assembly',
      be: 'Зборка $assembly',
      zh: '集运单 $assembly',
    );
  }
  return tr(context, ru: 'Фотоотчёт', zh: '仓库照片');
}
