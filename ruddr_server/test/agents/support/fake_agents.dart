import 'dart:io';

import 'package:hc_client/testing.dart' show ScratchCore;

/// Stand-ins for `claude` and `codex` on the PATH of [core]'s login shells:
/// the scratch HOME's `.profile` puts `$HOME/bin` first, as the owner's puts
/// `~/.local/bin` (D12).
///
/// The talking one records its arguments, each ended by a NUL, in
/// `$HOME/<name>.args`, runs
/// the SessionStart hook its `--settings` names, as Claude Code does, reports
/// `idle` through OSC 7501, then works on each line it reads and reports
/// `done`. The silent one reports nothing, like an agent stuck on a dialog.
Future<void> installFakeAgents(
  ScratchCore core, {
  required String talking,
  String? silent,
}) async {
  final bin = await Directory('${core.home}/bin').create();
  await File('${core.home}/.profile').writeAsString(
    'PATH="\$HOME/bin:${File(core.hcBinary).parent.path}:\$PATH"\n',
  );
  await _script('${bin.path}/$talking', r'''
#!/bin/sh
printf '%s\0' "$@" > "$HOME/$(basename "$0").args"
settings=""
while [ $# -gt 0 ]; do
  case "$1" in
    --settings) settings="$2"; shift 2 ;;
    *) shift ;;
  esac
done
if [ -n "$settings" ]; then
  hook=$(jq -r '.hooks.SessionStart[0].hooks[0].command' "$settings")
  printf '{"session_id":"s-1","transcript_path":"%s/s-1.jsonl","source":"startup"}' \
    "$HOME" | sh -c "$hook"
fi
printf '\033]7501;state=idle\007'
while IFS= read -r line; do
  printf '\033]7501;state=working\007'
  sleep 0.3
  printf 'got: %s\n' "$line"
  printf '\033]7501;state=done\007'
done
''');
  if (silent != null) {
    await _script('${bin.path}/$silent', '#!/bin/sh\nexec sleep 300\n');
  }
}

Future<void> _script(String path, String text) async {
  await File(path).writeAsString(text);
  await Process.run('chmod', ['+x', path]);
}
