import 'package:ruddr_server/src/agents/left_out.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

/// What a role's agents leave out on Claude (S121, SPEC §8.1, §19): its
/// skills off and its tools denied in the hooks' settings, passed whole,
/// and its connectors out of the environment.
void main() {
  const settings = {
    'hooks': {'SessionStart': <Object?>[]},
    'statusLine': {'type': 'command', 'command': 'statusline.sh'},
    'permissions': {
      'allow': ['Bash(ruddr agent:*)'],
    },
  };

  test(
    'Given a role on Claude leaving out dataviz and pdf, Workflow and Artifact, and the connectors, '
    'when the hooks\' settings are merged with it, '
    'then they are the hooks\' whole, with the two skills off and the two tools denied.',
    () {
      final leftOut = LeftOut.of(
        AgentRole(
          name: 'implementer',
          agent: AgentKind.claude,
          skillsOff: ['dataviz', 'pdf'],
          toolsOff: ['Workflow', 'Artifact'],
          connectorsOff: true,
        ),
        AgentKind.claude,
      );

      expect(leftOut.settingsWith(settings), {
        'hooks': {'SessionStart': <Object?>[]},
        'statusLine': {'type': 'command', 'command': 'statusline.sh'},
        'permissions': {
          'allow': ['Bash(ruddr agent:*)'],
          'deny': ['Workflow', 'Artifact'],
        },
        'skillOverrides': {'dataviz': 'off', 'pdf': 'off'},
      });
    },
  );

  test(
    'Given hooks\' settings that deny Workflow and turn loop off already, '
    'when they are merged with a role leaving out Workflow, Artifact and dataviz, '
    'then each is named once, after what the settings held.',
    () {
      const LeftOut leftOut = LeftOut(
        skills: ['dataviz'],
        tools: ['Workflow', 'Artifact'],
      );

      final merged = leftOut.settingsWith({
        'permissions': {
          'deny': ['Workflow'],
        },
        'skillOverrides': {'loop': 'off'},
      });

      expect(merged, {
        'permissions': {
          'deny': ['Workflow', 'Artifact'],
        },
        'skillOverrides': {'loop': 'off', 'dataviz': 'off'},
      });
    },
  );

  test(
    'Given a role on Claude leaving out the connectors alone, '
    'when what its launch leaves out is read, '
    'then its settings stay the hooks\' file and its environment turns the connectors off.',
    () {
      final leftOut = LeftOut.of(
        AgentRole(
          name: 'implementer',
          agent: AgentKind.claude,
          connectorsOff: true,
        ),
        AgentKind.claude,
      );

      expect(
        [leftOut.changesSettings, leftOut.env],
        [
          false,
          {'ENABLE_CLAUDEAI_MCP_SERVERS': 'false'},
        ],
      );
    },
  );

  test(
    'Given a role leaving out dataviz, Workflow and the connectors, '
    'when its agent launches on Codex, '
    'then it leaves out nothing, as Codex has no such settings.',
    () {
      final leftOut = LeftOut.of(
        AgentRole(
          name: 'reviewer',
          agent: AgentKind.codex,
          skillsOff: ['dataviz'],
          toolsOff: ['Workflow'],
          connectorsOff: true,
        ),
        AgentKind.codex,
      );

      expect([leftOut.isEmpty, leftOut.hash], [true, null]);
    },
  );

  test(
    'Given no role, '
    'when what a Claude launch leaves out is read, '
    'then it is nothing, with no hash.',
    () {
      final leftOut = LeftOut.of(null, AgentKind.claude);

      expect([leftOut.isEmpty, leftOut.hash], [true, null]);
    },
  );

  group(
    'Given what a role leaves out, the same with its names in another order, and the same with one tool more,',
    () {
      const first = LeftOut(skills: ['dataviz', 'pdf'], tools: ['Workflow']);
      const reordered = LeftOut(
        skills: ['pdf', 'dataviz'],
        tools: ['Workflow'],
      );
      const more = LeftOut(
        skills: ['dataviz', 'pdf'],
        tools: ['Workflow', 'Artifact'],
      );

      group('when their hashes are read,', () {
        late List<String?> hashes;

        setUpAll(() {
          hashes = [first.hash, reordered.hash, more.hash];
        });

        test('then the first two hash alike.', () {
          expect(hashes[1], hashes[0]);
        });

        test('then the one with a tool more hashes otherwise.', () {
          expect(hashes[2], isNot(hashes[0]));
        });
      });
    },
  );
}
