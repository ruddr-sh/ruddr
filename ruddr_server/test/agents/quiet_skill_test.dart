import 'dart:io';

import 'package:test/test.dart';

/// The text a feature doc gives in full under its heading [heading]: the
/// block indented four spaces after it, unindented, without the blank
/// lines at its end.
String indentedBlockUnder(String doc, String heading) {
  final lines = doc.split('\n');
  final block = <String>[];
  var under = false;
  for (final line in lines.skip(lines.indexOf(heading) + 1)) {
    if (line.startsWith('    ')) {
      under = true;
      block.add(line.substring(4));
    } else if (line.trim().isEmpty) {
      if (under) block.add('');
    } else if (under) {
      break;
    }
  }
  while (block.isNotEmpty && block.last.isEmpty) {
    block.removeLast();
  }
  return block.join('\n');
}

/// The quiet skill Claude's second plugin gives every chat's own agent
/// (quiet.md, Every chat's own agent runs quiet),
/// `hooks/quiet/skills/quiet/SKILL.md`, holds the text quiet.md settled, in
/// full and as it is.
void main() {
  group('Given the quiet skill\'s text in docs/features/quiet.md,', () {
    late String settled;

    setUpAll(() async {
      final doc = await File(
        '${Directory.current.parent.path}/docs/features/quiet.md',
      ).readAsString();
      settled = indentedBlockUnder(doc, '### The quiet skill');
    });

    group('when the skill is read,', () {
      late String body;

      setUpAll(() async {
        final skill = await File(
          'hooks/quiet/skills/quiet/SKILL.md',
        ).readAsString();
        body = skill.substring(skill.indexOf('\n---\n') + 5).trim();
      });

      test('then its body is that text, as it is.', () {
        expect([body.isNotEmpty, body], [true, settled]);
      });
    });
  });
}
