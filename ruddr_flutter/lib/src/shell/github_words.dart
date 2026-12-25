import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_client/message_words.dart' show writtenMentions;

import '../backend/backend.dart';
import '../model/project.dart';

/// Words as GitHub gets them in a post for a project ([Backend.gitHubWords];
/// L645), by the project and the words: asked once for each while something
/// shows them.
final gitHubWordsProvider = FutureProvider.autoDispose
    .family<String, (ProjectId, String)>(
      (ref, at) => ref.watch(backendProvider).gitHubWords(at.$1, at.$2),
      retry: (_, _) => null,
    );

/// Whether GitHub gets [words] otherwise than they're written
/// ([Backend.gitHubWords]): they may hold a file picked with `#`, which its
/// whole path on the server's computer writes out, or a chat you mentioned.
bool gitHubReadsOtherwise(String words) =>
    _picked.hasMatch(words) || writtenMentions.hasMatch(words);
final _picked = RegExp('#"?/');

/// Says that the words of the boxes under it go to GitHub, on [project]'s
/// repository (L645; github.md, *Post shows what leaves*): a file picked in
/// one is drawn as GitHub gets it, by its path in its project, in its chip,
/// in Preview and on its way alike, so that nothing changes as you press
/// Post. With no [project], as on a box's Note side, they're drawn as
/// anywhere.
class WordsForGitHub extends InheritedTheme {
  const WordsForGitHub({
    super.key,
    required this.project,
    required super.child,
  });

  final ProjectId? project;

  @override
  Widget wrap(BuildContext context, Widget child) =>
      WordsForGitHub(project: project, child: child);

  /// The project whose repository the words at [context] go to; null for
  /// words that stay here.
  static ProjectId? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<WordsForGitHub>()?.project;

  /// [words] as they're drawn at [context]: as GitHub gets them where they
  /// go there, else as they are. Null until the server said, for words it
  /// gets otherwise; as they are when the server can't.
  static String? drawn(BuildContext context, WidgetRef ref, String words) {
    final project = of(context);
    if (project == null || !gitHubReadsOtherwise(words)) return words;
    final said = ref.watch(gitHubWordsProvider((project, words)));
    return said.hasError ? words : said.value;
  }

  @override
  bool updateShouldNotify(WordsForGitHub oldWidget) =>
      oldWidget.project != project;
}
