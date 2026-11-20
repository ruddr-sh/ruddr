import 'dart:io';

import 'package:hc_client/testing.dart' show ScratchCore;

/// Waits until [condition] holds, for up to 30 s: hooks start `jq` and `hc`.
Future<void> waitFor(bool Function() condition) async {
  final deadline = DateTime.now().add(const Duration(seconds: 30));
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) {
      throw StateError('the condition never held');
    }
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

/// A stand-in for `claude` on [core]'s login shell's PATH. It reports
/// `idle` through OSC 7501, then for each line `<name> <timeout> <command>`
/// it reads, blocks on a permission for Bash on the command as Claude Code
/// does, runs the `PermissionRequest` hook its `--settings` names with that
/// request and `RUDDR_APPROVAL_TIMEOUT=<timeout>`, and keeps its output in
/// `$HOME/<name>.decision`. When the hook gives no decision it shows its own
/// dialog and reads one key, kept as `dialog:` and the key's hex.
Future<void> installFakeClaude(ScratchCore core) async {
  final bin = await Directory('${core.home}/bin').create();
  await File('${core.home}/.profile').writeAsString(
    'PATH="\$HOME/bin:${File(core.hcBinary).parent.path}:\$PATH"\n',
  );
  final claude = File('${bin.path}/claude');
  await claude.writeAsString(r'''
#!/bin/sh
settings=""
while [ $# -gt 0 ]; do
  case "$1" in
    --settings) settings="$2"; shift 2 ;;
    *) shift ;;
  esac
done
hook=$(jq -r '.hooks.PermissionRequest[0].hooks[0].command' "$settings")
printf '\033]7501;state=idle\007'
while IFS= read -r line; do
  name=${line%% *}; rest=${line#* }
  wait=${rest%% *}; cmd=${rest#* }
  printf '\033]7501;state=working\007'
  msg=$(printf 'approve Bash: %s' "$cmd" | base64 | tr -d '\n')
  printf '\033]7501;state=blocked:kind=permission:msg=%s\007' "$msg"
  printf 'Bash command\n  %s\nDo you want to proceed?\n' "$cmd"
  decision=$(jq -cn --arg c "$cmd" '{tool_name: "Bash", tool_input: {command: $c}}' \
    | RUDDR_APPROVAL_TIMEOUT="$wait" sh -c "$hook")
  if [ -z "$decision" ]; then
    stty raw -echo
    key=$(dd bs=1 count=1 2>/dev/null | od -An -tx1 | tr -d ' \n')
    stty sane
    decision="dialog:$key"
  fi
  printf '%s\n' "$decision" > "$HOME/$name.decision"
  printf '\033]7501;state=working\007'
  sleep 0.2
  printf '\033]7501;state=done\007'
done
''');
  await Process.run('chmod', ['+x', claude.path]);
}
