import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services.dart';

/// The reviews (S115; SPEC §27; review.md, Built in Ruddr): each a page of
/// its chat, of the review kind, its notes the page's (`pages.note`,
/// `write`, `setNotes`, `sendNotes`, `resolveNote`), answered with `ruddr
/// note reply`. The app opens one for a chat's branch, follows it, marks its
/// changes and says Seen; an agent opens one with `ruddr review open`,
/// its call carrying its token. Errors are [AgentException]s; a token of no
/// live chat is `unauthorized`.
class ReviewsEndpoint extends Endpoint {
  /// Review its work, in chat [chatId]'s menu: opens the review of its
  /// work on it (S130), every folder holding changes of its own, or brings
  /// back the one open. Returns its page. An
  /// agent's process is refused (§20, Only the app speaks for you).
  Future<Page> open(Session session, int chatId) =>
      RuddrServices.ownerVoice.speak(session, () async {
        return RuddrServices.reviews.openForChat(chatId);
      });

  /// `ruddr review open [<PR URL>]`: opens the review of the PR at [url],
  /// or with none of the caller's work, on the caller's chat, and asks you
  /// to look at it (S130). Returns the CLI's line, as
  /// `review-picker · review`.
  Future<String> openFor(Session session, String token, String? url) =>
      RuddrServices.reviews.openFor(token, url);

  /// Project [projectId]'s work, as Code's Work lists it (S130): a
  /// snapshot of its rows, a chat's work, a team's or a PR's review each,
  /// then each row as it changes or goes.
  Stream<WorkEvent> work(Session session, int projectId) =>
      RuddrServices.reviews.work(projectId);

  /// Review [pageId], its page's id: a snapshot of its files, changes and
  /// commits, with its state; then each new head, read again in place, and
  /// each move of its state.
  Stream<ReviewEvent> get(Session session, int pageId) =>
      RuddrServices.reviews.get(pageId);

  /// Marks [changes] of review [pageId] reviewed, or with [marked] false
  /// takes their marks back, by their ids. An agent's process is refused.
  Future<void> mark(
    Session session,
    int pageId,
    List<String> changes,
    bool marked,
  ) => RuddrServices.ownerVoice.speak(session, () async {
    await RuddrServices.reviews.mark(pageId, changes, marked: marked);
  });

  /// Marks each change of the file at [path] in review [pageId], as [mark]
  /// does. An agent's process is refused.
  Future<void> markFile(
    Session session,
    int pageId,
    String path,
    bool marked,
  ) => RuddrServices.ownerVoice.speak(session, () async {
    await RuddrServices.reviews.markFile(pageId, path, marked: marked);
  });

  /// Marks each change of review [pageId] that commit [sha] wrote lines
  /// in, as [mark] does. An agent's process is refused.
  Future<void> markCommit(
    Session session,
    int pageId,
    String sha,
    bool marked,
  ) => RuddrServices.ownerVoice.speak(session, () async {
    await RuddrServices.reviews.markCommit(pageId, sha, marked: marked);
  });

  /// What commit [commit] of review [pageId], by its key or its sha, alone
  /// changed, from its first parent (S200): Only its changes, and its
  /// files' diffs as History opens them, each line with its numbers at both
  /// ends; with [path], that file alone, its lines read even when
  /// generated.
  Future<ReviewCommitDiff> commitDiff(
    Session session,
    int pageId,
    String commit, {
    String? path,
  }) => RuddrServices.reviews.commitDiff(pageId, commit, path: path);

  /// Seen: review [pageId]'s head is the one you last looked at, so the
  /// commits since your review start after it.
  Future<void> seen(Session session, int pageId) =>
      RuddrServices.reviews.seen(pageId);

  /// Where what's at [start] of line [line], from 1, of the file at [path]
  /// is defined in review [pageId], at its [side], as its language's
  /// server says (S116): none for a file of no language. With [ahead],
  /// it's read ahead, as Ctrl+hover reads it (S172): a newer read-ahead of
  /// the review gives up this one, which answers none.
  Future<List<ReviewPlace>> definition(
    Session session,
    int pageId,
    String path,
    ReviewSide side,
    int line,
    int start, {
    bool? ahead,
  }) => RuddrServices.reviews.definition(
    pageId,
    path,
    side,
    line,
    start,
    ahead: ahead ?? false,
  );

  /// Where what's declared at [start] of line [line], from 1, of the file
  /// at [path] is used in review [pageId], at its [side], its declaration
  /// left out (S162): none for a file of no language, or a generated one.
  Future<List<ReviewPlace>> usages(
    Session session,
    int pageId,
    String path,
    ReviewSide side,
    int line,
    int start,
  ) => RuddrServices.reviews.usages(pageId, path, side, line, start);

  /// Where the class or the method at [start] of line [line], from 1, of
  /// the file at [path] is implemented in review [pageId], at its [side]
  /// (S162), as [usages] says.
  Future<List<ReviewPlace>> implementations(
    Session session,
    int pageId,
    String path,
    ReviewSide side,
    int line,
    int start,
  ) => RuddrServices.reviews.implementations(pageId, path, side, line, start);

