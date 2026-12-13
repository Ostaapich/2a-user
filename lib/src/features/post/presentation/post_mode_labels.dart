import 'package:flutter/widgets.dart';

import '../../../core/utils/locale_text.dart';

// Mode names are shared by all agents, including the sign on the trailer.
const postModeName = 'Post';
String cargoModeName(BuildContext context) =>
    tr(context, ru: 'Карго', zh: '货运');
