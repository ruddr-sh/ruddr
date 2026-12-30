import 'dart:async';

import '../kept_by_size.dart';
import 'blob_text.dart';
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
///
/// Where a text's lines are is kept with it, so some lines of a long file
/// cost their own reading, never the whole file's ([BlobText], S835).
///
/// A picture's bytes, and those of a text a link leads to, are kept apart, as
/// many of them at most (S946).
final class BlobTexts {
  BlobTexts(this.git, {this.most = 32 << 20, this.commits = 8});

  /// The git the texts are read with, as the review's.
  final ReviewGit git;

  /// The most kept, in characters; in bytes for a long text, which stays on
  /// the disk ([BlobText.length]).
  final int most;

  /// The most commits whose blobs are kept.
  final int commits;

  /// The texts read, and those still being read, by blob, counted by
  /// their lengths.
  late final _texts = KeptBySize<String, Future<BlobText?>>(most: most);

  /// The bytes read, and those still being read, by blob, counted by how many
  /// they are.
  late final _bytes = KeptBySize<String, Future<BlobBytes?>>(most: most);

  /// Each commit's files, the least recently asked first.
  final _files = <String, Future<CommitFiles>>{};

  /// The texts of the blobs [folders] names, each read in the folder it
  /// gives, in its order: those kept, and the others read now, together;
  /// one git doesn't have is left out.
  ///
  /// Throws [ReviewGitException] when git can't read them.
  Future<Map<String, String>> textsOf(Map<String, String> folders) async => {
    for (final MapEntry(key: blob, value: held) in (await _heldOf(
      folders,
    )).entries)
      blob: await held.text(),
  };

  /// The blobs [folders] names, as [textsOf] reads them, each as it's kept.
  ///
  /// Throws [ReviewGitException] when git can't read them.
  Future<Map<String, BlobText>> _heldOf(Map<String, String> folders) async {
    final missing = <String, List<String>>{};
    for (final MapEntry(key: blob, value: folder) in folders.entries) {
      if (_texts.holds(blob)) continue;
      (missing[folder] ??= []).add(blob);
    }
    for (final MapEntry(key: folder, value: blobs) in missing.entries) {
      final reading = git.blobTexts(folder, blobs);
      for (final blob in blobs) {
        final held = reading.then((texts) => texts[blob]);
        _texts.keep(blob, held, held.then((held) => held?.length));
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

  /// The text of the file at [path], from its repository's top, at
  /// [commit], read in [folder]; null for a commit that holds no such file,
  /// or one git can't read as a blob.
  ///
  /// Throws [ReviewGitException] when git can't read it.
  Future<BlobText?> textAt(String folder, String commit, String path) async {
    final blob = await blobAt(folder, commit, path);
    return blob == null ? null : (await _heldOf({blob: folder}))[blob];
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

  /// The text of [blob], read in [folder], where Files would show it: null for a
  /// binary one, by a NUL among its first 8,000 bytes, as git tells them, and for
  /// one of more than [mostShown], which is never read whole.
  ///
  /// Throws [ReviewGitException] when git can't read it.
  Future<String?> shownOf(String folder, String blob) async {
    final bytes = (await bytesOf(folder, blob))?.bytes;
    return bytes == null || bytes.take(8000).contains(0)
        ? null
        : await textIn(bytes);
  }

  /// The bytes of [blob], a picture's or a text's to show, read in [folder]: how
  /// many alone past [mostShown]. Null for one git doesn't have.
  ///
  /// Throws [ReviewGitException] when git can't read them.
  Future<BlobBytes?> bytesOf(String folder, String blob) {
    if (_bytes.asked(blob) case final kept?) return kept;
    final reading = git.blobBytes(folder, blob, most: mostShown);
    _bytes.keep(
      blob,
      reading,
      // One too big counts as little as it keeps, but for something.
      reading.then((read) => read == null ? null : read.bytes?.length ?? 1024),
    );
    return reading;
  }

  /// The most bytes shown of a picture, or of a file a link leads to, as Files'
  /// of a file.
  static const mostShown = 4 << 20;

  /// [commit]'s blobs by path, read in [folder] once.
  ///
  /// Throws [ReviewGitException] when git can't list [commit].
  Future<Map<String, String>> blobsAt(String folder, String commit) async =>
      (await filesAt(folder, commit)).blobs;

  /// [commit]'s files, read in [folder] once.
  ///
  /// Throws [ReviewGitException] when git can't list [commit].
  Future<CommitFiles> filesAt(String folder, String commit) {
    final kept = _files.remove(commit);
    if (kept != null) return _files[commit] = kept;
    final reading = git.filesAt(folder, commit);
    _files[commit] = reading;
    while (_files.length > commits) {
      _files.remove(_files.keys.first);
    }
    unawaited(
      reading.then<void>(
        (_) {},
        onError: (Object _) {
          if (identical(_files[commit], reading)) _files.remove(commit);
        },
      ),
    );
    return reading;
  }
}
