/// Whose words on GitHub a picture stands in (S1037; github.md, *GitHub's
/// words*). Apart from the client's main library, as it holds no protocol.
library;

/// Words said on GitHub, by whose they are: an issue's or a PR's own, a
/// comment's, a review's, or a comment's on a PR's lines.
final class GitHubWords {
  /// The words that issue or PR [number] of [repository], `owner/name`, opens
  /// with.
  const GitHubWords.opening(String repository, int number)
    : this._(_Said.opening, repository, number, null);

  /// Comment [id]'s on issue [number] of [repository], or in the Conversation of
  /// its PR [number].
  const GitHubWords.comment(String repository, int number, int id)
    : this._(_Said.comment, repository, number, id);

  /// Review [id]'s own, of PR [number] of [repository].
  const GitHubWords.review(String repository, int number, int id)
    : this._(_Said.review, repository, number, id);

  /// Comment [id]'s on the lines of PR [number] of [repository].
  const GitHubWords.onLine(String repository, int number, int id)
    : this._(_Said.onLine, repository, number, id);

  const GitHubWords._(this._said, this.repository, this.number, this._id);

  /// Those at [url], their page on GitHub, as an issue's, a PR's, a comment's
  /// or a review's `url` names it; null for one that names no words.
  static GitHubWords? at(String url) {
    final match = _page.firstMatch(url);
    if (match == null) return null;
    final repository = match[1]!;
    final number = int.parse(match[2]!);
    final place = match[3] ?? '';
    if (place.isEmpty) return GitHubWords.opening(repository, number);
    for (final said in _Said.values) {
      final id = said.place?.firstMatch(place)?[1];
      if (id != null) {
        return GitHubWords._(said, repository, number, int.parse(id));
      }
    }
    return null;
  }

  /// Those that [query], a call's, names, as [toQuery] writes them; null for
  /// one that names none.
  static GitHubWords? of(Map<String, String?> query) {
    final said = _Said.values.asNameMap()[query['said']];
    final repository = query['repository'] ?? '';
    final number = int.tryParse(query['number'] ?? '');
    final id = int.tryParse(query['words'] ?? '');
    return said == null ||
            !_repository.hasMatch(repository) ||
            number == null ||
            (id == null) != (said == _Said.opening)
        ? null
        : GitHubWords._(said, repository, number, id);
  }

  final _Said _said;

  /// The repository they're said in, `owner/name`.
  final String repository;

  /// The issue, or the PR, they're said on.
  final int number;

  final int? _id;

  /// How a call names them.
  Map<String, String> toQuery() => {
    'said': _said.name,
    'repository': repository,
    'number': '$number',
    'words': ?_id?.toString(),
  };

  /// Where GitHub's API has them.
  String get path {
    final at = '/repos/$repository';
    return switch (_said) {
      _Said.opening => '$at/issues/$number',
      _Said.comment => '$at/issues/comments/$_id',
      _Said.review => '$at/pulls/$number/reviews/$_id',
      _Said.onLine => '$at/pulls/comments/$_id',
    };
  }

  static final _page = RegExp(
    r'^https://github\.com/([^/?#]+/[^/?#]+)/(?:issues|pull)/(\d+)'
    r'(?:[/?][^#]*)?(?:#(.*))?$',
  );

  /// A repository's `owner/name`: neither part leads out of a folder.
  static final _repository = RegExp(
    r'^(?!\.{1,2}/)[A-Za-z0-9._-]+/(?!\.{1,2}$)[A-Za-z0-9._-]+$',
  );
}

/// Whose words they are.
enum _Said {
  opening,
  comment,
  review,
  onLine;

  /// How the address of their page ends, past its `#`.
  RegExp? get place => switch (this) {
    opening => null,
    comment => _comment,
    review => _review,
    onLine => _onLine,
  };

  static final _comment = RegExp(r'^issuecomment-(\d+)$');
  static final _review = RegExp(r'^pullrequestreview-(\d+)$');
  static final _onLine = RegExp(r'^(?:discussion_)?r(\d+)$');
}
