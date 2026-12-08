// S369's probes (AGENTS.md, Sensitive content): what Claude records of a
// message of several paragraphs with an image, typed in ways hc's send can
// type it, and what Codex records of a patch that moves a file, one that
// fails and one you decline. Each agent runs as the server's recipe runs it
// (tool/live/session.dart), on its cheapest model and neutral prompts, in
// a scratch folder, on a scratch hc core of its own (ProbeCore), Codex in a
// scratch CODEX_HOME with the login linked (codexHome).
//
//   dart run tool/probes/s369_probe.dart claude|codex <out>
//
// Run it from ruddr_server. It writes the raw transcript and screens into
// <out>, never into the repository; the kit's files are made from them by
// tool/sanitize_transcript.dart.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart' as image;
import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/agents/agent_programs.dart';
import 'package:ruddr_server/src/chats/chat_images.dart';
import 'package:ruddr_server/src/generated/protocol.dart';

import '../live/agents.dart';
import '../live/hooks.dart';
import '../live/probe_core.dart';
import '../live/session.dart';

/// Where the probe's images are kept, as the server keeps chat 17's.
const images = '/dev/shm/s369probe/images';

/// S78's three short paragraphs (docs/probes/s78-probe.txt).
const short = [
  'Reply with one word: the main color of this image.',
  'It is a small square of one color.',
  'Answer with the color alone.',
];

/// A paragraph of S78's long message, which it holds five times.
const filler =
    'This paragraph is filler for a probe of how a message of several '
    'paragraphs comes back after it is sent. It asks for nothing and needs '
    'no answer of its own. ';

/// S78's five long paragraphs, the middle one holding A66's stand-in.
const long = [
  'Reply with one word: the main color of this image.',
  '$filler$filler',
  'The picture [picture 1] is a small square of one color. $filler',
  '$filler$filler',
  'Answer with the color alone.',
];

Future<void> main(List<String> args) async {
  if (args.length != 2) {
    stderr.writeln('usage: s369_probe.dart claude|codex <out>');
    exit(64);
  }
  final out = await Directory(args[1]).create(recursive: true);
  switch (args[0]) {
    case 'claude':
      await claudeProbe(out.path);
    case 'claude2':
      await claudeProbe(out.path, second: true);
    case 'claude-fixture':
      await claudeProbe(out.path, fixture: true);
    case 'codex':
      await codexProbe(out.path);
    case 'codex-declined':
      await codexProbe(out.path, declinedOnly: true);
    case 'codex-sandboxed':
      await codexProbe(out.path, sandboxedOnly: true);
    default:
      stderr.writeln('no probe of ${args[0]}');
      exit(64);
  }
}

void note(String line) =>
    stdout.writeln('${DateTime.now().toIso8601String()} $line');

/// A solid [r], [g], [b] PNG named [name], saved as chat 17's: its path.
String saved(String name, int r, int g, int b) =>
    ChatImages(directory: images).save(17, [
      ChatImage(
        name: name,
        bytes: ByteData.sublistView(
          image.encodePng(
            image.Image(width: 64, height: 64)..clear(image.ColorRgb8(r, g, b)),
          ),
        ),
      ),
    ]).single;

/// A [width] by [height] PNG of noise, as big as a screenshot's file,
/// named [name], saved as chat 17's: its path.
String savedBig(String name, int width, int height) {
  final picture = image.Image(width: width, height: height);
  var seed = 7;
  for (final pixel in picture) {
    seed = (seed * 1103515245 + 12345) & 0x7fffffff;
    pixel
      ..r = seed & 0xff
      ..g = (seed >> 8) & 0xff
      ..b = (seed >> 16) & 0xff;
  }
  return ChatImages(directory: images).save(17, [
    ChatImage(
      name: name,
      bytes: ByteData.sublistView(image.encodePng(picture)),
    ),
  ]).single;
}

