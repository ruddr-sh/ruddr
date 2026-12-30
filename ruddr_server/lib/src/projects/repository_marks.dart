import 'dart:io';

import '../github/github_client.dart';
import 'repositories.dart';

/// What tells one repository from another (S837), its mark: its source on
/// GitHub, as `github.com/owner/name`, or with none there, its first commit.
///
/// A clone of somebody's fork is another repository, whatever commits it
/// shares; one renamed on GitHub is the same, as GitHub says what it calls it
/// now.
final class RepositoryMarks {
  RepositoryMarks({
    required this.repositories,
    required this._now,
    this.nameNow,
    void Function(String message)? log,
  }) : _log = log ?? ((_) {});

  final Repositories repositories;

  /// What GitHub calls a repository, `owner/name`, today, by a name it had;
  /// null for one it doesn't let you read. Throws [GitHubException] for an
  /// answer it fails to give now. None with no GitHub, which renames nothing.
  final Future<String?> Function(String repository)? nameNow;

  final DateTime Function() _now;
  final void Function(String message) _log;

  /// How a mark on GitHub begins.
  static const onGitHub = 'github.com/';

  /// In a mark's place, what a folder holds that has none ([emptyAt]).
  static const noCommit = 'no commit';
  static const noRepository = 'no repository';

  /// The mark of the repository at [folder]; null for one with no commit yet,
  /// for none there, and where git can't read it.
  Future<String?> of(String folder) async =>
      (await _namesAt(folder))?.firstOrNull ??
      await repositories.firstCommitOf(folder);

  /// What stands at [folder], a repository with its [gitDir], as somebody who
  /// looks there would tell it from another: its own on GitHub, a fork by its
  /// own name; else [of] it; and one with no commit yet, by when git made it
  /// ([emptyAt]).
  Future<String> seenAt(String folder, String gitDir) async =>
      await _originAt(folder) ?? await of(folder) ?? await emptyAt(gitDir);

  /// The repository at [gitDir] while it has no commit: [noCommit], with when git
  /// wrote its description, which nothing writes again, so one made in its place
  /// is another. [noCommit] alone, which tells none apart, for one with none.
  Future<String> emptyAt(String gitDir) async {
    final made = await File('$gitDir/description').stat();
    return made.type == FileSystemEntityType.notFound
        ? noCommit
        : '$noCommit ${made.modified.microsecondsSinceEpoch}';
  }

  /// Whether [mark] is of a folder with no commit in it ([emptyAt]), or in no
  /// repository.
  static bool isEmpty(String mark) =>
      mark == noRepository || mark.startsWith(noCommit);

  /// Whether the repository at [folder] was cloned from [repository],
  /// `owner/name` on GitHub: its `origin` is that one.
  Future<bool> isFrom(String folder, String repository) async {
    final origin = await _originAt(folder);
    return origin != null && _isAmong([origin], '$onGitHub$repository');
  }

  /// Whether the repository at [folder], a remote of which names [mark], was
  /// cloned from another on GitHub, as somebody's fork of it is. None of a
  /// first commit's [mark] is, wherever its repository went on GitHub since.
  Future<bool> isFromAnother(String folder, String mark) async {
    if (!mark.startsWith(onGitHub)) return false;
    final origin = await _originAt(folder);
    return origin != null && !_isAmong([origin], mark);
  }

  /// The mark on GitHub of the repository [folder] was cloned from, its `origin`;
  /// null for none there.
  Future<String?> _originAt(String folder) async {
    final origin = (await repositories.remotesByName(folder))?['origin'];
    return origin?.where((url) => url.startsWith(onGitHub)).firstOrNull;
  }

  /// Whether the repository at [folder] is the one of [mark]: then its [mark]
  /// today, which GitHub may have renamed; null for another. With [told] false,
  /// nothing tells now: git can't read it, or GitHub can't be reached, or, but
  /// for [asks], wasn't asked in the last minute. [awaits] tells GitHub's silence
  /// from a folder git can't read (S964).
  Future<({String? mark, bool told, bool awaits})> at(
    String folder,
    String mark, {
    bool asks = true,
  }) async {
    const another = (mark: null, told: true, awaits: false);
    final names = await _namesAt(folder);
    if (names == null) return (mark: null, told: false, awaits: false);
    if (!mark.startsWith(onGitHub)) {
      return await repositories.isOn(folder, mark)
          ? (mark: mark, told: true, awaits: false)
          : another;
    }
    if (_isAmong(names, mark)) return (mark: mark, told: true, awaits: false);
    // One with nothing on GitHub can't be it, whatever it's called now.
    if (names.isEmpty) return another;
    final (:name, :told) = await _called(mark, asks: asks);
    if (!told) return (mark: null, told: false, awaits: true);
    return name != null && _isAmong(names, name)
        ? (mark: name, told: true, awaits: false)
        : another;
  }

  /// What the repository at [folder] is on GitHub, by each of its remotes there,
  /// its source first, as gh takes it ([Repositories.gitHubOf]); null where git
  /// can't read it.
  Future<List<String>?> _namesAt(String folder) async {
    final remotes = await repositories.remotesOf(folder);
    if (remotes == null) return null;
    final source = await repositories.gitHubOf(folder);
    return [
      if (source != null) '$onGitHub$source',
      ...remotes.where((remote) => remote.startsWith(onGitHub)),
    ];
  }

  /// GitHub takes a repository's name in any case.
  static bool _isAmong(List<String> names, String name) =>
      names.any((each) => each.toLowerCase() == name.toLowerCase());

  /// What GitHub calls the repository of [mark] now, asked once a minute: null
  /// for one it doesn't show you, or with no GitHub to ask, as with no login.
  /// With `told` false, it can't be reached, or, but for [asks], wasn't asked.
  Future<({String? name, bool told})> _called(
    String mark, {
    required bool asks,
  }) async {
    final nameNow = this.nameNow;
    if (nameNow == null) return (name: null, told: true);
    final now = _now();
    if (_calls[mark] case final last?
        when now.difference(last.at).abs() < _askEvery) {
      return last.answer;
    }
    if (!asks) return (name: null, told: false);
    ({String? name, bool told}) answer;
    try {
      final name = await nameNow(mark.substring(onGitHub.length));
      answer = (name: name == null ? null : '$onGitHub$name', told: true);
    } on GitHubException catch (error) {
      _log('what GitHub calls $mark now: not read: $error');
      answer = (name: null, told: error.failure == GitHubFailure.noLogin);
    }
    _calls[mark] = (at: now, answer: answer);
    return answer;
  }

  final _calls =
      <String, ({DateTime at, ({String? name, bool told}) answer})>{};

  static const _askEvery = Duration(minutes: 1);
}
