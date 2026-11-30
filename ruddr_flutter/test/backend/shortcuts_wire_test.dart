import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/backend/wire.dart' show pageEntryOf;
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/shortcuts.dart';

import '../support/fake_api.dart';
import '../support/fixtures.dart';

// What a box lists and the chips your words carry, over the wire (S230's
// endpoints; A175).

void main() {
  test("Given Search's chat over the wire, "
      'when the server tells what its box lists, Claude Code with your test skill, its own compact command, its terminal keeping config and its card doing model, '
      'then the app keeps those lists as the server told them.', () async {
    final api = FakeApi();
    final lists = ServerBackend(api).watchShortcuts(ChatState.search.id);
    final told = lists.first;
    await pumpEventQueue();

    api.shortcutsStreams[ChatState.search.id.value]!.single.add(
      wire.ShortcutsEvent(
        kind: wire.ShortcutsEventKind.lists,
        shortcuts: wire.ChatShortcuts(
          agent: wire.AgentKind.claude,
          skills: [
            wire.AgentShortcut(
              kind: wire.ShortcutKind.skill,
              name: 'test',
              description: 'Use when writing tests',
              source: wire.ShortcutSource.user,
            ),
          ],
          commands: [
            wire.AgentShortcut(
              kind: wire.ShortcutKind.command,
              name: 'compact',
              description: 'Free up context',
              hint: '[instructions]',
              source: wire.ShortcutSource.agent,
            ),
          ],
          kept: ['config', 'model'],
          card: ['model'],
        ),
      ),
    );

    expect(
      await told,
      const ChatShortcuts(
        agent: AgentKind.claude,
        skills: [
          Shortcut(
            name: 'test',
            description: 'Use when writing tests',
            source: ShortcutSource.user,
          ),
        ],
        commands: [
          Shortcut(
            name: 'compact',
            description: 'Free up context',
            hint: '[instructions]',
          ),
        ],
        kept: {'config', 'model'},
        card: {'model'},
      ),
    );
  });

  test(
    "Given Search's chat over the wire, "
    r'when you send Use $test to pin with the test chip where $test stands, '
    'then the server gets the words with the chip, its kind, where it stands and its name.',
    () async {
      final api = FakeApi();

      await ServerBackend(api).send(
        ChatState.search.id,
        r'Use $test to pin',
        chips: const [
          MessageChip(kind: ChipKind.skill, start: 4, end: 9, value: 'test'),
        ],
      );

      expect(api.calls, [
        [
          'sendToChat',
          ChatState.search.id.value,
          r'Use $test to pin',
          [
            ['skill', 4, 9, 'test'],
          ],
        ],
      ]);
    },
  );

  test('Given a new chat over the wire, '
      'when its first words start its agent with the terminal docs file picked in them, '
      'then the server starts it with the words and the file chip.', () async {
    final api = FakeApi();

    await ServerBackend(api).launch(
      kind: AgentKind.claude,
      folder: '~/code/herdr',
      task: 'Read #docs/features/terminal.md',
      seed: 'as56',
      chips: const [
        MessageChip(
          kind: ChipKind.file,
          start: 5,
          end: 31,
          value: 'docs/features/terminal.md',
        ),
      ],
    );

    expect(
      [
        for (final chip in api.launchRequests.single.chips!)
          [chip.kind, chip.start, chip.end, chip.value],
      ],
      [
        [wire.MessageChipKind.file, 5, 31, 'docs/features/terminal.md'],
      ],
    );
  });

  test(
    'Given a server whose ~/code/serverpod/ holds README.md, '
    r'when # asks what it holds, '
    'then README.md comes with its path as # wrote the folder and its whole path on the machine.',
    () async {
      final api = FakeApi()
        ..machineFolders['~/code/serverpod/'] = [
          wire.FilesEntry(
            name: 'README.md',
            path: '~/code/serverpod/README.md',
            full: '/home/you/code/serverpod/README.md',
            folder: false,
          ),
        ];

      final entries = await ServerBackend(
        api,
      ).machineFolder('~/code/serverpod/');

      expect(entries, [
        (
          name: 'README.md',
          path: '~/code/serverpod/README.md',
          full: '/home/you/code/serverpod/README.md',
          folder: false,
        ),
      ]);
    },
  );

  test('Given a server where ~/Codes/nowhere/ is no folder, '
      r'when # asks what it holds, '
      'then the ask is refused in its words.', () async {
    final api = FakeApi();

    final asked = ServerBackend(api).machineFolder('~/Codes/nowhere/');

    await expectLater(
      asked,
      throwsA(
        isA<Refused>().having(
          (refused) => refused.reason,
          'reason',
          '~/Codes/nowhere/ is no folder here',
        ),
      ),
    );
  });

  test(
    "Given a page's note the server keeps with the test chip where \$test stands in its words, "
    'when the app reads it, '
    'then the note keeps the chip, its kind, where it stands and its name.',
    () {
      final entry = pageEntryOf(
        wire.PageEntry(
          id: 'n3',
          kind: wire.PageEntryKind.note,
          at: DateTime.utc(2026, 11, 28, 23, 21),
          text: r'Use $test here',
          chips: [
            wire.MessageChip(
              kind: wire.MessageChipKind.skill,
              start: 4,
              end: 9,
              value: 'test',
            ),
          ],
        ),
      );

      expect(entry!.chips, const [
        MessageChip(kind: ChipKind.skill, start: 4, end: 9, value: 'test'),
      ]);
    },
  );
}