  /// The places of the symbol at [start] of line [line], from 1, of the
  /// file at [path] in review [pageId], at its [side] (S198): in that
  /// file, each with how it's used there, read or written, as its
  /// language's server marks them; none for a file of no language, or a
  /// generated one. With [ahead], the key your device gives its
  /// read-aheads, any it keeps while it runs, it's read ahead as the
  /// cursor moves: a newer one with that key gives up this one, which
  /// answers none; another device's never does (SPEC §12.5).
  Future<List<ReviewSymbolPlace>> places(
    Session session,
    int pageId,
    String path,
    ReviewSide side,
    int line,
    int start, {
    String? ahead,
  }) => RuddrServices.reviews.places(
    pageId,
    path,
    side,
    line,
    start,
    ahead: ahead,
  );

  /// The symbols of review [pageId]'s repositories whose names match
  /// [words], at its head, the closest first (S198; Go to), as the
  /// language servers running for its folders find them: none started for
  /// it. With [ahead], your device's key, it's read ahead as you type, as
  /// [places] says.
  Future<List<ReviewFoundSymbol>> symbolsNamed(
    Session session,
    int pageId,
    String words, {
    String? ahead,
  }) => RuddrServices.reviews.symbolsNamed(pageId, words, ahead: ahead);

  /// What the language server of the file at [path] says of what's at
  /// [start] of its line [line], from 1, at review [pageId]'s [side], as
  /// Markdown (S116); null for nothing. With [ahead], it's read ahead, as
  /// [definition] says.
  Future<String?> hover(
    Session session,
    int pageId,
    String path,
    ReviewSide side,
    int line,
    int start, {
    bool? ahead,
  }) => RuddrServices.reviews.hover(
    pageId,
    path,
    side,
    line,
    start,
    ahead: ahead ?? false,
  );

  /// The changes of the file at [path] in review [pageId], with their
  /// lines and the commits that wrote them, read for that file alone as it
  /// shows, or as its fold opens (S224; review.md, Code first): the
  /// review's view carries none of them. Null when its folder moved as it
  /// was read, asked again at its new head.
  Future<ReviewChanges?> changes(
    Session session,
    int pageId,
    String path,
  ) => RuddrServices.reviews.changes(pageId, path);

  /// The lenses of [commits] of review [pageId], by their keys or shas, as
  /// a commit's row shows or its card opens (S224): the ids of the
  /// changes each wrote lines in, from the blame of its files alone, then
  /// told to every device in the review's state, its rows counted. Those
  /// the review doesn't hold, and those whose folder moved as they were
  /// read, are left out.
  Future<List<ReviewCommitChanges>> commitChanges(
    Session session,
    int pageId,
    List<String> commits,
  ) => RuddrServices.reviews.commitChanges(pageId, commits);

  /// The lines [from] to [to], from 1, of the file at [path], from review
  /// [pageId]'s repository's top, at its [side], as git holds it there
  /// (S117): those folded between two changes, or around a definition.
  /// A range past the file's end is cut there. With their tokens when its
  /// language has a server, and the base and head they were read at.
  Future<ReviewLines> lines(
    Session session,
    int pageId,
    String path,
    ReviewSide side,
    int from,
    int to,
  ) => RuddrServices.reviews.lines(pageId, path, side, from, to);

  /// The texts of [blobs] in review [pageId] (S172), as its files name them
  /// at their ends ([ReviewFile.oldBlob], [ReviewFile.newBlob]), so a
  /// device shows a file's lines before their colours come: those the
  /// review holds now, in the order asked, each read from git once, then
  /// from memory, and never waiting for a language server. Any other, as
  /// an older head's, is left out.
  Future<List<ReviewText>> texts(
    Session session,
    int pageId,
    List<String> blobs,
  ) => RuddrServices.reviews.texts(pageId, blobs);

  /// The code of the file at [path] in review [pageId] (S161): the tokens
  /// of the lines its changes show at each end, each change's enclosing
  /// symbol, and the symbols it declares at each end, with the parts its
  /// server lacks (S198), read by its language's server as a device shows
  /// the file, and kept by its blobs, so one shown again is read from
  /// memory. Null for a binary or generated file, one of no language, or
  /// one its server can't read now.
  Future<ReviewCode?> code(Session session, int pageId, String path) =>
      RuddrServices.reviews.code(pageId, path);

  /// The blame of the file at [path] in review [pageId], at its folder's
  /// head (S199): each line's commit, who wrote it, when, and its
  /// subject, a line Ruddr's team landed naming its units, and one not
  /// committed yet as such; null when its folder moved as it was read,
  /// asked again at its new head. No lines for a file git can't blame
  /// there.
  Future<ReviewBlame?> blame(Session session, int pageId, String path) =>
      RuddrServices.reviews.blame(pageId, path);
}
