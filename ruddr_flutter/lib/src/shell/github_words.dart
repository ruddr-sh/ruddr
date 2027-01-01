import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_client/message_words.dart' show writtenMentions;

import '../backend/backend.dart';
import '../model/project.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/fold.dart';
import '../widgets/tip.dart';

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
/// anywhere. Where they go to another [repository] than the project's, as to a pull
/// request's, Preview's numbers are of that one (L772).
class WordsForGitHub extends InheritedTheme {
  const WordsForGitHub({
    super.key,
    required this.project,
    this.repository,
    required super.child,
  });

  final ProjectId? project;

  /// As `owner/name`; null for the project's own.
  final String? repository;

  @override
  Widget wrap(BuildContext context, Widget child) =>
      WordsForGitHub(project: project, repository: repository, child: child);

  /// The project whose repository the words at [context] go to; null for
  /// words that stay here.
  static ProjectId? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<WordsForGitHub>()?.project;

  /// The repository they go to, where it's said apart from the project's.
  static String? repositoryOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<WordsForGitHub>()?.repository;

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
      oldWidget.project != project || oldWidget.repository != repository;
}

/// Your home folder on the server's computer, in each way its paths are
/// written ([Backend.homeFolders]; L649), read as a place that posts opens;
/// none from a server that doesn't say.
final homeFoldersProvider = FutureProvider.autoDispose<List<String>>(
  (ref) => ref.watch(backendProvider).homeFolders(),
  retry: (_, _) => null,
);

/// The first path in [words] that names one of [homes], or something in it,
/// as it's written there, up to the mark that ends its sentence: whatever
/// its case, with either slash, as Windows takes both; null with none.
///
/// It counts right after a flag, as in a compiler's `-I/home/you/include`,
/// after the dash of a line that a diff removed, in a `file://` link, its
/// computer named or not, and under Windows' names for WSL,
/// `\\wsl.localhost\Ubuntu\home\you` and `\\wsl$\…`, read with them (L680).
/// One inside another path, as `/backup/home/you`, is no folder of yours,
/// and a file picked with `#` never is: GitHub gets it by its name
/// ([Backend.gitHubWords]).
String? homeFolderIn(String words, List<String> homes) {
  if (homes.isEmpty) return null;
  const slash = r'(?:/|\\\\?)';
  final named = [
    for (final home in homes)
      home.split(RegExp(r'[/\\]')).map(RegExp.escape).join(slash),
  ].join('|');
  const starts = r'(?<![\p{L}\p{N}_.~-]|#|#")';
  const afterFlag = r'(?<=(?<![\p{L}\p{N}_.~/\\-])--?[a-z]*)';
  const inLink = r'(?<=file://[^\s/\\]+)';
  const underWsl =
      r'(?<=([/\\]{1,4}wsl(?:\.localhost|\$)[/\\]{1,2}[\p{L}\p{N}_.-]+))';
  // What stands before a path is read only where one of [homes] does, so
  // that long words with none are read through once.
  final path = RegExp(
    '(?=$named)(?:$underWsl|$starts|$afterFlag|$inLink)(?:$named)'
    r'(?![\p{L}\p{N}_-]|\.[\p{L}\p{N}])'
    r'''(?:[/\\][^\s"`*<>|]*(?<![.,;:!?)\]}']))?''',
    caseSensitive: false,
    unicode: true,
  ).firstMatch(words);
  return path == null ? null : '${path[1] ?? ''}${path[0]}';
}

/// Says, over the buttons of a place that posts on GitHub, that [words], as
/// they'd go, name a folder on your computer (L649; [homeFolderIn]): the
/// first path that does, its start on the line's one row, whole on hover,
/// and on a tap on the phone. It stops nothing. It opens in and folds away
/// with [gap] under it as they come to name one and no longer do.
class NamesYourFolder extends ConsumerWidget {
  const NamesYourFolder({
    super.key,
    required this.words,
    required this.gap,
    this.size = FontSizes.s,
  });

  final String words;

  /// The room between it and the buttons.
  final double gap;

  /// How large its words are, as those of its place's other notes.
  final double size;

  /// What it says, before the path.
  static const label = 'This names a folder on your PC:';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final homes = ref.watch(homeFoldersProvider).value ?? const [];
    return Fold(
      fades: true,
      child: switch (homeFolderIn(words, homes)) {
        final path? => Padding(
          padding: EdgeInsets.only(bottom: gap),
          child: Tip(
            tip: path,
            onPhoneTap: true,
            excludeFromSemantics: true,
            child: Text(
              '$label $path',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: size, color: Palette.of(context).ink3),
            ),
          ),
        ),
        null => null,
      },
    );
  }
}
