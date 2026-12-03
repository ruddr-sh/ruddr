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
}
