import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/handed_view.dart';

// The view a computer's window keeps for the next start, in its file (A490;
// opens-on/p1 A), which was a Reopen's alone where the platform opens the
// new version itself (A456; platform.md, *How people get it*): "A click
// installs and opens it where you were."

void main() {
  late File file;

  setUp(() async {
    final folder = await Directory.systemTemp.createTemp('ruddr-handed');
    addTearDown(() => folder.delete(recursive: true));
    file = File('${folder.path}/ruddr/handed_view.json');
  });

  group('Given the view of chat 12, a page beside it, kept in the file,', () {
    const view = ['--chat=12', '--panel=pages', '--page-at=#the tides, "all"'];

    setUp(() => HandedView(file).write(view));

    test('when Ruddr starts with no view passed, '
        'then it opens to the whole view.', () async {
      final start = await HandedView.startOf([], HandedView(file));

      expect(start, view);
    });

    test('when Ruddr starts a second time with nothing kept in between, '
        'then it opens to the view again.', () async {
      await HandedView.startOf([], HandedView(file));

      final start = await HandedView.startOf([], HandedView(file));

      expect(start, view);
    });

    test('when Ruddr starts with the view of chat 4 that a Reopen passed, '
        "then it opens to chat 4's alone.", () async {
      final start = await HandedView.startOf(['--chat=4'], HandedView(file));

      expect(start, ['--chat=4']);
    });

    test('when an older version starts, which reads the list in the file, '
        'then it gets the whole view.', () async {
      final read = jsonDecode(await file.readAsString());

      expect(read, view);
    });
  });

  test("Given no view kept, as an older version's start leaves the file, "
      'when Ruddr starts, '
      'then it opens to none.', () async {
    final start = await HandedView.startOf([], HandedView(file));

    expect(start, isEmpty);
  });

  test('Given a kept view cut short, '
      'when Ruddr starts, '
      'then it opens to none.', () async {
    await file.create(recursive: true);
    await file.writeAsString('["--chat=12", "--pan');

    final start = await HandedView.startOf([], HandedView(file));

    expect(start, isEmpty);
  });

  test('Given a computer with no folder for the file, '
      'when Ruddr starts, '
      'then it opens to none.', () async {
    final start = await HandedView.startOf([], null);

    expect(start, isEmpty);
  });
}
