import 'dart:io';

import 'arguments.dart';
import 'command.dart';

/// `ruddr review`: a review on your chat, as a page of it (S115;
/// review.md, Built in Ruddr).
final class ReviewCommand extends RuddrFamily {
  ReviewCommand(super.context) {
    // --branch and --repo review a local branch of any repository (S283):
    // the folder the CLI runs in is sent, which `--branch` alone reads,
    // and `--repo` goes as a full path, as `page open` sends its file.
    action(
      'open',
      ArgumentShape(
        rest: 'url',
        options: const {
          'branch': CliOption.value,
          'repo': CliOption.value,
          'base': CliOption.value,
        },
        intermixed: true,
        validate: (raw, args) {
          final local =
              args.value('branch') != null || args.value('repo') != null;
          final urls = args.tail(0);
          requireArguments(
            urls.length <= 1 &&
                (urls.isEmpty || (!local && args.value('base') == null)) &&
                (local || args.value('base') == null),
          );
        },
      ),
      (client, token, args) {
        final url = args.tail(0);
        final repo = args.value('repo');
        return client.reviews.openFor(
          token,
          url.isEmpty ? null : url.first,
          cwd: Directory.current.path,
          branch: args.value('branch'),
          repo: repo == null ? null : Directory(repo).absolute.path,
          base: args.value('base'),
        );
      },
    );
    // A branch's review that's done, as a PR's closes with its PR (S291).
    action(
      'close',
      const ArgumentShape(positional: ['topic']),
      (client, token, args) => client.reviews.closeFor(token, args[0]),
    );
  }

  @override
  String get name => 'review';
}
