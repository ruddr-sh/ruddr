import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:test/test.dart';

import '../transcripts/support/fixtures.dart' show scratchFolder;
import 'whole_file.dart';

// A fixture writes each file a test waits on whole (L291): a test that sees
// the file once it exists reads all of it, never a file made but not yet
// written, as a land check under load once did (machine_distro_test,
// S285's land: `FormatException: Invalid number (at character 1)`).

/// Waits in its own isolate for the file at [path] to exist, polling as a
/// test waiting on it does, and tells [to] it is ready, then how long the
/// file read once it existed.
void _readOnceItExists((String path, SendPort to) given) {
  final (path, to) = given;
  final file = File(path);
  to.send('ready');
  while (!file.existsSync()) {}
  to.send(file.readAsStringSync().length);
}

void main() {
  group(
    'Given a reader in its own isolate polling for a file to exist, started before the file is written,',
    () {
      late String path;
      late Isolate reader;
      late StreamIterator<Object?> heard;

      setUp(() async {
        path = '${(await scratchFolder()).path}/project';
        final port = ReceivePort();
        addTearDown(port.close);
        heard = StreamIterator(port);
        reader = await Isolate.spawn(_readOnceItExists, (path, port.sendPort));
        addTearDown(() => reader.kill(priority: Isolate.immediate));
        await heard.moveNext();
      });

      test('when 32 MiB are written to it by writeWhole, '
          'then the reader reads all 32 MiB.', () async {
        final contents = 'x' * (32 << 20);

        await writeWhole(path, contents);
        await heard.moveNext();

        expect(heard.current, contents.length);
      });
    },
  );
}
