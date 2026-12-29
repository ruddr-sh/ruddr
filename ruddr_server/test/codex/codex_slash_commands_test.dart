import 'package:ruddr_server/src/codex/codex_slash_commands.dart';
import 'package:test/test.dart';

/// Codex's own commands, which no call of its lists (S230, S775): our list is
/// made by hand, from its public source at the version's tag,
/// `rust-v<version>`. For a newer Codex, look there at:
///
/// - `codex-rs/tui/src/slash_command.rs`: each command, its words and order, and
///   in `available_during_task`, what it refuses as it works
///   (`refusedAtWorkByVersion`);
/// - `codex-rs/tui/src/chatwidget/slash_dispatch.rs`: what each opens typed
///   alone, a picker, a menu or a panel, and with words after it. What opens
///   one is its terminal's (`keptByVersion`, `keptAloneByVersion`), or its
///   panel takes the next message you send;
/// - `ruddr_server/lib/src/codex/codex_box.dart`: how its box and its panels
///   look on its screen.
void main() {
  test(
    'Given a Codex newer than any whose commands we listed, '
    'when its commands are asked for, '
    'then they are those of 0.180.0, the newest we listed.',
    () {
      expect(CodexSlashCommands.listedFor('0.999.0'), '0.180.0');
    },
  );
}
