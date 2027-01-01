import '../../chats/support/compaction_world.dart' show claudeReply, codexReply;
import '../../chats/support/link_lines.dart';

/// Over a megabyte of a Claude record's lines, written [at] a time, that name no
/// pull request and no issue of GitHub's (S1027) though they look as if: its
/// agent's words with other addresses there, `create` with no `gh` before it, and a
/// call that read pull request 90 of harbor-dev/harbor. A record with them is read
/// apart, by its bytes (S1050). Their ids start with [id].
List<String> claudeLookAlikes(String id, DateTime at) => [
  claudeToolUse('$id-reads', 'Bash', {
    'command': 'gh pr view 90 --json url -q .url # none to create',
  }, at),
  claudeOutput('$id-read', '$id-reads', _pull90, at),
  for (var n = 0; n < 700; n++)
    claudeReply('$id-$n', '$_words $n', at, tokens: 20000),
];

/// [claudeLookAlikes], as Codex writes them.
List<String> codexLookAlikes(String id, DateTime at) => [
  codexCommand('$id-reads', 'gh pr view 90 # none to create', _pull90, at),
  for (var n = 0; n < 700; n++) codexReply('$id-$n', '$_words $n', at),
];

const _pull90 = 'https://github.com/harbor-dev/harbor/pull/90';

/// About 1.8 KB.
final _words =
    'See https://github.com/harbor-dev/harbor/tree/main/docs, and go '
    'through it: gh can create an issue, or a pr. ${'The tide is high. ' * 95}';
