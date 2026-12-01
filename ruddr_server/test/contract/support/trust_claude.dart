import 'dart:io';

/// Writes `claude` into [folder]'s `bin`, a stand-in of Claude at its own
/// trust dialog (S226, S234, S246), and returns its path. It answers
/// `--version` with [version]; any other run reports itself blocked on a
/// permission through hc (OSC 7501), adds the folder it runs in as a line
/// of [folder]'s `ran`, then draws [screen], the dialog as hc read it on a
/// live Claude, with [drawnIn], the folder that Claude ran in, as its own.
/// Raw before it draws, so no key comes cooked, it reads each byte alone
/// and moves its pointer by Down and Up, as the terminal sends them in
/// either cursor mode, among the options of the block its pointer is in,
/// from where [screen] draws it. On Enter, it adds the option it chose as
/// a line of [folder]'s `chosen`: on "Yes, I trust this folder", it
/// reports itself idle and rests; on another, it exits 1.
Future<String> trustClaude(
  String folder, {
  required String version,
  required String screen,
  required String drawnIn,
}) async {
  if (!screen.contains(drawnIn)) {
    throw ArgumentError.value(drawnIn, 'drawnIn', 'not on its screen');
  }
  final drawn = File('$folder/screen');
  await drawn.writeAsString(
    screen.replaceAll(drawnIn, '@FOLDER@').replaceAll('\n', '\r\n'),
  );
  final claude = File('$folder/bin/claude');
  await claude.create(recursive: true);
  // Its options are the lines of the block its pointer is in, each
  // without its pointer and indent, and its pointer's line is where it
  // starts.
  await claude.writeAsString('''
#!/bin/sh
[ "\$1" = --version ] && echo "$version (Claude Code)" && exit 0
echo "\$PWD" >> '$folder/ran'
stty raw -echo
printf '\\033]7501;state=blocked:kind=permission:app=claude\\007'
sed "s#@FOLDER@#\$PWD#" '${drawn.path}'
awk -v options='$folder/options' -v start='$folder/start' '
  { sub(/\\r\$/, "") }
  /^[[:space:]]*\$/ { if (found) exit; n = 0; next }
  { line[++n] = \$0; if (index(\$0, "❯")) { found = 1; at = n } }
  END {
    for (i = 1; i <= n; i++) {
      option = line[i]
      sub(/^[[:space:]]*(❯)?[[:space:]]*/, "", option)
      print option > options
    }
    print at > start
  }' '${drawn.path}'
at=\$(cat '$folder/start')
seen=
while :; do
  seen="\$seen\$(dd bs=1 count=1 2>/dev/null | od -An -tx1 | tr -d ' \\n')"
  case \$seen in
    *1b5b42|*1b4f42) at=\$((at + 1)); seen= ;;
    *1b5b41|*1b4f41) at=\$((at - 1)); seen= ;;
    *0d) break ;;
  esac
done
chosen=\$(sed -n "\${at}p" '$folder/options')
echo "\$chosen" >> '$folder/chosen'
[ "\$chosen" = 'Yes, I trust this folder' ] || exit 1
printf '\\033]7501;state=idle:app=claude\\007'
exec cat >/dev/null
''');
  await Process.run('chmod', ['+x', claude.path]);
  return claude.path;
}
