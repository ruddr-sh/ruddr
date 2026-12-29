import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

// Your housekeeping, when you ask (SPEC §20; A237): the server records each
// change while the agent's call that asked for it still runs, a line of the
// run that leaves that call to the live line.

void main() {
  group(
    "Given a working agent's shell command still running, "
    "and the server's record of the archive of Payments review it made after it,",
    () {
      late ToolCall command;
      late HouseChange archive;

      setUp(() {
        command = ToolCall(
          id: 'shell-command',
          at: DateTime.utc(2026, 12, 6, 14, 11),
          name: 'Bash',
          summary: 'Archive Payments review and update the summary',
          running: true,
        );
        archive = HouseChange(
          id: 'house-archive',
          at: DateTime.utc(2026, 12, 6, 14, 11, 5),
          kind: HouseKind.archivedChat,
          toName: 'Payments review',
          toChat: const ChatId(42),
          text: '',
        );
      });

      group(
        "when the thread lays out its entries with the server's step, that command,",
        () {
          late List<ThreadEntry> entries;
          late LiveSays says;

          setUp(() {
            entries = entriesOf([command, archive], working: true);
            says = liveSaysOf([command, archive], step: StepCall(command));
          });

          test('then the live line names the command.', () {
            expect(entries.whereType<NowLine>(), hasLength(1));
            expect(says.call, command);
          });

          test('then the run holds the archive alone.', () {
            expect(
              [
                for (final run in entries.whereType<Run>())
                  for (final line in run.lines) line.id,
              ],
              ['house-archive'],
            );
          });
        },
      );

      test(
        'when the thread lays out its entries from a server that says no step, '
        'then the live line names the command.',
        () {
          final says = liveSaysOf([command, archive]);

          expect(says.call, command);
        },
      );
    },
  );
}
