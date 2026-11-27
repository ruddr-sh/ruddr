import 'package:ruddr_server/src/agents/left_out.dart';
import 'package:ruddr_server/src/claude/claude_left_out.dart';
import 'package:ruddr_server/src/codex/codex_left_out.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

/// What a role's agents leave out (S121, S124, SPEC §8.1, §19): on
/// Claude, its skills off and its tools denied in the hooks' settings,
/// passed whole, and its connectors out of the environment; on Codex, its
/// skills, connectors and features, and no tools.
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
    'Given a role leaving out dataviz, Workflow, the connectors, and the features plugins and image_generation, '
    'when its agent launches on Codex, '
    'then it leaves out dataviz, the connectors and the two features, but not Workflow, as Codex has no switch for one tool.',
    () {
      final leftOut = LeftOut.of(
        AgentRole(
          name: 'reviewer',
          agent: AgentKind.codex,
          skillsOff: ['dataviz'],
          toolsOff: ['Workflow'],
          connectorsOff: true,
          featuresOff: ['plugins', 'image_generation'],
        ),
        AgentKind.codex,
      );

      expect(
        [leftOut.skills, leftOut.tools, leftOut.connectors, leftOut.features],
        [
          ['dataviz'],
          <String>[],
          true,
          ['plugins', 'image_generation'],
        ],
      );
    },
  );

  test(
    'Given a role on Codex whose features-off names plugins, Plugins and apps=true, '
    'when what its agents leave out is read, '
    'then its features are plugins alone, as the other two aren\'t a feature\'s names.',
    () {
      final leftOut = LeftOut.of(
        AgentRole(
          name: 'reviewer',
          agent: AgentKind.codex,
          featuresOff: ['plugins', 'Plugins', 'apps=true'],
        ),
        AgentKind.codex,
      );

      expect(leftOut.features, ['plugins']);
    },
  );

  test(
    'Given a role on Codex leaving out the connectors and the features apps and plugins, '
    'when the features its launch turns off are read, '
    'then they are apps, then plugins, each once.',
    () {
      final leftOut = LeftOut.of(
        AgentRole(
          name: 'reviewer',
          agent: AgentKind.codex,
          connectorsOff: true,
          featuresOff: ['apps', 'plugins'],
        ),
        AgentKind.codex,
      );

      expect(leftOut.codexFeatures, ['apps', 'plugins']);
    },
  );

  test(
    'Given a role leaving out the feature plugins alone, '
    'when its agent launches on Claude, '
    'then it leaves out nothing, with no hash, as Claude takes no features.',
    () {
      final leftOut = LeftOut.of(
        AgentRole(
          name: 'implementer',
          agent: AgentKind.claude,
          featuresOff: ['plugins'],
        ),
        AgentKind.claude,
      );

      expect([leftOut.isEmpty, leftOut.hash], [true, null]);
    },
  );

  test(
    'Given a role on Claude leaving out dataviz and pdf, and Workflow, '
    'when the hash its chat keeps is read, '
    'then it is the one S121 kept, so no Claude chat reads as changed.',
    () {
      final leftOut = LeftOut.of(
        AgentRole(
          name: 'implementer',
          agent: AgentKind.claude,
          skillsOff: ['pdf', 'dataviz'],
          toolsOff: ['Workflow'],
        ),
        AgentKind.claude,
      );

      expect(
        leftOut.hash,
        '7768c8e2a4fbab1cb6f33be2cad191c97c804793608d76dec418931adfe0c078',
      );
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

  test(
    'Given what a Codex role leaves out, dataviz, and the same with the feature plugins more, '
    'when their hashes are read, '
    'then they hash otherwise.',
    () {
      const first = LeftOut(skills: ['dataviz']);
      const more = LeftOut(skills: ['dataviz'], features: ['plugins']);

      expect(more.hash, isNot(first.hash));
    },
  );
}
