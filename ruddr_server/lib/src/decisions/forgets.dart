part of 'decision_service.dart';

/// Forgets what a deleted project kept here (S837; ProjectDeletes): its
/// decisions, its pages and its reviews, with their threads, marks and
/// pictures, and what it kept of GitHub's: its PRs' pins and those ignored,
/// its collaborators, its issues' links, places and replies. The files its
/// pages were drawn from stay where they are.
final class _Forgets {
  _Forgets(this._decisions);

  final DecisionService _decisions;

  PageService get _pages => _decisions.pages;
  ReviewService get _reviews => _decisions.reviews;

  /// Forgets project [projectId]'s. Asked again, as after a stop midway, it
  /// takes what's left.
  Future<void> project(int projectId) async {
    await _decisions._read.future;
    for (final page in _pagesOf(projectId)) {
      if (page.kind == PageKind.review) await _reviews._unfollow(page.id!);
    }
    await _decisions._write(() async {
      final decisions = [
        for (final row in _decisions._rows.values)
          if (row.projectId == projectId) row,
      ];
      final pages = _pagesOf(projectId);
      final pictures = await _picturesOf(decisions, pages);
      await _rowsOf(projectId, {for (final page in pages) page.id!});
      for (final row in decisions) {
        _decisions
          .._rows.remove(row.id)
          .._lastNoted.remove(row.id)
          .._lines.remove(row.id)
          .._serverChecks.remove(row.id)
          .._addressed.remove(row.folder)
          .._letGo(row.folder);
      }
      for (final page in pages) {
        _pages
          .._rows.remove(page.id)
          .._lastYours.remove(page.id)
          .._held.remove(page.id)
          .._left.remove(page.id)
          .._lines.remove(page.id)
          .._versions.remove(page.folder)
          .._titles.remove(page.folder);
        _decisions._threads.forget('${_decisions.directory}/${page.folder}');
        _reviews._forgetPage(page.id!);
      }
      _reviews._forgetProject(projectId);
      for (final kept in ['decisions', 'pages']) {
        final folder = Directory('${_decisions.directory}/$kept/$projectId');
        if (await folder.exists()) await folder.delete(recursive: true);
      }
      _dropPictures(pictures);
      _tell();
    });
    _decisions._answers.moved();
  }

  List<Page> _pagesOf(int projectId) => [
    for (final page in _pages._rows.values)
      if (page.projectId == projectId) page,
  ];

  /// The pictures the threads of [decisions] and [pages] hold, by where
  /// they're kept.
  Future<Map<ImageFolder, Set<String>>> _picturesOf(
    List<Decision> decisions,
    List<Page> pages,
  ) async {
    final pictures = <ImageFolder, Set<String>>{};
    void take(ImageFolder folder, List<Map<String, Object?>> thread) =>
        (pictures[folder] ??= {}).addAll([
          for (final entry in thread) ...DecisionService._imagesIn(entry),
        ]);
    for (final row in decisions) {
      take(ImageFolder.chat(row.chatId), await _decisions._threadOf(row));
    }
    for (final page in pages) {
      take(
        DecisionService._imagesFolderOf(page),
        await _pages._threadOf(page),
      );
    }
    return pictures;
  }

  /// Removes [pictures] from where they're kept.
  void _dropPictures(Map<ImageFolder, Set<String>> pictures) {
    final store = _decisions.images;
    if (store == null) return;
    for (final MapEntry(key: folder, value: ids) in pictures.entries) {
      store.dropIn(folder, [for (final id in ids) store.pathIn(folder, id)]);
    }
  }

  /// Deletes the rows of project [projectId], and of its [pages], in one
  /// transaction.
  Future<void> _rowsOf(int projectId, Set<int> pages) => _decisions.withSession(
    (session) => session.db.transaction((tx) async {
      await Decision.db.deleteWhere(
        session,
        where: (t) => t.projectId.equals(projectId),
        transaction: tx,
      );
      await ReviewMark.db.deleteWhere(
        session,
        where: (t) => t.pageId.inSet(pages),
        transaction: tx,
      );
      await ReviewPartMark.db.deleteWhere(
        session,
        where: (t) => t.pageId.inSet(pages),
        transaction: tx,
      );
      await ReviewedCommit.db.deleteWhere(
        session,
        where: (t) => t.pageId.inSet(pages),
        transaction: tx,
      );
      await ReviewNoteCommits.db.deleteWhere(
        session,
        where: (t) => t.pageId.inSet(pages),
        transaction: tx,
      );
      await ReviewPush.db.deleteWhere(
        session,
        where: (t) => t.pageId.inSet(pages),
        transaction: tx,
      );
      await ReviewFolder.db.deleteWhere(
        session,
        where: (t) => t.pageId.inSet(pages),
        transaction: tx,
      );
      await ReviewUnit.db.deleteWhere(
        session,
        where: (t) => t.pageId.inSet(pages),
        transaction: tx,
      );
      await Review.db.deleteWhere(
        session,
        where: (t) => t.pageId.inSet(pages),
        transaction: tx,
      );
      await IssueNotePlace.db.deleteWhere(
        session,
        where: (t) => t.pageId.inSet(pages),
        transaction: tx,
      );
      await Page.db.deleteWhere(
        session,
        where: (t) => t.projectId.equals(projectId),
        transaction: tx,
      );
      await WorkKept.db.deleteWhere(
        session,
        where: (t) => t.projectId.equals(projectId),
        transaction: tx,
      );
      await PullRequestPin.db.deleteWhere(
        session,
        where: (t) => t.projectId.equals(projectId),
        transaction: tx,
      );
      await PullRequestIgnore.db.deleteWhere(
        session,
        where: (t) => t.projectId.equals(projectId),
        transaction: tx,
      );
      await CollaboratorLogin.db.deleteWhere(
        session,
        where: (t) => t.projectId.equals(projectId),
        transaction: tx,
      );
      await IssueChat.db.deleteWhere(
        session,
        where: (t) => t.projectId.equals(projectId),
        transaction: tx,
      );
      await IssueYours.db.deleteWhere(
        session,
        where: (t) => t.projectId.equals(projectId),
        transaction: tx,
      );
      await IssueReplyDraft.db.deleteWhere(
        session,
        where: (t) => t.projectId.equals(projectId),
        transaction: tx,
      );
    }),
  );

  /// Tells every watcher what's left, as each stream begins: an app from
  /// before knows no other word for what's gone.
  void _tell() {
    if (!_decisions._changes.isClosed) {
      _decisions._changes.add(
        DecisionEvent(
          kind: DecisionEventKind.snapshot,
          decisions: _decisions._rows.values.toList(),
        ),
      );
    }
    if (!_pages._changes.isClosed) {
      _pages._changes.add(
        PageEvent(
          kind: PageEventKind.snapshot,
          pages: _pages._rows.values.toList(),
        ),
      );
    }
  }
}
