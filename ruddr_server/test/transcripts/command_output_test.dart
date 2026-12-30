import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/transcripts/command_output.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

/// What a command's view reads of what it printed (S976; chat.md, *What runs
/// under its agent*): the end of its file, by the byte it begins at, and never a
/// file outside the folder its agent's program writes these in.
void main() {
  test(
    'Given a command that printed less than a view holds, '
    'when the end of it is taken, '
    'then it\'s all of it, from byte 0, its escape codes and carriage returns as they are.',
    () {
      const printed = '\x1b[32mok\x1b[0m\r\n10%\r20%\r';

      expect(printedEndOf(printed), (text: printed, from: 0));
    },
  );

  test(
    'Given a command that printed one byte more than a view holds, on one line, '
    'when the end of it is taken, and the end of its file is read, '
    'then each begins at byte 1, the last 64 KiB alone.',
    () async {
      final printed = 'x${'y' * printedCut}';
      final file = File('${(await scratchFolder()).path}/task.output');
      await file.writeAsString(printed);

      final ofIt = printedEndOf(printed);
      final ofItsFile = await printedEndIn(file, await file.length());

      final last = (text: 'y' * printedCut, from: 1);
      expect((ofIt, ofItsFile), (last, last));
    },
  );

  test(
    'Given a command that printed more lines than a view holds, '
    'when the end of its file is read, '
    'then it begins at the start of a line, at that line\'s byte of the file, and ends where the file does.',
    () async {
      final printed = [
        for (var each = 0; each < 20000; each++) 'line $each\n',
      ].join();
      final file = File('${(await scratchFolder()).path}/task.output');
      await file.writeAsString(printed);

      final (:text, :from) = await printedEndIn(file, await file.length());

      expect(
        (
          text.startsWith('line '),
          printed.substring(from),
          text.length <= printedCut,
          printed[from - 1],
        ),
        (true, text, true, '\n'),
      );
    },
  );

  test(
    'Given a command whose one line is longer than a view holds, of characters of two bytes after one of one, '
    'when the end of it is taken, '
    'then it begins at a character, never within one.',
    () {
      final printed = 'a${'é' * printedCut}';

      final (:text, :from) = printedEndOf(printed);

      expect(
        (text.contains('\ufffd'), from.isOdd, utf8.encode(text).length + from),
        (false, true, utf8.encode(printed).length),
      );
    },
  );

  group(
    'Given the folder an agent\'s program writes what commands print in, with a task\'s file in it and a link in it to a file outside,',
    () {
      late String root;
      late String outside;

      setUp(() async {
        final folder = await scratchFolder();
        root = '${folder.path}/claude-1000';
        outside = '${folder.path}/secret.txt';
        await Directory('$root/session/tasks').create(recursive: true);
        await File('$root/session/tasks/task.output').writeAsString('tick 1\n');
        await File(outside).writeAsString('kept to itself\n');
        await Link('$root/session/tasks/linked.output').create(outside);
      });

      test(
        'when the task\'s file is asked for, '
        'then it\'s there to read.',
        () async {
          final file = await outputFileIn(
            root,
            '$root/session/tasks/task.output',
          );

          expect(await file!.readAsString(), 'tick 1\n');
        },
      );

      test(
        'when the link is asked for, '
        'then there\'s none, as it leads outside.',
        () async {
          expect(
            await outputFileIn(root, '$root/session/tasks/linked.output'),
            null,
          );
        },
      );

      test(
        'when a path under it that climbs out of it is asked for, '
        'then there\'s none.',
        () async {
          expect(await outputFileIn(root, '$root/../secret.txt'), null);
        },
      );

      test(
        'when a file outside it is asked for, '
        'then there\'s none.',
        () async {
          expect(await outputFileIn(root, outside), null);
        },
      );
    },
  );
}
