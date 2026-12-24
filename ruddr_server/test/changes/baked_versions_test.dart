import 'dart:io';

import 'package:ruddr_server/src/changes/baked_changes.dart';
import 'package:test/test.dart';

import '../transcripts/support/fixtures.dart' show scratchFolder;

/// Each change the server baked carries the version of `CHANGELOG.md` that
/// holds it, null while its file is pending (L282), and one an older bake
/// wrote, with no version, reads as pending.
void main() {
  test(
    "Given a bundle baked with S88's fix in 0.2.0 and S90's feature pending, "
    'when the server reads it, '
    "then S88's change carries 0.2.0 and S90's none.",
    () async {
      final path = '${(await scratchFolder()).path}/changes.json';
      await File(path).writeAsString(
        '{"build": "68e26d5", "changes": ['
        '{"file": "20261112210000-S90.md", "unit": "S90", "type": "feat", '
        '"text": "Tells its build.", "commit": null, "at": null, '
        '"only": null, "version": null}, '
        '{"file": "20261112192552-S88.md", "unit": "S88", "type": "fix", '
        '"text": "Reads a message.", "commit": "68e26d5", '
        '"at": "2026-11-12T19:25:52.000Z", "only": null, "version": "0.2.0"}'
        ']}\n',
      );

      final changes = await BakedChanges(path: path).read();

      expect(
        [
          for (final change in changes.changes)
            '${change.unit} ${change.version}',
        ],
        ['S90 null', 'S88 0.2.0'],
      );
    },
  );

  test(
    "Given a bundle an older bake wrote, S88's fix with no version, "
    'when the server reads it, '
    "then S88's change carries none.",
    () async {
      final path = '${(await scratchFolder()).path}/changes.json';
      await File(path).writeAsString(
        '{"build": "68e26d5", "changes": ['
        '{"file": "20261112192552-S88.md", "unit": "S88", "type": "fix", '
        '"text": "Reads a message.", "commit": "68e26d5", '
        '"at": "2026-11-12T19:25:52.000Z", "only": null}'
        ']}\n',
      );

      final changes = await BakedChanges(path: path).read();

      expect(
        [
          for (final change in changes.changes)
            '${change.unit} ${change.version}',
        ],
        ['S88 null'],
      );
    },
  );

  // Each change says where it shows alone, as its entry does (S593).
  test(
    "Given a bundle baked with S88's fix for the phone alone and S90's feature for every system, "
    'when the server reads it, '
    "then S88's change is the phone's alone, and S90's everywhere's.",
    () async {
      final path = '${(await scratchFolder()).path}/changes.json';
      await File(path).writeAsString(
        '{"build": "68e26d5", "changes": ['
        '{"file": "20261112210000-S90.md", "unit": "S90", "type": "feat", '
        '"text": "Tells its build.", "commit": null, "at": null, '
        '"only": null, "version": null}, '
        '{"file": "20261112192552-S88.md", "unit": "S88", "type": "fix", '
        '"text": "Reads a message.", "commit": "68e26d5", '
        '"at": "2026-11-12T19:25:52.000Z", "only": "phone", '
        '"version": "0.2.0"}'
        ']}\n',
      );

      final changes = await BakedChanges(path: path).read();

      expect(
        [for (final change in changes.changes) '${change.unit} ${change.only}'],
        ['S90 null', 'S88 phone'],
      );
    },
  );

  // The server says its version, the newest its bake holds (S590).
  test(
    "Given an install's bundle baked with changes in 1.1.0-4, 1.1.0-14 and 1.0.1-3, and one pending, "
    'when the server reads it, '
    'then its version is 1.1.0-14.',
    () async {
      final path = '${(await scratchFolder()).path}/changes.json';
      await File(path).writeAsString(
        '{"build": "68e26d5", "changes": ['
        '{"file": "20270116100000-S93.md", "unit": "S93", "type": "fix", '
        '"text": "Fixes E.", "commit": null, "at": null, "only": null, '
        '"version": null}, '
        '{"file": "20270105100000-S91.md", "unit": "S91", "type": "fix", '
        '"text": "Fixes C.", "commit": null, "at": null, "only": null, '
        '"version": "1.1.0-4"}, '
        '{"file": "20270115100000-S92.md", "unit": "S92", "type": "fix", '
        '"text": "Fixes D.", "commit": null, "at": null, "only": null, '
        '"version": "1.1.0-14"}, '
        '{"file": "20270103100000-S90.md", "unit": "S90", "type": "fix", '
        '"text": "Fixes B.", "commit": null, "at": null, "only": null, '
        '"version": "1.0.1-3"}'
        ']}\n',
      );

      final changes = await BakedChanges(path: path).read();

      expect(changes.version, '1.1.0-14');
    },
  );

  test(
    'Given a bundle baked with the releases 1.1.0, a line and a change of its rest, and 1.0.0, a line, '
    'when the server reads it, '
    'then its version is 1.1.0, and it lists all three.',
    () async {
      final path = '${(await scratchFolder()).path}/changes.json';
      await File(path).writeAsString(
        '{"build": "68e26d5", "changes": ['
        '{"file": "1.1.0", "unit": "", "type": "feat", "text": "Tells B.", '
        '"commit": "68e26d5", "at": "2027-01-19T14:20:00.000Z", '
        '"only": null, "version": "1.1.0", "release": "line", '
        '"shows": "desktop"}, '
        '{"file": "20270105100000-S91.md", "unit": "S91", "type": "fix", '
        '"text": "Fixes C.", "commit": "68e26d5", '
        '"at": "2027-01-05T10:00:00.000Z", "only": null, '
        '"version": "1.1.0", "release": "rest"}, '
        '{"file": "1.0.0", "unit": "", "type": "feat", '
        '"text": "Pairs your phone.", "commit": "88be31a", '
        '"at": "2026-12-30T12:00:00.000Z", "only": null, '
        '"version": "1.0.0", "release": "line"}'
        ']}\n',
      );

      final changes = await BakedChanges(path: path).read();

      expect(
        (
          changes.version,
          [
            for (final change in changes.changes)
              '${change.version} ${change.text}',
          ].join(' '),
        ),
        ('1.1.0', '1.1.0 Tells B. 1.1.0 Fixes C. 1.0.0 Pairs your phone.'),
      );
    },
  );

  test(
    'Given a bundle baked with one change, pending, '
    'when the server reads it, '
    'then it has no version.',
    () async {
      final path = '${(await scratchFolder()).path}/changes.json';
      await File(path).writeAsString(
        '{"build": "68e26d5", "changes": ['
        '{"file": "20261112210000-S90.md", "unit": "S90", "type": "feat", '
        '"text": "Tells its build.", "commit": null, "at": null, '
        '"only": null, "version": null}'
        ']}\n',
      );

      final changes = await BakedChanges(path: path).read();

      expect(changes.version, isNull);
    },
  );
}
