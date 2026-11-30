import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/features/lifegraph/data/android_graph_files.dart';
import 'package:path/path.dart' as p;

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const picker = MethodChannel('pulse/graph_folder_picker');
  const fileChannel = MethodChannel('pulse/graph_files');

  test(
    'Android file requests use the current language and retain error paths',
    () async {
      final messenger = binding.defaultBinaryMessenger;
      final requestedLanguages = <String?>[];
      const uri = 'content://test.documents/tree/primary%3APulse';
      messenger.setMockMethodCallHandler(picker, (call) async {
        expect(call.method, 'pickFolder');
        requestedLanguages.add(call.arguments['languageCode'] as String?);
        return {'uri': uri, 'name': 'Pulse'};
      });
      messenger.setMockMethodCallHandler(fileChannel, (call) async {
        expect(call.method, 'read');
        expect(call.arguments['tree'], uri);
        expect(call.arguments['parts'], ['Notes', 'example.md']);
        final language = call.arguments['languageCode'] as String?;
        requestedLanguages.add(language);
        if (language == 'en') {
          throw PlatformException(
            code: 'folder_access',
            message: 'Access to the folder was lost.',
          );
        }
        return 'note contents';
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(picker, null);
        messenger.setMockMethodCallHandler(fileChannel, null);
      });

      final folder = (await AndroidGraphFiles.pickFolder(languageCode: 'en'))!;
      final path = p.join(folder.localPath, 'Notes', 'example.md');
      var language = 'ru';
      final files = AndroidGraphFiles(languageCode: () => language);
      expect(await files.read(path), 'note contents');
      language = 'en';
      await expectLater(
        files.read(path),
        throwsA(
          isA<FileSystemException>()
              .having((error) => error.path, 'path', path)
              .having(
                (error) => error.message,
                'message',
                'Access to the folder was lost.',
              ),
        ),
      );
      expect(requestedLanguages, ['en', 'ru', 'en']);
    },
  );
}
