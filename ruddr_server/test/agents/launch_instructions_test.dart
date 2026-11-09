import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

/// A role's body as its agent's own instructions (SPEC §19): Claude's
/// appended system prompt, Codex's developer instructions, at any launch.
void main() {
  group('Given a role\'s body of two paragraphs,', () {
    const body = 'You review this chat\'s work.\n\nSay what you checked.';

    test(
      'when Claude\'s recipe resumes a session with it, '
      'then argv appends it to Claude\'s system prompt, ahead of the resume.',
      () {
        final recipe = LaunchRecipe.forAgent(
          kind: AgentKind.claude,
          chatId: 12,
          hooksDirectory: '/srv/ruddr/hooks',
          model: 'haiku',
          session: '0b0e5d9c-1717-4a1a-8a1a-000000000001',
          instructions: body,
        );

        expect(recipe.argv.sublist(3), [
          'claude',
          '--settings',
          '/srv/ruddr/hooks/claude-settings.json',
          '--plugin-dir',
          '/srv/ruddr/hooks/plugin',
          '--model',
          'haiku',
          '--append-system-prompt',
          body,
          '--resume',
          '0b0e5d9c-1717-4a1a-8a1a-000000000001',
        ]);
      },
    );

    test(
      'when Codex\'s recipe resumes a thread with it, '
      'then argv gives it as Codex\'s developer instructions, a TOML string, ahead of the resume.',
      () {
        final recipe = LaunchRecipe.forAgent(
          kind: AgentKind.codex,
          chatId: 12,
          hooksDirectory: '/srv/ruddr/hooks',
          session: '0b0e5d9c-2020-4a1a-8a1a-000000000001',
          instructions: body,
        );

        expect(recipe.argv.sublist(3), [
          'codex',
          '--no-daemon',
          '-c',
          'check_for_update_on_startup=false',
          '-c',
          r'''developer_instructions="You review this chat's work.\n\nSay what you checked."''',
          'resume',
          '0b0e5d9c-2020-4a1a-8a1a-000000000001',
        ]);
      },
    );
  });

  group('Given Codex for chat 12,', () {
    String developerInstructions(String body) => LaunchRecipe.forAgent(
      kind: AgentKind.codex,
      chatId: 12,
      hooksDirectory: '/srv/ruddr/hooks',
      instructions: body,
    ).argv.last;

    test(
      'when its instructions hold quotes, a backslash, a tab and a carriage return, '
      'then each is escaped in the TOML string.',
      () {
        expect(
          developerInstructions('Say "done" in C:\\work\tthen\r\nstop.'),
          r'developer_instructions="Say \"done\" in C:\\work\tthen\r\nstop."',
        );
      },
    );

    test(
      'when its instructions hold a control character, '
      'then it goes as a unicode escape.',
      () {
        expect(
          developerInstructions('Ring \u0007 and \u007f.'),
          r'developer_instructions="Ring \u0007 and \u007f."',
        );
      },
    );

    test(
      'when its instructions read as a TOML number, '
      'then they still go as a string.',
      () {
        expect(developerInstructions('42'), 'developer_instructions="42"');
      },
    );

    test(
      'when its instructions are past ASCII, '
      'then they go as they are.',
      () {
        expect(
          developerInstructions('Écris en français — merci.'),
          'developer_instructions="Écris en français — merci."',
        );
      },
    );
  });
}
