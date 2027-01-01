/// A pull request or an issue on GitHub, as its address names it (S1027): its
/// [repository], as `owner/name`, its [number] there, and whether the address
/// says it's a pull request, [isPull].
typedef GitHubThing = ({String repository, int number, bool isPull});

final _address = RegExp(
  r'^https?://(?:www\.)?github\.com/'
  r'([A-Za-z0-9-]+/[A-Za-z0-9_.-]+)/(pull|issues)/([1-9][0-9]{0,9})'
  r'(?:[/?#].*)?$',
  caseSensitive: false,
);

/// The pull request or the issue that [address] opens, a page of its or a
/// comment's too, as `…/pull/41/files`; null for any other.
GitHubThing? gitHubThingAt(String address) =>
    switch (_address.firstMatch(address)) {
      final match? => (
        repository: match[1]!,
        number: int.parse(match[3]!),
        isPull: match[2]!.toLowerCase() == 'pull',
      ),
      null => null,
    };

/// What a pull request or issue [number] of [repository] is known by, whichever
/// way it's written, as `harbor/tides#41`: GitHub numbers the two together, and
/// takes a repository's name in any case.
String gitHubKey(String repository, int number) =>
    '${repository.toLowerCase()}#$number';
