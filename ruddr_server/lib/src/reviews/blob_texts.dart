import 'dart:async';

import '../kept_by_size.dart';
import 'review_git.dart';

/// The texts of the reviews' files (S172; review-speed/p1, 5), each read
/// from git once, then from memory: by blob, as a blob's text never
/// changes, and each commit's blobs by path, as a commit's never do.
///
/// A blob asked while its read is under way waits for that read, and the
/// blobs missing from one ask are read together, in one `git cat-file
/// --batch` for each folder that holds some ([ReviewGit.blobTexts]). The
/// least recently asked texts go once they hold more than [most]
/// characters ([KeptBySize]), and the least recently asked commits' blobs
/// once [commits] are kept. A read that fails keeps nothing, and is read
/// again next time.
final class BlobTexts {
  BlobTexts(this.git, {this.most = 32 << 20, this.commits = 8});

  /// The git the texts are read with, as the review's.
  final ReviewGit git;

  /// The most characters kept.
  final int most;

  /// The most commits whose blobs are kept.
  final int commits;

  /// The texts read, and those still being read, by blob, counted by
  /// their characters.
  late final _texts = KeptBySize<String, Future<String?>>(most: most);

  /// Each commit's blobs by path, the least recently asked first.
  final _blobs = <String, Future<Map<String, String>>>{};

  /// The texts of the blobs [folders] names, each read in the folder it
  /// gives, in its order: those kept, and the others read now, together;
  /// one git doesn't have is left out.
  ///
  /// Throws [ReviewGitException] when git can't read them.
  Future<Map<String, String>> textsOf(Map<String, String> folders) async {
    final missing = <String, List<String>>{};
    for (final MapEntry(key: blob, value: folder) in folders.entries) {
      if (_texts.holds(blob)) continue;
      (missing[folder] ??= []).add(blob);
    }
    for (final MapEntry(key: folder, value: blobs) in missing.entries) {
      final reading = git.blobTexts(folder, blobs);
      for (final blob in blobs) {
        final text = reading.then((texts) => texts[blob]);
        _texts.keep(blob, text, text.then((text) => text?.length));
      }
    }
    final reads = {
      for (final blob in folders.keys)
        // The most recently asked now.
        blob: _texts.asked(blob)!,
    };
    return {
      for (final MapEntry(key: blob, value: reading) in reads.entries)
        blob: ?await reading,
    };
  }

  /// The blob and the text of the file at [path], from its repository's
  /// top, at [commit], read in [folder]; null for a commit that holds no
  /// such file, or one git can't read as a blob.
  ///
  /// Throws [ReviewGitException] when git can't read it.
  Future<({String blob, String text})?> textAt(
    String folder,
    String commit,
    String path,
  ) async {
    final blob = await blobAt(folder, commit, path);
    if (blob == null) return null;
    final text = await textOf(folder, blob);
    return text == null ? null : (blob: blob, text: text);
  }

  /// The blob of the file at [path], from its repository's top, at
  /// [commit], as [textAt] finds it, its text unread; null for none.
  ///
  /// Throws [ReviewGitException] when git can't list [commit].
  Future<String?> blobAt(String folder, String commit, String path) async =>
      (await blobsAt(folder, commit))[path];

  /// [blob]'s text, as [textsOf] reads it in [folder]; null for one git
  /// doesn't have.
  ///
  /// Throws [ReviewGitException] when git can't read it.
  Future<String?> textOf(String folder, String blob) async =>
      (await textsOf({blob: folder}))[blob];

  /// [commit]'s blobs by path, read in [folder] once.
  ///
  /// Throws [ReviewGitException] when git can't list [commit].
  Future<Map<String, String>> blobsAt(String folder, String commit) {
    final kept = _blobs.remove(commit);
    if (kept != null) return _blobs[commit] = kept;
    final reading = git.blobsAt(folder, commit);
    _blobs[commit] = reading;
    while (_blobs.length > commits) {
      _blobs.remove(_blobs.keys.first);
    }
    unawaited(
      reading.then<void>(
        (_) {},
        onError: (Object _) {
          if (identical(_blobs[commit], reading)) _blobs.remove(commit);
        },
      ),
    );
    return reading;
  }
}
