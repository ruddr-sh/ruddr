import 'package:ruddr_client/notices.dart';
import 'package:test/test.dart';

/// The one reader of a `NOTICES`, which the app and the tools share (S584).
void main() {
  group(
    'Given a file of Skia\'s and cpuid\'s notices, written, then checked out by Git with each line ended as Windows does,',
    () {
      late String file;

      setUp(() {
        file = written([
          Notice.of(
            'Skia',
            'at 9f1b2c3, in a web view 1.0.0',
            'Skia\'s words.',
          ),
          Notice.of(
            'cpuid',
            '0.1.0, in a web view 1.0.0',
            'cpuid\'s\n\nwords.',
          ),
        ]).replaceAll('\n', '\r\n');
      });

      test(
        'when it\'s read, '
        'then it has both, each with its words and what it\'s of, as written.',
        () {
          final notices = read(file);

          expect(
            [
              for (final notice in notices)
                (notice.names.single, notice.of.single, notice.body),
            ],
            [
              (
                'Skia',
                'Skia at 9f1b2c3, in a web view 1.0.0',
                'Skia\'s words.',
              ),
              (
                'cpuid',
                'cpuid 0.1.0, in a web view 1.0.0',
                'cpuid\'s\n\nwords.',
              ),
            ],
          );
        },
      );
    },
  );
}
