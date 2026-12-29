import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/role.dart';
import 'package:ruddr_flutter/src/model/template_merge.dart';

// What you change in a role's or a team template's file, made on the file as
// an agent wrote it meanwhile (A569): together where they touch different
// lines or members, neither where they touch the same.

void main() {
  group('Given a cursor before "brief" in the last of three lines,', () {
    const was = 'You review.\nBe kind.\nBe brief.';
    final offset = was.indexOf('brief');

    /// What stands after the cursor in [text], what an agent made of them.
    String afterIn(String text) =>
        text.substring(offsetIn(text, was: was, offset: offset));

    test('when an agent changes the line over it and adds one under it, '
        'then it stands before the same word.', () {
      expect(
        afterIn('You review.\nBe very kind.\nBe brief.\nCite the line.'),
        'brief.\nCite the line.',
      );
    });

    test('when an agent changes both ends of its line, '
        'then it stands before the same word.', () {
      expect(
        afterIn('You review.\nBe kind.\nAlways be brief, and exact.'),
        'brief, and exact.',
      );
    });

    test('when an agent takes its line out, '
        'then it stands where its line stood.', () {
      expect(afterIn('You review.\nBe kind.'), '');
    });

    test('when an agent writes them all anew, '
        'then it stands in what is there.', () {
      expect(
        offsetIn('Walk.', was: was, offset: offset),
        inInclusiveRange(0, 'Walk.'.length),
      );
    });
  });

  group('Given instructions of three lines, read,', () {
    const read = 'You review.\nBe kind.\nBe brief.';

    test('when you change their first line and an agent their last, '
        'then both changes stand.', () {
      expect(
        mergedText(
          read: read,
          yours: 'You review slowly.\nBe kind.\nBe brief.',
          theirs: 'You review.\nBe kind.\nBe thorough.',
        ),
        'You review slowly.\nBe kind.\nBe thorough.',
      );
    });

    test(
      'when you take their first line out and an agent adds one at their end, '
      'then the first is out and the new one in.',
      () {
        expect(
          mergedText(
            read: read,
            yours: 'Be kind.\nBe brief.',
            theirs: '$read\nCite the line.',
          ),
          'Be kind.\nBe brief.\nCite the line.',
        );
      },
    );

    test('when you and an agent change the same line, each to something else, '
        'then neither stands.', () {
      expect(
        mergedText(
          read: read,
          yours: 'You review.\nBe patient.\nBe brief.',
          theirs: 'You review.\nBe exact.\nBe brief.',
        ),
        isNull,
      );
    });

    test('when you and an agent change the same line to the same, '
        'then it stands once.', () {
      expect(
        mergedText(
          read: read,
          yours: 'You review.\nBe exact.\nBe brief.',
          theirs: 'You review.\nBe exact.\nBe brief.',
        ),
        'You review.\nBe exact.\nBe brief.',
      );
    });

    test('when you change a line and an agent takes it out, '
        'then neither stands.', () {
      expect(
        mergedText(
          read: read,
          yours: 'You review.\nBe patient.\nBe brief.',
          theirs: 'You review.\nBe brief.',
        ),
        isNull,
      );
    });

    test('when you add a line at their end and an agent adds another there, '
        'then neither stands.', () {
      expect(
        mergedText(
          read: read,
          yours: '$read\nAsk first.',
          theirs: '$read\nCite the line.',
        ),
        isNull,
      );
    });

    test(
      'when you leave a new line empty at their end and an agent adds one there, '
      'then the agent\'s stands, your empty one after it.',
      () {
        expect(
          mergedText(
            read: read,
            yours: '$read\n',
            theirs: '$read\nCite the line.',
          ),
          '$read\nCite the line.\n',
        );
      },
    );

    test('when an agent writes them whole anew and you changed nothing, '
        'then the agent\'s stand.', () {
      expect(
        mergedText(
          read: read,
          yours: read,
          theirs: 'You walk the app.\nSay what you see.',
        ),
        'You walk the app.\nSay what you see.',
      );
    });
  });

  group('Given no instructions, read,', () {
    test('when you write some and an agent writes others, '
        'then neither stands.', () {
      expect(
        mergedText(read: '', yours: 'Be kind.', theirs: 'Be exact.'),
        isNull,
      );
    });

    test('when you write some, '
        'then they stand.', () {
      expect(mergedText(read: '', yours: 'Be kind.', theirs: ''), 'Be kind.');
    });
  });

  group('Given a reviewer on Codex at high, read,', () {
    const read = RoleFile(
      role: Role(
        name: 'reviewer',
        agent: AgentKind.codex,
        model: 'sol',
        effort: 'high',
      ),
      body: 'You review.',
      version: 'one',
    );

    test(
      'when you write in its instructions and an agent has it run on Claude, '
      'then it runs on Claude with what you wrote, as the agent\'s reading.',
      () {
        final merged = mergedFile(
          read: read,
          yours: read.copyWith(body: 'You review slowly.'),
          theirs: const RoleFile(
            role: Role(name: 'reviewer', agent: AgentKind.claude),
            body: 'You review.',
            version: 'two',
          ),
        );

        expect(
          (merged, merged?.version),
          (
            const RoleFile(
              role: Role(name: 'reviewer', agent: AgentKind.claude),
              body: 'You review slowly.',
            ),
            'two',
          ),
        );
      },
    );

    test('when you pick xhigh for it and an agent has it run on Claude, '
        'then neither stands, what it runs on being one choice.', () {
      expect(
        mergedFile(
          read: read,
          yours: read.copyWith(role: read.role.copyWith(effort: 'xhigh')),
          theirs: const RoleFile(
            role: Role(name: 'reviewer', agent: AgentKind.claude),
            body: 'You review.',
          ),
        ),
        isNull,
      );
    });

    test('when yours is written over a file an agent gave a lane, '
        'then it keeps the lane.', () {
      final over = yoursOver(
        read.copyWith(body: 'You review slowly.'),
        const RoleFile(
          role: Role(name: 'reviewer', agent: AgentKind.claude, lane: 'light'),
          body: 'You review fast.',
        ),
      );

      expect(
        over,
        const RoleFile(
          role: Role(
            name: 'reviewer',
            agent: AgentKind.codex,
            model: 'sol',
            effort: 'high',
            lane: 'light',
          ),
          body: 'You review slowly.',
        ),
      );
    });
  });

  group(
    'Given a team of an app-implementer, a server-implementer and a reviewer, read,',
    () {
      const app = TeamAgent(name: 'app-implementer', role: 'implementer');
      const server = TeamAgent(name: 'server-implementer', role: 'implementer');
      const reviewer = TeamAgent(role: 'reviewer');
      const navigator = TeamAgent(name: 'navigator', role: 'navigator');
      const read = TeamTemplate(
        name: 'build',
        coordinator: TeamAgent(role: 'coordinator'),
        members: [app, server, reviewer],
      );

      test(
        'when you leave the server-implementer out and an agent adds a navigator, '
        'then the one is out and the other in.',
        () {
          expect(
            mergedFile(
              read: read,
              yours: read.copyWith(members: const [app, reviewer]),
              theirs: read.copyWith(
                members: const [app, server, reviewer, navigator],
              ),
            ),
            read.copyWith(members: const [app, reviewer, navigator]),
          );
        },
      );

      test(
        'when you name the server-implementer api and an agent runs the reviewer on Claude, '
        'then api stands in its place, and the reviewer runs on Claude.',
        () {
          final api = server.copyWith(name: 'api');
          final onClaude = reviewer.copyWith(agent: AgentKind.claude);

          expect(
            mergedFile(
              read: read,
              yours: read.copyWith(members: [app, api, reviewer]),
              theirs: read.copyWith(members: [app, server, onClaude]),
            ),
            read.copyWith(members: [app, api, onClaude]),
          );
        },
      );

      test('when you add a navigator and an agent leaves the reviewer out, '
          'then the navigator is in and the reviewer out.', () {
        expect(
          mergedFile(
            read: read,
            yours: read.copyWith(
              members: const [app, server, reviewer, navigator],
            ),
            theirs: read.copyWith(members: const [app, server]),
          ),
          read.copyWith(members: const [app, server, navigator]),
        );
      });

      test('when you run the reviewer at max and an agent leaves it out, '
          'then neither stands.', () {
        expect(
          mergedFile(
            read: read,
            yours: read.copyWith(
              members: [
                app,
                server,
                reviewer.copyWith(effort: 'max'),
              ],
            ),
            theirs: read.copyWith(members: const [app, server]),
          ),
          isNull,
        );
      });

      test('when you leave the reviewer out and an agent runs it at max, '
          'then neither stands.', () {
        expect(
          mergedFile(
            read: read,
            yours: read.copyWith(members: const [app, server]),
            theirs: read.copyWith(
              members: [
                app,
                server,
                reviewer.copyWith(effort: 'max'),
              ],
            ),
          ),
          isNull,
        );
      });

      test('when you run the coordinator on Codex and an agent on Claude, '
          'then neither stands.', () {
        expect(
          mergedFile(
            read: read,
            yours: read.copyWith(
              coordinator: read.coordinator.copyWith(agent: AgentKind.codex),
            ),
            theirs: read.copyWith(
              coordinator: read.coordinator.copyWith(agent: AgentKind.claude),
            ),
          ),
          isNull,
        );
      });

      test('when you run the reviewer, which names no agent, on Codex, '
          'then its file says something else until it is written.', () {
        expect(
          saysTheSame(
            read.copyWith(
              members: [
                app,
                server,
                reviewer.copyWith(agent: AgentKind.codex),
              ],
            ),
            read,
          ),
          isFalse,
        );
      });
    },
  );
}
