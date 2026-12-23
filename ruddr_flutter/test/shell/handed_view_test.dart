import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/handed_view.dart';

// The view a Reopen hands the next start through a file, where the platform
// opens the new version itself (A456; platform.md, *How people get it*): "A
// click installs and opens it where you were."

void main() {
  late File file;

  setUp(() async {
    final folder = await Directory.systemTemp.createTemp('ruddr-handed');
    addTearDown(() => folder.delete(recursive: true));
    file = File('${folder.path}/ruddr/handed_view.json');
  });

  group(
    'Given the view of chat 12, a page beside it, kept for the next start,',
    () {
      const view = [
        '--chat=12',
        '--panel=pages',
        '--page-at=#the tides, "all"',
      ];

      setUp(() => HandedView(file).keep(view));

      test('when the next start takes it, '
          'then it gets the whole view.', () async {
        final taken = await HandedView(file).take();

        expect(taken, view);
      });

      test('when the start after the next one takes it, '
          'then it gets none.', () async {
        await HandedView(file).take();

        final taken = await HandedView(file).take();

        expect(taken, isEmpty);
      });

      test('when no new version came and it is dropped, '
          'then the next start gets none.', () async {
        await HandedView(file).drop();

        final taken = await HandedView(file).take();

        expect(taken, isEmpty);
      });
    },
  );

  test('Given a kept view cut short, '
      'when the next start takes it, '
      'then it gets none.', () async {
    await file.create(recursive: true);
    await file.writeAsString('["--chat=12", "--pan');

    final taken = await HandedView(file).take();

    expect(taken, isEmpty);
  });
}
