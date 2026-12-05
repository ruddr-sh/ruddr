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
    // A state of a page's drawing at a capture's size and theme (L305):
    // its page a topic, or a file, named by its path; drawn in the
    // server's Chromium, which takes a few seconds.
    action(
      'shot',
      const ArgumentShape(
        positional: ['page', 'address', 'capture'],
        options: {'on': CliOption.value, 'out': CliOption.value},
        intermixed: true,
      ),
      (client, token, args) {
        final page = args[0];
        final isFile = page.contains('/') || page.contains('.');
        return client.pages.shot(
          token,
          args[1],
          File(args[2]).absolute.path,
          topic: isFile ? null : page,
          file: isFile ? File(page).absolute.path : null,
          on: args.value('on'),
          out: switch (args.value('out')) {
            final out? => File(out).absolute.path,
            null => null,
          },
        );
      },
      timeout: (_) => const Duration(minutes: 2),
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
          await context.textOf(file),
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

  @override
  String get name => 'page';
}