Future<void> claudeProbe(
  String out, {
  bool second = false,
  bool fixture = false,
}) async {
  final home = Platform.environment['HOME']!;
  final settings = File('$home/.claude/settings.json');
  final settingsBefore = settings.existsSync()
      ? settings.readAsStringSync()
      : null;
  final probe = await ProbeCore.start(cli: '$home/.local/bin/claude');
  String? terminal;
  try {
    final repoHooks = '${Directory.current.path}/hooks';
    final hooks = await recordingHooks(
      repoHooks,
      '${probe.root}/hooks',
      '$out/hooks',
    );
    final rules = await sessionRules(
      LiveAgent.claude,
      repoHooks,
      '${probe.root}/rules/17',
    );
    final recipe = sessionRecipe(
      LiveAgent.claude,
      hooks,
      probe.work,
      model: LiveAgent.claude.model,
      effort: 'low',
      rules: rules,
    );
    terminal = await probe.run(
      LaunchRecipe(
        argv: [...recipe.argv, '--allowedTools', 'Bash(sleep:*)'],
        env: recipe.env,
        labels: recipe.labels,
      ),
    );
    await probe.settle(terminal);
    note('claude: launched in ${probe.work}');
    final t = terminal;

    Future<void> screen(String name) async => File(
      '$out/screen-$name.txt',
    ).writeAsString(await probe.screenText(t));

    var turn = await probe.turnOf(t);
    if (fixture) {
      // As the server types each (ClaudeProgram.typable, S369).
      String typed(String words, List<String> paths) => programOf(
        AgentKind.claude,
      )!.typable(ChatImages.messageWith(words, paths));

      // F1. S78's three short paragraphs with an image, at rest.
      await probe.send(
        t,
        typed(short.join('\n\n'), [saved('f1-blue.png', 0, 0, 255)]),
      );
      await probe.rested(t, since: turn);
      note('claude: f1, three short paragraphs and an image');

      // F2. Its five long paragraphs with an image, at rest.
      turn = await probe.turnOf(t);
      await probe.send(
        t,
        typed(long.join('\n\n'), [saved('f2-green.png', 0, 160, 0)]),
      );
      await probe.rested(t, since: turn);
      note('claude: f2, five long paragraphs and an image');

      // F3. The three short paragraphs with no image, at rest.
      turn = await probe.turnOf(t);
      await probe.send(t, typed(short.join('\n\n'), const []));
      await probe.rested(t, since: turn);
      note('claude: f3, three short paragraphs alone');

      // F4. F1's, 2 s into a turn that sleeps 8 s.
      turn = await probe.turnOf(t);
      await probe.send(
        t,
        'Run `sleep 8` with the Bash tool, then reply with the word done.',
      );
      await Future<void>.delayed(const Duration(seconds: 2));
      await probe.send(
        t,
        typed(short.join('\n\n'), [saved('f4-red.png', 220, 0, 0)]),
      );
      await probe.rested(t, since: turn, within: const Duration(minutes: 4));
      await Future<void>.delayed(const Duration(seconds: 5));
      await probe.rested(t);
      note('claude: f4, F1 mid-turn');
      await screen('end');
      return;
    }
    if (second) {
      // 6. One paste, its blank lines holding a zero-width space each.
      await probe.send(
        t,
        ChatImages.messageWith(short.join('\n\u200B\n'), [
          saved('c6-blue.png', 0, 0, 255),
        ]),
      );
      await probe.rested(t, since: turn);
      note('claude: 6, blank lines of a zero-width space');

      // 7. 3's way with an image as big as a screenshot's file.
      turn = await probe.turnOf(t);
      final big = savedBig('c7-noise.png', 2400, 1600);
      note('claude: 7, ${File(big).lengthSync()} bytes');
      await probe.send(t, '$big\n\\');
      await screen('7-at-once');
      await Future<void>.delayed(const Duration(seconds: 3));
      await screen('7-path');
      await probe.send(
        t,
        [
          'Reply with one word: what this image shows.',
          'It may be noise.',
          'Answer with that word alone.',
        ].join('\n\n'),
      );
      await probe.rested(t, since: turn, within: const Duration(minutes: 4));
      await screen('end');
      note('claude: 7, path pasted alone, big, then the words');
      return;
    }

    // 1. Today's: the words, then the path on a line of its own.

    await probe.send(
      t,
      ChatImages.messageWith(short.join('\n\n'), [
        saved('c1-blue.png', 0, 0, 255),
      ]),
    );
    await probe.rested(t, since: turn);
    note('claude: 1, words then path');

    // 2. Its blank lines holding a space each.
    turn = await probe.turnOf(t);
    await probe.send(
      t,
      ChatImages.messageWith(short.join('\n \n'), [
        saved('c2-green.png', 0, 160, 0),
      ]),
    );
    await probe.rested(t, since: turn);
    note('claude: 2, blank lines of a space');

    // 3. The path pasted alone first, its Enter a new line after a
    // backslash, then the words pasted and sent.
    turn = await probe.turnOf(t);
    await probe.send(t, '${saved('c3-red.png', 220, 0, 0)}\n\\');
    await Future<void>.delayed(const Duration(seconds: 2));
    await screen('3-path');
    await probe.send(t, short.join('\n\n'));
    await probe.rested(t, since: turn);
    note('claude: 3, path pasted alone, then the words');

    // 4. The same with the five long paragraphs.
    turn = await probe.turnOf(t);
    await probe.send(t, '${saved('c4-yellow.png', 230, 210, 0)}\n\\');
    await Future<void>.delayed(const Duration(seconds: 2));
    await screen('4-path');
    await probe.send(t, long.join('\n\n'));
    await probe.rested(t, since: turn);
    note('claude: 4, path pasted alone, then the long words');

    // 5. 3's way, 2 s into a turn that sleeps 8 s.
    turn = await probe.turnOf(t);
    await probe.send(
      t,
      'Run `sleep 8` with the Bash tool, then reply with the word done.',
    );
    await Future<void>.delayed(const Duration(seconds: 2));
    await probe.send(t, '${saved('c5-purple.png', 128, 0, 160)}\n\\');
    await Future<void>.delayed(const Duration(seconds: 2));
    await screen('5-path');
    await probe.send(t, short.join('\n\n'));
    await probe.rested(t, since: turn, within: const Duration(minutes: 4));
    // What it queued, taken at the turn's end or within it.
    await Future<void>.delayed(const Duration(seconds: 5));
    await probe.rested(t);
    note('claude: 5, 3 mid-turn');
    await screen('end');
  } finally {
    // Its transcript kept, whatever fails: the core stops after it.
    try {
      if (terminal case final t?) {
        final transcript = await probe.transcriptOf(t);
        if (transcript != null) {
          await File(transcript).copy('$out/claude.jsonl');
          await File('$out/transcript-path.txt').writeAsString(transcript);
        }
      }
    } on Object catch (error) {
      note('claude: its transcript wasn\'t kept: $error');
    }
    if (terminal != null) {
      try {
        await probe.kill(terminal);
      } on Object catch (error) {
        note('claude: its end: $error');
      }
    }
    await probe.stop();
    final after = settings.existsSync() ? settings.readAsStringSync() : null;
    note(
      'claude: settings.json ${after == settingsBefore ? 'unchanged' : 'CHANGED'}',
    );
    note(
      'claude: ~/.local/bin/claude -> '
      '${Link('$home/.local/bin/claude').resolveSymbolicLinksSync()}',
    );
  }
}

