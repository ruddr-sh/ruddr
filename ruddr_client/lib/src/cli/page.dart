import 'dart:io';

import 'arguments.dart';
import 'command.dart';

final class PageCommand extends RuddrFamily {
  PageCommand(super.context) {
    // The kit's template, written by the server in the chat's folder
    // (S208), which `page open` then puts on the chat.
    action(
      'new',
      const ArgumentShape(positional: ['topic']),
      (client, token, args) => client.pages.create(token, args[0]),
    );
    action(
      'open',
      ArgumentShape(
        positional: const ['file'],
        options: const {'topic': CliOption.value},
        intermixed: true,
        validate: (raw, args) => requireArguments(args.value('topic') != null),
      ),
      (client, token, args) => client.pages.open(
        token,
        File(args[0]).absolute.path,
        args.value('topic')!,
      ),
    );
    // States of a page's drawing, each at a capture's size and theme (L305):
    // its page a topic, or a file, named by its path; drawn in the
    // server's Chromium, several at once (S810).
    ownAction(
      'shot',
      ArgumentShape(
        positional: const ['page', 'address', 'capture'],
        rest: 'states',
        options: const {'on': CliOption.value, 'out': CliOption.value},
        intermixed: true,
        validate: (raw, args) => requireArguments(args.tail(1).length.isEven),
      ),
      _shoot,
    );
    // --decision publishes the version with its question (S181), read
    // from the file it names, pinned as `decision open --at` pins one, in a
    // call of its own, so a publish with none sends what it always has;
    // --answers takes the notes up to the next option.
    action(
      'publish',
      ArgumentShape(
        positional: const ['topic'],
        options: const {
          'answers': CliOption.names,
          'decision': CliOption.value,
          'at': CliOption.value,
          'on': CliOption.value,
          'from': CliOption.value,
          'several': CliOption.flag,
        },
        validate: (raw, args) => requireArguments(
          args.names('answers')?.isEmpty != true &&
              (args.value('decision') != null ||
                  (args.value('at') == null &&
                      args.value('on') == null &&
                      args.value('from') == null &&
                      !args.flag('several'))),
        ),
      ),
      (client, token, args) async => switch (args.value('decision')) {
        null => client.pages.publish(
          token,
          args[0],
          args.names('answers') ?? const [],
        ),
        final file => client.pages.publishWithDecision(
          token,
          args[0],
          args.names('answers') ?? const [],
          await context.textIn(file),
          several: args.flag('several'),
          pageAt: args.value('at'),
          pageOn: args.value('on'),
          fromNote: args.value('from'),
        ),
      },
      shown: true,
    );
    action(
      'drop',
      const ArgumentShape(positional: ['topic']),
      (client, token, args) => client.pages.drop(token, args[0]),
    );
  }

  /// `page shot`: a call for each state named with its capture, all at
  /// once. One goes to --out, or beside its capture; several, with --out,
  /// into it as a folder, each as `<section>-<state>.png`. Two that would be
  /// written to one file are refused, before any is drawn.
  Future<int> _shoot(CliArguments args) async {
    final page = args[0];
    final isFile = page.contains('/') || page.contains('.');
    final states = args.tail(1);
    final shots = [
      for (var i = 0; i < states.length; i += 2)
        (address: states[i], capture: File(states[i + 1]).absolute.path),
    ];
    final out = switch (args.value('out')) {
      final out? => File(out).absolute.path,
      null => null,
    };
    String? outOf(String address) => out == null || shots.length == 1
        ? out
        : '$out/${address.startsWith('#') ? address.substring(1) : address}.png';
    if (shots.length > 1) {
      if (out != null && out.endsWith('.png')) {
        stdout.writeln('refused: with several states, --out names a folder');
        return 1;
      }
      final taken = <String, String>{};
      for (final (:address, :capture) in shots) {
        final to = Uri.file(outOf(address) ?? capture).normalizePath().path;
        if (taken[to] case final before?) {
          stdout.writeln(
            out == null
                ? 'refused: $before and $address are both shot at $capture, so '
                      'one would replace the other: name a folder with --out'
                : 'refused: $address is there twice, so one would replace the '
                      'other in $out: shoot them in two calls',
          );
          return 1;
        }
        taken[to] = address;
      }
    }
    return context.invokeEach(
      [
        for (final (:address, :capture) in shots)
          (client, token) => client.pages.shot(
            token,
            address,
            capture,
            topic: isFile ? null : page,
            file: isFile ? File(page).absolute.path : null,
            on: args.value('on'),
            out: outOf(address),
          ),
      ],
      timeout: Duration(minutes: 1 + shots.length),
    );
  }

  @override
  String get name => 'page';
}
