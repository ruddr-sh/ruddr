import 'package:ruddr_client/message_words.dart' show writtenMentions;

/// [words], yours or an agent's, as GitHub gets them in a post for a
/// project (L645; `ProjectService.gitHubWords`): each file picked in them
/// named by its path in its project, never by where it is on this computer,
/// and each chat mentioned by its name alone.
/// Words it gave come back from it as they are, so that what was drafted,
/// shown and then posted through it reads the same each time.
typedef GitHubWords = Future<String> Function(String words);

/// A file, or a folder, picked with `#` in a box, as its words write it out:
/// by its whole path on this computer, `#/home/you/code/harbor/lib/x.dart`,
/// or in quotes where the path holds a space (shortcuts.md). Its path is the
/// first group where quoted, else the second, which ends before a stop or a
/// closing mark, before Markdown's own, and where the next one picked
/// starts. It's one wherever it stands, against a word or a link too: what
/// comes before it never makes the path less yours.
final _picked = RegExp(
  r'#(?:"(/[^"\n]+)"|(/(?:(?!#"?/)[^\s"`*])+(?<![.,;:!?)\]])))',
);

/// [words] with each chat mentioned in them, `@Search (chat 12)`, by its
/// name alone, as GitHub would read `@Search` as a person there and tell
/// them of it, a login you typed, `@octocat`, staying; and each file picked
/// in them written as code, `lib/x.dart`, by the name [nameOf] gives its
/// whole path; one it gives none stays as it's written, as
/// `#/components/schemas/Pet` does, a path of no computer.
Future<String> wordsOnGitHub(
  String written,
  Future<String?> Function(String path) nameOf,
) async {
  final words = written.replaceAllMapped(writtenMentions, (match) => match[1]!);
  if (!words.contains('#')) return words;
  final out = StringBuffer();
  var at = 0;
  for (final match in _picked.allMatches(words)) {
    final name = await nameOf(match[1] ?? match[2]!);
    if (name == null) continue;
    out
      ..write(words.substring(at, match.start))
      ..write('`$name`');
    at = match.end;
  }
  return (out..write(words.substring(at))).toString();
}