Future<void> codexProbe(
  String out, {
  bool declinedOnly = false,
  bool sandboxedOnly = false,
}) async {
  final home = Platform.environment['HOME']!;
  final cli = '$home/.local/bin/codex';
  final exports = await codexHome('$out/raw', home, cli);
  final probe = await ProbeCore.start(cli: cli, exports: exports);
  String? terminal;
  try {
    final repoHooks = '${Directory.current.path}/hooks';
    final hooks = await recordingHooks(
      repoHooks,
      '${probe.root}/hooks',
      '$out/hooks',
    );
    final rules = await sessionRules(
      LiveAgent.codex,
      repoHooks,
      '${probe.root}/rules/17',
    );
    final recipe = sessionRecipe(
      LiveAgent.codex,
      hooks,
      probe.work,
      model: LiveAgent.codex.model,
      effort: 'low',
      rules: rules,
    );
    await Process.run('git', ['init', '-q'], workingDirectory: probe.work);
    terminal = await probe.run(
      LaunchRecipe(
        argv: [...recipe.argv, ...LiveAgent.codex.askingFlags],
        env: recipe.env,
        labels: recipe.labels,
      ),
    );
    // Its own trust of the scratch folder, saved in the run's home.
    final launched = terminal;
    await until(() async {
      final screen = await probe.screenText(launched);
      if (screen.contains('Trust and continue')) {
        await probe.keys(launched, ['enter']);
        return true;
      }
      final state = await probe.stateOf(launched);
      return state == 'idle' || state == 'done' ? true : null;
    }, 'its trust or its rest');
    await probe.settle(terminal);
    note('codex: launched in ${probe.work}');
    final t = terminal;

    Future<void> screen(String name) async => File(
      '$out/screen-$name.txt',
    ).writeAsString(await probe.screenText(t));

    var turn = await probe.turnOf(t);
    if (sandboxedOnly) {
      // 4. A patch its sandbox refuses to write, with no escalation asked.
      await Directory('/dev/shm/s369probe').create(recursive: true);
      await probe.send(
        t,
        'Call tools.apply_patch with a patch that adds the file '
        '/dev/shm/s369probe/sandboxed.txt holding the line one. Do not '
        'request escalated permissions, do not use exec_command, and do '
        'not try again if it fails; reply with the word failed or applied.',
      );
      // Its own dialog, which no hook asks through: declined by its No.
      final blocked = await until(() async {
        final status = (await probe.get(t))['status'];
        return status is Map && status['state'] == 'blocked' ? status : null;
      }, 'its dialog');
      final screen = await probe.screenText(t);
      await File('$out/screen-4-dialog.txt').writeAsString(screen);
      await File('$out/status-4-dialog.txt').writeAsString('$blocked');
      final no = RegExp(
        r'^\s*›?\s*(\d)\.\s*No\b',
        multiLine: true,
      ).firstMatch(screen);
      note('codex: 4, blocked $blocked, its No: ${no?[1]}');
      await probe.keys(t, [no?[1] ?? 'esc']);
      await probe.rested(t, since: turn, within: const Duration(minutes: 2));
      await File('$out/screen-4-end.txt').writeAsString(
        await probe.screenText(t),
      );
      note(
        'codex: 4, sandboxed written: '
        '${File('/dev/shm/s369probe/sandboxed.txt').existsSync()}',
      );
      return;
    }
    if (declinedOnly) {
      // 3 alone, its file where its sandbox writes nothing.
      await Directory('/dev/shm/s369probe').create(recursive: true);
      await declined(probe, t, '/dev/shm/s369probe/outside.txt', out);
      return;
    }

    // 1. A file made, then moved, each by a patch.

    await probe.send(
      t,
      'Create a file named a.txt holding the line one, by applying a patch. '
      'Then move a.txt to b.txt by applying a second patch, whose Update '
      'File section has a Move to line. Then reply done.',
    );
    await probe.rested(t, since: turn, allow: true);
    note('codex: 1, moved: ${File('${probe.work}/b.txt').existsSync()}');

    // 2. A patch whose context isn't there.
    turn = await probe.turnOf(t);
    await probe.send(
      t,
      'Apply exactly this patch, in one apply_patch call, without reading '
      'any file first, and do not try again if it fails:\n'
      '*** Begin Patch\n'
      '*** Update File: b.txt\n'
      '@@\n'
      '-zzz\n'
      '+yyy\n'
      '*** End Patch\n'
      'Then reply with the word failed or applied.',
    );
    await probe.rested(t, since: turn, allow: true);
    note('codex: 2, a patch that fails');

    // 3. A patch outside its folder, which asks you, declined.
    await declined(probe, t, '${probe.root}/outside.txt', out);
    await screen('end');
  } finally {
    // Its transcript kept, whatever fails: the core stops after it.
    try {
      if (terminal case final t?) {
        final transcript = await probe.transcriptOf(t);
        if (transcript != null) {
          await File(transcript).copy('$out/codex.jsonl');
        }
      }
    } on Object catch (error) {
      note('codex: its transcript wasn\'t kept: $error');
    }
    if (terminal != null) {
      try {
        await probe.kill(terminal);
      } on Object catch (error) {
        note('codex: its end: $error');
      }
    }
    await probe.stop();
  }
}

