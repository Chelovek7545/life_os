import 'package:flutter/foundation.dart';
import 'package:life_os/features/lifegraph/data/android_graph_files.dart';
import 'package:path/path.dart' as p;
import 'package:url_launcher/url_launcher.dart';

Future<bool> openResourceFile(String path) =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android
    ? const AndroidGraphFiles().openFile(path)
    : launchUrl(p.toUri(path));
