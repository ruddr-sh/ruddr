import 'dart:convert';
import 'dart:io';

import 'scratch_core.dart';

/// A stand-in for `claude` on the PATH of [core]'s login shells, as the
/// server's tests install one: the scratch HOME's `.profile` puts `$HOME/bin`
/// first, as the owner's puts `~/.local/bin`. It records its arguments,
/// separated by NUL, in that scratch folder's `launch.args`.
///
/// It runs the SessionStart hook its `--settings` names, as Claude Code
/// does, with a transcript of its own in the folder it starts in, whose path
/// it leaves in that folder's `transcript.path`. It reports `idle` through
/// OSC 7501, then works on each line it reads, says it got it, and reports
/// `done`.
///
/// With [commands], a headless one, as the server asks a box's lists of it
/// (S230), answers its `initialize` with those commands, each by its name,
/// and the lists' other requests with no skills, then ends with its input;
/// it records nothing. Without, it answers none.
Future<void> installFakeClaude(
  ScratchCore core, {
  List<String>? commands,
}) async {
  final bin = await Directory('${core.home}/bin').create();
  await File('${core.home}/.profile').writeAsString(
    'PATH="\$HOME/bin:${File(core.hcBinary).parent.path}:\$PATH"\n',
  );
  final claude = File('${bin.path}/claude');
  final lists = commands == null
      ? ''
      : '''
case " \$* " in *" --no-session-persistence "*)
  while IFS= read -r line; do
    id=\$(printf '%s' "\$line" | jq -r '.request_id // empty')
    case \$(printf '%s' "\$line" | jq -r '.request.subtype // empty') in
      initialize) answer='${jsonEncode({
          'commands': [
            for (final name in commands) {'name': name, 'description': name},
          ],
        })}' ;;
      get_skills_dialog|reload_skills) answer='{"skills":[]}' ;;
      *) continue ;;
    esac
    printf '{"type":"control_response","response":{"subtype":"success","request_id":"%s","response":%s}}\\n' "\$id" "\$answer"
  done
  exit 0 ;;
esac
''';
  await claude.writeAsString(
    '#!/bin/sh\n$lists'
    r'''
printf '%s\000' "$@" > "$PWD/launch.args"
session="s-$$"
transcript="$PWD/$session.jsonl"
: > "$transcript"
printf '%s' "$transcript" > "$PWD/transcript.path"
settings=""
while [ $# -gt 0 ]; do
  case "$1" in
    --settings) settings="$2"; shift 2 ;;
    *) shift ;;
  esac
done
if [ -n "$settings" ]; then
  hook=$(jq -r '.hooks.SessionStart[0].hooks[0].command' "$settings")
  printf '{"session_id":"%s","transcript_path":"%s","source":"startup"}' \
    "$session" "$transcript" | sh -c "$hook"
fi
printf '\033]7501;state=idle\007'
while IFS= read -r line; do
  printf '\033]7501;state=working\007'
  sleep 0.3
  printf 'got: %s\n' "$line"
  printf '\033]7501;state=done\007'
done
''',
  );
  await Process.run('chmod', ['+x', claude.path]);
}
