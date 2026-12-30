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
  /// Every call takes a token (S446; SPEC §15), as Serverpod's dispatch
  /// checks it: yours, a paired app's, which each of yours checks
  /// ([OwnerVoice]), or an agent's own, which each of its checks too.
  @override
  bool get requireLogin => true;

  /// Opens the review of chat [chatId]'s work on it (S130), as its row in
  /// Code and its team's cards do: every folder holding changes of its own,
  /// or the one open, brought back. Returns its page. An
  /// agent's process is refused (§20, Only the app speaks for you).
  Future<Page> open(Session session, int chatId) =>
      RuddrServices.ownerVoice.speak(session, () async {
        return RuddrServices.reviews.openForChat(chatId);
      });

  /// Reopen, on a closed review (S334; A218): review [pageId] open again,
  /// a PR's, a branch's or a local one's, as its agent's `ruddr review
  /// open` brings it back, on the chat that holds it; an open one stays as
  /// it is. Returns its page. A page that's no review is `notFound`; one
  /// no chat holds (S567) is `invalid`, as its PR's row opens it
  /// ([openPull]). An agent's process is refused (§20, Only the app speaks
  /// for you).
  Future<Page> reopen(Session session, int pageId) =>
      RuddrServices.ownerVoice.speak(session, () async {
        return RuddrServices.reviews.reopen(pageId);
      });

  /// A click on a PR's row (S567; github-prs/p3 A): opens project
  /// [projectId]'s review of its repository's PR #[number], the one it
  /// has, as it stands, else a new one held by no chat, yours alone,
  /// which starts nothing: once GitHub says what the PR is, its code read
  /// after, which [get] waits for (S712). Returns its page: its `chatId` 0
  /// while no chat holds it, else that chat's, which Ask an agent offers.
  /// An agent's process is refused (§20, Only the app speaks for you).
  Future<Page> openPull(Session session, int projectId, int number) =>
      RuddrServices.ownerVoice.speak(session, () async {
        return RuddrServices.reviews.openPull(projectId, number);
      });

  /// The words in PR review [pageId]'s box, [ask], kept with it as its ask
  /// (S567), and every device following it told in its state. An agent's
  /// process is refused.
  Future<void> setAsk(Session session, int pageId, String ask) =>
      RuddrServices.ownerVoice.speak(session, () async {
        await RuddrServices.reviews.setAsk(pageId, ask);
      });

  /// Ask an agent, to one of the project's chats (S567): gives PR review
  /// [pageId] to chat [chatId], which gets one message of yours: [ask],
  /// kept as [setAsk] keeps it, the PR's URL, your notes no agent was given
  /// with their images, then the line on changes when notes go. The review
  /// becomes that chat's page, and its later notes go there. Returns its
  /// page. With [keepAsk] false, as an ask about one of its checks sends
  /// it (S698), the review's own ask stays as it was; none given keeps
  /// [ask], as before. The skills, commands and files you picked in it, its
  /// [chips], reach that chat's agent in its own form, as a message's do
  /// (S757); an app built before S757 names none, and its words go as they
  /// are. One another chat holds is refused, as one review a PR. With
  /// [sendId], the app's id for it, it's given once (S714): a call of an id
  /// whose message went tells its chat nothing more, and answers with the
  /// page as it stands; an app built before S714 calls without. With [check],
  /// one of the PR's checks by its row's id ([ReviewChecksRow.id]), the
  /// message also names where that one's log is kept here, read from GitHub
  /// first where it wasn't (S970); an app from before names none. An agent's
  /// process is refused.
  /// Taken, it empties the [box] it was written in (S748; `drafts.set`).
  Future<Page> giveTo(
    Session session,
    int pageId,
    int chatId,
    String ask, {
    bool? keepAsk,
    List<MessageChip>? chips,
    String? sendId,
    DraftPlace? box,
    String? check,
  }) => RuddrServices.ownerVoice.speak(session, () async {
    return RuddrServices.sentFrom(
      box,
      sendId,
      () => RuddrServices.reviews.giveTo(
        pageId,
        chatId,
        ask,
        chips: chips ?? const [],
        keepAsk: keepAsk ?? true,
        sendId: sendId,
        check: check,
      ),
    );
  });

  /// New reviewer's Start reviewer (S567): launches [request] as
  /// `agents.launch` takes it, the card's role, agent, model and effort,
  /// in PR review [pageId]'s project's folder, named after its PR, and
  /// gives it the review as [giveTo] does, [LaunchRequest.task] as the
  /// ask, its first message, with [LaunchRequest.chips] (S757), and
  /// [keepAsk] and [check] as it takes them. Returns the new
  /// chat's agent. With the app's [sendId] for it, it starts once (S591):
  /// the same start again answers as the first did. An agent's process is
  /// refused.
  /// Taken, it empties the [box] it was written in (S748; `drafts.set`).
  Future<AgentView> startReviewer(
    Session session,
    int pageId,
    LaunchRequest request, {
    bool? keepAsk,
    String? sendId,
    DraftPlace? box,
    String? check,
  }) => RuddrServices.ownerVoice.speak(session, () async {
    return RuddrServices.sentFrom(
      box,
      sendId,
      () => RuddrServices.reviews.startReviewer(
        pageId,
        request,
        keepAsk: keepAsk ?? true,
        sendId: sendId,
        check: check,
      ),
    );
  });

  /// Undo of [giveTo] or [startReviewer] (S567): PR review [pageId] is
  /// yours again, held by no chat, as it was before the give, its notes
  /// and marks kept, the message sent; a reviewer [startReviewer] started
  /// for it is stopped and deleted. Returns its page. An agent's process
  /// is refused.
  Future<Page> takeBack(Session session, int pageId) =>
      RuddrServices.ownerVoice.speak(session, () async {
        return RuddrServices.reviews.takeBack(pageId);
      });

  /// `ruddr review open [<PR URL>]`: opens the review of the PR at [url],
  /// or with none of the caller's work, on the caller's chat, and asks you
  /// to look at it (S130). With [branch] or [repo], `--branch <name>`,
  /// `--repo <path>`, of that local branch instead (S283), of the
  /// repository the CLI runs in, at [cwd], or of the one at [repo], or of
  /// the branch checked out there, against [base], `--base <ref>`, when
  /// given. Returns the CLI's line, as `review-picker · review`, a PR's
  /// once GitHub says what it is, or at once for one open already, its
  /// code read after (S712).
  Future<String> openFor(
    Session session,
    String token,
    String? url, {
    String? cwd,
    String? branch,
    String? repo,
    String? base,
  }) => RuddrServices.reviews.openFor(
    token,
    url,
    cwd: cwd,
    branch: branch,
    repo: repo,
    base: base,
  );

  /// `ruddr review close <topic>`: closes the caller's review on [topic],
  /// a branch's that's done, as a PR's closes with its PR (S291; review.md,
  /// A PR's review closes with its PR). Returns the CLI's line, as
  /// `review-picker · closed`.
  Future<String> closeFor(Session session, String token, String topic) =>
      RuddrServices.reviews.closeFor(token, topic);

  /// Project [projectId]'s work, as Code's Work lists it (S130): a
  /// snapshot of its rows, a chat's work, a team's or a PR's review each,
  /// then each row as it changes or goes.
  Stream<WorkEvent> work(Session session, int projectId) =>
      RuddrServices.ownerVoice.checkedStream(
        session,
        () => RuddrServices.reviews.work(projectId),
      );

  /// Review [pageId], its page's id: a snapshot of its files, changes and
  /// commits, with its state; then each new head, read again in place, and
  /// each move of its state. With [tellsOpened] true, as the app sends it
  /// since A199, following it isn't your open: the app tells that with
  /// [opened]. An older app sends none, and its follow is your open, as
  /// before (S130). With [readsMoves] true, as the app sends it since
  /// A462, its state is told whole in its snapshot and at each new head,
  /// and between them by what moved (S626; [ReviewEventKind.moved]); an
  /// older app sends none, and is told its state whole at every move. With
  /// [readsViewMoves] true too, as the app sends it since A475, its view is
  /// told whole in its snapshot alone, and each new head by what moved of
  /// its view and its state (S665; [ReviewEventKind.headMoved]); an app on
  /// A462 sends none, and is told each new head whole. With [readsSteps]
  /// true, it's told how far the review's code came, before its snapshot too
  /// (S875; [ReviewEventKind.coming]), and there what GitHub says of a PR; an
  /// app that sends none is told nothing before its snapshot.
  Stream<ReviewEvent> get(
    Session session,
    int pageId,
    bool? tellsOpened, {
    bool? readsMoves,
    bool? readsViewMoves,
    bool? readsSteps,
  }) => RuddrServices.ownerVoice.checkedStream(
    session,
    () => RuddrServices.reviews.get(
      pageId,
      tellsOpened: tellsOpened ?? false,
      readsMoves: readsMoves ?? false,
      readsViewMoves: readsViewMoves ?? false,
      readsSteps: readsSteps ?? false,
    ),
  );

  /// Check [check] of PR review [pageId], by its row's id
  /// ([ReviewChecksRow.id]), as you open it (S970): whole first, with its
  /// steps, how its log stands, or another app's summary, and for one that
  /// failed or was cancelled the last lines of the step it ended at; then
  /// whole again each time it moves: its steps while it runs, read as its row
  /// is, its log as it ends, and how a check that failed stands on the base
  /// branch, once that's read. Its log is kept with the review until that
  /// closes, which ends the stream.
  ///
  /// It fails with [AgentException]: `notFound` for no such review; `invalid`
  /// for one of no PR, or a closed one; `failed` for a check GitHub doesn't let
  /// you read; `unavailable` for what another go may read.
  Stream<ReviewCheckEvent> watchCheck(
    Session session,
    int pageId,
    String check,
  ) => RuddrServices.ownerVoice.checkedStream(
    session,
    () => RuddrServices.reviews.watchCheck(pageId, check),
  );

  /// Lines [from] to [to], from 1, of the log of check [check] of PR review
  /// [pageId], kept as [watchCheck] says (S970): those of them it has, from the
  /// first, a thousand and 100 KB of them at most, one at least. Fewer than it
  /// has, the rest is asked from where they end. `notFound` for a check with no
  /// log.
  Future<ReviewCheckLines> checkLines(
    Session session,
    int pageId,
    String check,
    int from,
    int to,
  ) => RuddrServices.ownerVoice.checked(
    session,
    () => RuddrServices.reviews.checkLines(pageId, check, from, to),
  );

  /// The lines of the log of check [check] of PR review [pageId] that hold
  /// [words] (S970), as every Find reads them: each apart, in any order, and
  /// those in quotes as they stand, small or capital, with or without accents,
  /// and whatever their colours. The first 5000, by their numbers, and how many
  /// there are. `notFound` for a check with no log.
  Future<ReviewCheckFound> checkFind(
    Session session,
    int pageId,
    String check,
    String words,
  ) => RuddrServices.ownerVoice.checked(
    session,
    () => RuddrServices.reviews.checkFind(pageId, check, words),
  );

  /// The file that each of [paths] names, as the log of check [check] of PR
  /// review [pageId] writes them, in their order (S970): its path from the
  /// repository's top, at the commit the check ran on ([ReviewCheck.commit]),
  /// null for none, and where two would do. One below the folder GitHub's
  /// runner checks the repository out in is that path; `package:<name>/<path>`
  /// is that package's own `lib` file; any other is the one file whose path
  /// ends so, as a program names it from the folder it ran in. `unavailable`
  /// while the review's code isn't in.
  Future<List<String?>> checkFiles(
    Session session,
    int pageId,
    String check,
    List<String> paths,
  ) => RuddrServices.ownerVoice.checked(
    session,
    () => RuddrServices.reviews.checkFiles(pageId, check, paths),
  );

  /// You opened review [pageId] (A199), as its pane shows it outside a
  /// chat's preview, and again as its agent asks while it shows: its
  /// agent's ask no longer waits on you, and its code is read again, after
  /// this, where its folders moved since (S736). An agent's process is
  /// refused.
  Future<void> opened(Session session, int pageId) =>
      RuddrServices.ownerVoice.speak(session, () async {
        await RuddrServices.reviews.opened(pageId);
      });

  /// You had GitHub's comments on PR review [pageId]'s lines in front of you,
  /// up to the one that came at [upTo], the newest the app had drawn (A763):
  /// one that came since is new to you still, on every device
  /// ([ReviewState.gitHubSeenAt]). Never moved back.
  Future<void> seenGitHub(Session session, int pageId, DateTime upTo) =>
      RuddrServices.ownerVoice.checked(
        session,
        () => RuddrServices.reviews.seenGitHub(pageId, upTo),
      );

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

  /// Marks the calls [calls] of the test file at [path] in review [pageId]
  /// reviewed, by their keys, each with every call it holds, or with
  /// [marked] false takes their marks back (S518; review.md, *Tests as
  /// sentences*): each call's parts of the review's changes
  /// ([ReviewTestCall.parts]), a change running across calls marked once
  /// each of its parts is. An agent's process is refused.
  Future<void> markTests(
    Session session,
    int pageId,
    String path,
    List<String> calls,
    bool marked,
  ) => RuddrServices.ownerVoice.speak(session, () async {
    await RuddrServices.reviews.markTests(pageId, path, calls, marked: marked);
  });

  /// Try again, on what of review [pageId]'s code couldn't be prepared: its
  /// folder ([ReviewComing.whyNoFolder]; S933), or its packages
  /// ([ReviewComing.failed]; L725), those alone. What the review shows stays
  /// meanwhile, and how it goes comes as `coming` does. Nothing for a review
  /// with neither, or whose last try still goes. An agent's
  /// process is refused.
  Future<void> prepareAgain(Session session, int pageId) =>
      RuddrServices.ownerVoice.speak(session, () async {
        RuddrServices.reviews.prepareAgain(pageId);
      });

  /// Prepare, on review [pageId] of a pull request from somebody you don't work
  /// with ([ReviewComing.waitsFor]; S961): its code may be run from then on, by
  /// `pub get` and the languages' servers, its later commits' too. How it goes
  /// comes as `coming` does, on every device. Nothing for a review that waits
  /// for no word of yours. An agent's process is refused.
  Future<void> prepare(Session session, int pageId) =>
      RuddrServices.ownerVoice.speak(session, () async {
        await RuddrServices.reviews.prepare(pageId);
      });

  /// Review [pageId]'s tests as sentences (S518; review.md, *Tests as
  /// sentences*): each test file a language's reader reads, its calls at
  /// the head and those it removed, each with its kind of change, its
  /// sentence, its words changed, its expects, its lines and its parts of
  /// the review's changes, and what the file adds and changes. None for a
  /// review whose files no reader reads, which shows no Tests.
  Future<ReviewTests> tests(Session session, int pageId) =>
      RuddrServices.ownerVoice.checked(
        session,
        () => RuddrServices.reviews.tests(pageId),
      );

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
  }) => RuddrServices.ownerVoice.checked(
    session,
    () => RuddrServices.reviews.commitDiff(pageId, commit, path: path),
  );

  /// Seen: review [pageId]'s head is the one you last looked at, so the
  /// commits since your review start after it. With [folder], a folder's
  /// key, as a review a unit scopes sees it (S459), that folder's alone.
  /// With [heads], the head the app had drawn of each of its folders and
  /// units, by its key, its uncommitted one where it has one, what came since
  /// is new still, and never moved back (S830); an app from before says none.
  Future<void> seen(
    Session session,
    int pageId, {
    String? folder,
    Map<String, String>? heads,
  }) => RuddrServices.ownerVoice.checked(
    session,
    () => RuddrServices.reviews.seen(pageId, folder: folder, heads: heads),
  );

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
  }) => RuddrServices.ownerVoice.checked(
    session,
    () => RuddrServices.reviews.definition(
      pageId,
      path,
      side,
      line,
      start,
      ahead: ahead ?? false,
    ),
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
  ) => RuddrServices.ownerVoice.checked(
    session,
    () => RuddrServices.reviews.usages(pageId, path, side, line, start),
  );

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
  ) => RuddrServices.ownerVoice.checked(
    session,
    () =>
        RuddrServices.reviews.implementations(pageId, path, side, line, start),
  );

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
  }) => RuddrServices.ownerVoice.checked(
    session,
    () => RuddrServices.reviews.places(
      pageId,
      path,
      side,
      line,
      start,
      ahead: ahead,
    ),
  );

  /// The symbols of review [pageId]'s repositories whose names match
  /// [words], at its head, the closest first (S198; Go to), as the
  /// language servers running for its folders find them: none started for
  /// it. With [ahead], your device's key, it's read ahead as you type, as
  /// [places] says. With [folder], a folder's key, as a review a unit
  /// scopes asks (S459), that folder's alone, the most counting its own.
  Future<List<ReviewFoundSymbol>> symbolsNamed(
    Session session,
    int pageId,
    String words, {
    String? ahead,
    String? folder,
  }) => RuddrServices.ownerVoice.checked(
    session,
    () => RuddrServices.reviews.symbolsNamed(
      pageId,
      words,
      ahead: ahead,
      folder: folder,
    ),
  );

  /// What the language server of the file at [path] says of what's at
  /// [start] of its line [line], from 1, at review [pageId]'s [side], as
  /// Markdown (S116); null for nothing. With [ahead], it's read ahead, as
  /// [definition] says. With [commit], by its key or its sha, of the file
  /// as that commit changed it, as History opens it (S440): at its first
  /// parent for its base, a removed line's, and at itself for its head.
  Future<String?> hover(
    Session session,
    int pageId,
    String path,
    ReviewSide side,
    int line,
    int start, {
    bool? ahead,
    String? commit,
  }) => RuddrServices.ownerVoice.checked(
    session,
    () => RuddrServices.reviews.hover(
      pageId,
      path,
      side,
      line,
      start,
      ahead: ahead ?? false,
      commit: commit,
    ),
  );

  /// The changes of the file at [path] in review [pageId], with their
  /// lines and the commits that wrote them, read for that file alone as it
  /// shows, or as its fold opens (S224; review.md, Code first): the
  /// review's view carries none of them. With [bare] (S517), their lines at
  /// once, never waiting for the blame that gives their commits, which
  /// [changeCommits] reads after; an app built before S517 calls without,
  /// its lines waiting for their commits. Null when its folder moved as it
  /// was read, asked again at its new head.
  Future<ReviewChanges?> changes(
    Session session,
    int pageId,
    String path, {
    bool? bare,
  }) => RuddrServices.ownerVoice.checked(
    session,
    () => RuddrServices.reviews.changes(pageId, path, bare: bare ?? false),
  );

  /// The commits that wrote the changes of the file at [path] in review
  /// [pageId], each change's and each of its lines' (S517; review.md, Code
  /// first), as a device asks them once its lines came bare ([changes]):
  /// from the blame a commit's lens reads ([commitChanges]). Null when its
  /// folder moved as it was read, asked again at its new head.
  Future<ReviewChangeCommits?> changeCommits(
    Session session,
    int pageId,
    String path,
  ) => RuddrServices.ownerVoice.checked(
    session,
    () => RuddrServices.reviews.changeCommits(pageId, path),
  );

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
  ) => RuddrServices.ownerVoice.checked(
    session,
    () => RuddrServices.reviews.commitChanges(pageId, commits),
  );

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
  ) => RuddrServices.ownerVoice.checked(
    session,
    () => RuddrServices.reviews.lines(pageId, path, side, from, to),
  );

  /// The texts of [blobs] in review [pageId] (S172), as its files name them
  /// at their ends ([ReviewFile.oldBlob], [ReviewFile.newBlob]), so a
  /// device shows a file's lines before their colours come: those the
  /// review holds now, in the order asked, each read from git once, then
  /// from memory, and never waiting for a language server. Any other, as
  /// an older head's, is left out. With [commit], by its key or its sha,
  /// those at its first parent and at itself instead, as its files in
  /// History name them ([ReviewCommitDiff.files]; S410).
  Future<List<ReviewText>> texts(
    Session session,
    int pageId,
    List<String> blobs, {
    String? commit,
  }) => RuddrServices.ownerVoice.checked(
    session,
    () => RuddrServices.reviews.texts(pageId, blobs, commit: commit),
  );

  /// The file a link to [address] leads to, as it's written in the Markdown file at
  /// [from] of review [pageId] (S946; review.md, *A Markdown file reads as its
  /// page*), both as the review names its files. It's looked for in the repository
  /// as it was at [at], the commit of the end shown: a folder's
  /// [ReviewFolderView.base], or its uncommitted commit, else its head; in History,
  /// a commit's sha, or its first parent's. [address] is as the file has it, its
  /// `%20` and its `#` in it. Null for one on the web, or out of the repository,
  /// for a folder, and where two files would do.
  Future<ReviewLinked?> linked(
    Session session,
    int pageId,
    String from,
    String at,
    String address,
  ) => RuddrServices.ownerVoice.checked(
    session,
    () => RuddrServices.reviews.linked(pageId, from, at, address),
  );

  /// The picture at [address], as [linked] takes its arguments (S946). [has] is
  /// the blob of one whose bytes the caller holds, such as the other end's:
  /// they're left out where the picture is that one.
  Future<ReviewPicture?> picture(
    Session session,
    int pageId,
    String from,
    String at,
    String address, {
    String? has,
  }) => RuddrServices.ownerVoice.checked(
    session,
    () => RuddrServices.reviews.picture(pageId, from, at, address, has: has),
  );

  /// The code of the file at [path] in review [pageId] (S161): every line's
  /// tokens at each end, from one read of each (S410), each change's
  /// enclosing symbol, and the symbols it declares at each end, with the
  /// parts its server lacks (S198), read by its language's server as a
  /// device shows the file, and kept by its blobs, so one shown again is
  /// read from memory. With [commit], by its key or its sha, the file as
  /// that commit changed it, at its first parent and at itself, as History
  /// opens it (S410). Null for a binary or generated file, one of no
  /// language, or one its server can't read now.
  Future<ReviewCode?> code(
    Session session,
    int pageId,
    String path, {
    String? commit,
  }) => RuddrServices.ownerVoice.checked(
    session,
    () => RuddrServices.reviews.code(pageId, path, commit: commit),
  );

  /// The blame of the file at [path] in review [pageId], at its folder's
  /// head (S199): each line's commit, who wrote it, when, and its
  /// subject, a line Ruddr's team landed naming its units, and one not
  /// committed yet as such; null when its folder moved as it was read,
  /// asked again at its new head. No lines for a file git can't blame
  /// there. With [commit], by its key or its sha, at that commit, as
  /// History opens its file (S440): each line's commit as of it, never
  /// null.
  Future<ReviewBlame?> blame(
    Session session,
    int pageId,
    String path, {
    String? commit,
  }) => RuddrServices.ownerVoice.checked(
    session,
    () => RuddrServices.reviews.blame(pageId, path, commit: commit),
  );

  /// Your [text] in GitHub's thread [thread] of PR review [pageId], by its
  /// first comment's id, with its [images] and [chips] as `pages.note`
  /// takes them (S258): your first there begins a note of its own, quoting
  /// its comments for the agent; with [draft], it's Draft comment, asking
  /// the agent for your reply, which [text] may leave blank. Returns its
  /// entry. With [sendId], the app's id for it, it's taken once (S491): a
  /// call of an id taken before writes nothing, and is answered with that
  /// one's entry, as a chat's send is (S301); an app built before S491
  /// calls without. An agent's process is refused (§20, Only the app
  /// speaks for you).
  /// Taken, it empties the [box] it was written in (S748; `drafts.set`).
  Future<PageEntry> noteOnGitHub(
    Session session,
    int pageId,
    int thread,
    String text,
    bool draft, {
    List<ChatImage>? images,
    List<MessageChip>? chips,
    String? sendId,
    DraftPlace? box,
  }) => RuddrServices.ownerVoice.speak(session, () async {
    return RuddrServices.sentFrom(
      box,
      sendId,
      () => RuddrServices.reviews.noteOnGitHub(
        pageId,
        thread,
        text,
        draft: draft,
        images: images ?? const [],
        chips: chips ?? const [],
        sendId: sendId,
      ),
    );
  });

  /// Draft comment in note [note]'s thread of PR review [pageId] (S258):
  /// your [text], which may be blank, asking the agent for your reply on
  /// GitHub, in a thread on lines, one of GitHub's, or your review's
  /// summary's, with its [chips] as a page's note has them (S757). Returns
  /// its entry. With [sendId], the app's id for it, it's
  /// taken once (S491), as [noteOnGitHub]'s is. An agent's process is
  /// refused.
  /// Taken, it empties the [box] it was written in (S748; `drafts.set`).
  Future<PageEntry> askDraft(
    Session session,
    int pageId,
    String note,
    String text, {
    List<MessageChip>? chips,
    String? sendId,
    DraftPlace? box,
  }) => RuddrServices.ownerVoice.speak(session, () async {
    return RuddrServices.sentFrom(
      box,
      sendId,
      () => RuddrServices.reviews.askDraft(
        pageId,
        note,
        text,
        chips: chips ?? const [],
        sendId: sendId,
      ),
    );
  });

  /// Draft comment on your review of PR review [pageId] (S258): your
  /// [text], which may be blank, asking the agent for its summary, with its
  /// [chips] as a page's note has them (S757). Returns its entry. With
  /// [sendId], the app's id for it, it's taken once (S714): a call of an id
  /// taken before writes nothing, and is answered with the entry that one
  /// made; an app built before S714 calls without. An agent's process is
  /// refused.
  /// Taken, it empties the [box] it was written in (S748; `drafts.set`).
  Future<PageEntry> askSummary(
    Session session,
    int pageId,
    String text, {
    List<MessageChip>? chips,
    String? sendId,
    DraftPlace? box,
  }) => RuddrServices.ownerVoice.speak(session, () async {
    return RuddrServices.sentFrom(
      box,
      sendId,
      () => RuddrServices.reviews.askSummary(
        pageId,
        text,
        chips: chips ?? const [],
        sendId: sendId,
      ),
    );
  });

  /// Your edit of the draft in note [note]'s thread of PR review [pageId]
  /// (S258): [text] in its place. Your comment on the note's lines comes so too
  /// (A786): it [adds] your new words alone, which go under the draft that stands
  /// there as it's taken, a blank line between, and [text] is both as you saw
  /// them, for a server from before that. Returns its entry. With [sendId], the
  /// app's id for it, it's taken once (S497): a call of an id taken before
  /// changes nothing, and is answered with the draft that one made, as
  /// [noteOnGitHub]'s is; an app built before S497 calls without. An
  /// agent's process is refused.
  /// Taken, it empties the [box] it was written in (S748; `drafts.set`).
  Future<PageEntry> editDraft(
    Session session,
    int pageId,
    String note,
    String text, {
    String? sendId,
    DraftPlace? box,
    String? adds,
  }) => RuddrServices.ownerVoice.speak(session, () async {
    return RuddrServices.sentFrom(
      box,
      sendId,
      () => RuddrServices.reviews.editDraft(
        pageId,
        note,
        text,
        sendId: sendId,
        adds: adds,
      ),
    );
  });

  /// Comment in GitHub's thread [thread] of PR review [pageId], by its
  /// first comment's id (S492; gh-reply/p1 A): your [text] as the thread's
  /// draft, yours, which Post review sends with your review: with [joins]
  /// under one that stands, a blank line between (A620), or in its place, as
  /// from an app before that. Its agent hears nothing of it. Returns the draft's
  /// entry. With [sendId], the app's id for it, it's taken once, as
  /// [editDraft]'s is (S497): a call of an id taken before changes
  /// nothing, and is answered with the draft that one made. An agent's
  /// process is refused (§20, Only the app speaks for you).
  /// Taken, it empties the [box] it was written in (S748; `drafts.set`).
  Future<PageEntry> commentOnGitHub(
    Session session,
    int pageId,
    int thread,
    String text, {
    String? sendId,
    DraftPlace? box,
    bool? joins,
  }) => RuddrServices.ownerVoice.speak(session, () async {
    return RuddrServices.sentFrom(
      box,
      sendId,
      () => RuddrServices.reviews.commentOnGitHub(
        pageId,
        thread,
        text,
        sendId: sendId,
        joins: joins ?? false,
      ),
    );
  });

  /// Start a review, or Add review comment once one waits (S516; review.md,
  /// A note's card): your [text] as your comment on GitHub on [path], a
  /// file's lines at the commit [address] names, the review's head when
  /// null, as `pages.note` takes them, of PR review [pageId], drafted into
  /// your review, which Post review sends. It stands as the lines' thread,
  /// Pending, yours to edit or discard, and its agent hears nothing of it.
  /// Returns the draft's entry. With [sendId], the app's id for it, it's
  /// taken once, as [commentOnGitHub]'s is. An agent's process is refused.
  /// Taken, it empties the [box] it was written in (S748; `drafts.set`).
  Future<PageEntry> commentOnLines(
    Session session,
    int pageId,
    String path,
    String? address,
    String text, {
    String? sendId,
    DraftPlace? box,
  }) => RuddrServices.ownerVoice.speak(session, () async {
    return RuddrServices.sentFrom(
      box,
      sendId,
      () => RuddrServices.reviews.commentOnLines(
        pageId,
        path,
        address,
        text,
        sendId: sendId,
      ),
    );
  });

  /// Add single comment (S516; review.md, A note's card): your [text] as
  /// your comment on GitHub on [path]'s lines of PR review [pageId] at
  /// [address], as [commentOnLines] takes them, posted now, alone, as one
  /// review comment: the click is its Post, after a Post under way. Its
  /// thread on GitHub comes with the review's next read. Returns its
  /// draft's entry, its `posted` entry after it in the page's thread; a
  /// draft GitHub refused, or didn't answer for, stays one, the call
  /// failing in GitHub's words. With [sendId], the app's id for it, it's
  /// taken once: sent again, it posts nothing. An agent's process is
  /// refused.
  /// Taken, it empties the [box] it was written in (S748; `drafts.set`).
  Future<PageEntry> commentOnLinesNow(
    Session session,
    int pageId,
    String path,
    String? address,
    String text, {
    String? sendId,
    DraftPlace? box,
  }) => RuddrServices.ownerVoice.speak(session, () async {
    return RuddrServices.sentFrom(
      box,
      sendId,
      () => RuddrServices.reviews.commentOnLinesNow(
        pageId,
        path,
        address,
        text,
        sendId: sendId,
      ),
    );
  });

  /// Draft comment from a new note's card (S516; review.md, A note's
  /// card): your note on [path]'s lines of PR review [pageId] at
  /// [address], as [commentOnLines] takes them, with its [images] and
  /// [chips] as `pages.note` takes them, asking its agent for your comment
  /// on GitHub there, which [text] may leave blank. Its agent's draft
  /// stands as the lines' draft until Post review. Returns its entry. With
  /// [sendId], the app's id for it, it's taken once (S491). An agent's
  /// process is refused.
  /// Taken, it empties the [box] it was written in (S748; `drafts.set`).
  ///
  /// On the review itself, `review` for [path] and no [address], it's Draft
  /// reply from the box at the foot of its PR's Conversation (A784): its agent
  /// drafts your comment there, which waits for Post reply, and it [takes] that
  /// box's draft of that number, as `pages.note` takes an issue's.
  Future<PageEntry> draftOnLines(
    Session session,
    int pageId,
    String path,
    String? address,
    String text, {
    List<ChatImage>? images,
    List<MessageChip>? chips,
    String? sendId,
    DraftPlace? box,
    int? takes,
  }) => RuddrServices.ownerVoice.speak(session, () async {
    return RuddrServices.sentFrom(
      box,
      sendId,
      () => RuddrServices.reviews.draftOnLines(
        pageId,
        path,
        address,
        text,
        images: images ?? const [],
        chips: chips ?? const [],
        sendId: sendId,
        takes: takes,
      ),
    );
  });

  /// What review [pageId]'s GitHub threads' boxes write, [box] Note or
  /// Comment, as their switch sets it (S492; gh-reply/p1 A): the review
  /// keeps it, and every device following it is told its state. An
  /// agent's process is refused.
  Future<void> setBox(Session session, int pageId, ReviewBox box) =>
      RuddrServices.ownerVoice.speak(session, () async {
        await RuddrServices.reviews.setBox(pageId, box);
      });

  /// Make it the draft on its agent's reply [answer], as `n4`, in PR review
  /// [pageId] (S304): its words become its thread's draft, drafted by the
  /// agent. Returns its entry. An agent's process is refused.
  Future<PageEntry> makeDraft(Session session, int pageId, String answer) =>
      RuddrServices.ownerVoice.speak(session, () async {
        return RuddrServices.reviews.makeDraft(pageId, answer);
      });

  /// Resolve on GitHub's thread [thread] of PR review [pageId], by its
  /// first comment's id (S304): resolved here, GitHub's thread left as it
  /// is, no agent told. Returns the resolve's entry. An agent's process is
  /// refused.
  ///
  /// With [sendId], the app's id for it, it's taken once and its entry
  /// carries it, as a page's Resolve is (S714; `pages.resolveNote`).
  Future<PageEntry> resolveHere(
    Session session,
    int pageId,
    int thread, {
    String? sendId,
  }) => RuddrServices.ownerVoice.speak(session, () async {
    return RuddrServices.reviews.resolveHere(pageId, thread, sendId: sendId);
  });

  /// ✓ on GitHub's thread [thread] of PR review [pageId], by its first
  /// comment's id, or with [resolved] false its opening again, on GitHub, as
  /// you, with no comment (S1006; review.md, *✓ on a GitHub thread resolves it
  /// on GitHub too*). Your talk with your agent in it is resolved with it
  /// here, and opens again with it; no agent is told. Returns the thread as it
  /// stands then, which the review's devices are told too. One that stands so
  /// on GitHub already is done.
  ///
  /// With [onGitHubAlone], only the one on GitHub moves, and your talk stands
  /// as it does (A787): for a thread you had resolved here alone before, whose
  /// ✓ and its Undo leave it resolved here.
  ///
  /// An app from before it calls [resolveHere], which stays here alone, and so
  /// does this one for a thread GitHub doesn't let you resolve
  /// ([ReviewGitHubThread.canMove]).
  ///
  /// It fails with [AgentException]: `notFound` for no such review, or no
  /// such thread as last read; `invalid` for a review of no PR; `failed` with
  /// GitHub's own words for what it refused, and for one it didn't answer; and
  /// `unavailable` with GitHub off on this server. An agent's process is
  /// refused before GitHub is asked anything.
  Future<ReviewGitHubThread> resolveThread(
    Session session,
    int pageId,
    int thread,
    bool resolved, {
    bool? onGitHubAlone,
  }) => RuddrServices.ownerVoice.speak(session, () async {
    return RuddrServices.reviews.resolveThread(
      pageId,
      thread,
      resolved: resolved,
      onGitHubAlone: onGitHubAlone ?? false,
    );
  });

  /// Your discard of the draft in note [note]'s thread of PR review
  /// [pageId] (S258): it never reaches GitHub. Returns its entry. An
  /// agent's process is refused.
  Future<PageEntry> discardDraft(Session session, int pageId, String note) =>
      RuddrServices.ownerVoice.speak(session, () async {
        return RuddrServices.reviews.discardDraft(pageId, note);
      });

  /// Post's sheet of PR review [pageId] (S258; github.md, Post shows what
  /// leaves), read again from GitHub as it opens: what it sends, in order,
  /// as whom, who GitHub notifies, and its stamp for [post]. An agent's
  /// process is refused.
  Future<ReviewPostSheet> postSheet(Session session, int pageId) =>
      RuddrServices.ownerVoice.speak(session, () async {
        return RuddrServices.reviews.postSheet(pageId);
      });

  /// Post review of PR review [pageId] (S258; github.md, What Post sends),
  /// on your click on its sheet, with your [verdict] and [summary]: its
  /// sheet read again, nothing sent when it moved since [stamp]. Returns
  /// what it sent. An agent's process is refused.
  /// Posted, it empties the [box] its summary was written in (S748;
  /// `drafts.set`).
  Future<ReviewPosted> post(
    Session session,
    int pageId,
    ReviewVerdict verdict,
    String summary,
    String stamp, {
    DraftPlace? box,
  }) => RuddrServices.ownerVoice.speak(session, () async {
    return RuddrServices.sentFrom(
      box,
      null,
      () => RuddrServices.reviews.post(pageId, verdict, summary, stamp),
    );
  });
}
