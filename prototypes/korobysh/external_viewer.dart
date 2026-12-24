import 'package:flutter/widgets.dart';
import 'package:url_launcher/url_launcher.dart';

Future<bool> openViewer(BuildContext context, Uri link) =>
    launchUrl(link, webOnlyWindowName: '_blank');

ImageProvider preview(String origin, String id) =>
    NetworkImage('$origin/$id.png');
