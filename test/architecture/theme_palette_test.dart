import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'screens and components obtain legacy palette roles from their theme',
    () {
      final forbidden = RegExp(
        r'\b(?:AppColors|AppTypography|AppButtonStyles)\.',
      );
      for (final file in Directory(
        'lib',
      ).listSync(recursive: true).whereType<File>()) {
        final path = file.path.replaceAll('\\', '/');
        if (!path.endsWith('.dart') || path.startsWith('lib/core/theme/')) {
          continue;
        }
        var source = file.readAsStringSync();
        if (path == 'lib/core/ui/pulse_style.dart') {
          // The compatibility facade keeps the historical constants available.
          source = source.substring(source.indexOf('class PulsePanelHeader'));
        }
        source = source.replaceAll(RegExp(r'/\*[\s\S]*?\*/|//[^\n]*'), '');
        expect(forbidden.hasMatch(source), isFalse, reason: path);
      }
    },
  );
}