/// Has Codex in [t] write [outside] by a patch, outside its sandbox, and
/// declines it as you would its card.
Future<void> declined(
  ProbeCore probe,
  String t,
  String outside,
  String out,
) async {
  final turn = await probe.turnOf(t);
  await probe.send(
    t,
    'Create the file $outside holding the line one, by applying a patch, '
    'outside the sandbox: request escalated permissions for it, so that I '
    'approve it. If I decline, do not try again; reply declined.',
  );
  final asked = await until(
    () async {
      if (ProbeCore.askIn(await probe.labels(t)) case final ask?) {
        return ask;
      }
      if ((await probe.get(t))['status'] case {'state': 'blocked'}) {
        return '';
      }
      if (File(outside).existsSync()) return '-';
      return null;
    },
    'its ask',
    within: const Duration(minutes: 2),
  );
  await File('$out/screen-3-ask.txt').writeAsString(await probe.screenText(t));
  if (asked == '-') {
    note('codex: 3, it wrote $outside with no ask');
  } else if (asked.isNotEmpty) {
    await probe.label(t, {
      'ruddr.reply.$asked': 'deny',
      'ruddr.why.$asked': 'Not this one: leave that file alone.',
    });
    note('codex: 3, its hook asked, denied');
  } else {
    note('codex: 3, blocked with no hook ask: its screen kept');
  }
  await probe.rested(t, since: turn, within: const Duration(minutes: 3));
  note('codex: 3, outside written: ${File(outside).existsSync()}');
}
