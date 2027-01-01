part of 'decision_service.dart';

/// What a review's card in the chat says beside the code it holds (S1022;
/// review.md, *A PR's card in the chat says how it stands*): where its row
/// stands in Work, and how its PR stands on GitHub ([_KnownPulls]). Its row in
/// Work says the same.
///
/// **It's told as it moves, and once** ([tell]): the chats that hold the card,
/// by [ReviewService._cards], and its row in Work, with nothing of the review
/// counted again ([_WorkRows.said]). It's kept with the card on the review's
/// row ([Review.card]), so the first card after a restart says what it said,
/// and nothing is told until something moved.
///
/// **Where its row stands** ([groupOf]) is worked out from what the review was
/// read for already: why it waits on you ([waitsRead]), as its page is summed,
/// and whether anything of it is left to review ([leftIs]), as its state is
/// made. It reads git for neither. One that nobody read since the server started
/// is counted, once, where what its card kept doesn't say it; that reads git, so
/// it waits for the start to set off what follows git ([follow]).
final class _ReviewCards {
  _ReviewCards(this._reviews);

  final ReviewService _reviews;

  /// Where each review's row stands in Work, once it was worked out since the
  /// server started, by its page's id; as it closed, for one that did.
  final _groups = <int, ReviewGroup>{};

  /// Whether each review waits on you, by its page's id: of those Work lists.
  final _waits = <int, bool>{};

  /// Whether each review holds a change you haven't marked, or a commit since
  /// your review, by its page's id.
  final _left = <int, bool>{};

  /// What each review's card was last told to say, by its page's id.
  final _told = <int, String>{};

  /// The reviews whose card waits to be kept as it stands, by their pages' ids.
  final _unkept = <int>{};

  /// The reviews to count once the start sets off what follows git, by their
  /// pages' ids; null from then on, as each is counted at once.
  Set<int>? _uncounted = {};

  /// The start sets off what follows git, its list ready (DecisionService.follow,
  /// S545): the reviews that waited for it are counted, of those that nothing read
  /// meanwhile.
  void follow() {
    final waited = _uncounted;
    _uncounted = null;
    waited?.forEach(_regroup);
  }

  /// [card], review [row]'s as its row keeps it, as it stands now.
  ChatReview asItStands(Review row, ChatReview card) =>
      card.copyWith(group: groupOf(row), pull: _reviews._known.of(row));

  /// [card], as review [row]'s row keeps it: where it stood in Work as it
  /// closed among it, for its return.
  ChatReview kept(Review row, ChatReview card) => card.copyWith(
    group: _groups[row.pageId] ?? row.card?.group,
    pull: _reviews._known.of(row),
  );

  /// Where review [row]'s row stands in Work; null while it isn't known.
  ReviewGroup? groupOf(Review row) => row.closed != null
      ? ReviewGroup.reviewed
      : _groups[row.pageId] ?? row.card?.group;

  /// Where a review's row stands in Work, one [closed] or not: Waiting on you
  /// while it [waits], To review while anything of it is [left], else
  /// Reviewed. One that closed, its row kept for your words on it, is Reviewed
  /// whatever waits (S291).
  static ReviewGroup standsAs({
    required bool closed,
    required bool waits,
    required bool left,
  }) => closed
      ? ReviewGroup.reviewed
      : waits
      ? ReviewGroup.waitingOnYou
      : left
      ? ReviewGroup.toReview
      : ReviewGroup.reviewed;

  /// Review [pageId], one Work lists, [waits] on you or not.
  void waitsRead(int pageId, {required bool waits}) {
    _waits[pageId] = waits;
    _regroup(pageId);
  }

  /// Whether anything of review [pageId] is [left] to review, as it was just
  /// read.
  void leftIs(int pageId, {required bool left}) {
    if (_left[pageId] == left) return;
    _left[pageId] = left;
    _regroup(pageId);
  }

  void _regroup(int pageId) {
    final row = _reviews._rows[pageId];
    final waits = _waits[pageId];
    if (row == null || row.closed != null || waits == null) return;
    // One not read since the server started has left what it had.
    final left =
        _left[pageId] ??
        switch (groupOf(row)) {
          _ when ReviewService._awaitsCode(row) => true,
          ReviewGroup.toReview => true,
          ReviewGroup.reviewed => false,
          _ => null,
        };
    if (!waits && left == null) {
      // It waited on you as the server started, which hid the rest: counted
      // once, which says so ([leftIs]). One whose card is from before S1022 says
      // nothing until it's read.
      if (row.card?.size == null) return;
      if (_uncounted case final waiting?) {
        waiting.add(pageId);
      } else {
        unawaited(_count(pageId));
      }
      return;
    }
    _groups[pageId] = standsAs(
      closed: false,
      waits: waits,
      left: left ?? false,
    );
    tell(pageId);
  }

  Future<void> _count(int pageId) async {
    try {
      await _reviews._workCountOf(pageId);
    } on Object catch (error) {
      _reviews._decisions._log.couldNot('count review $pageId', error);
    }
  }

  /// Tells review [pageId]'s card and its row in Work, once what they say of
  /// where it stands moved.
  void tell(int pageId) {
    final row = _reviews._rows[pageId];
    final card = row?.card;
    // One never read has no card yet: its first read tells it.
    if (_reviews._closed || row == null || card == null) return;
    // As it was kept, before anything was told of it.
    final told = _told[pageId] ??= row.closed != null
        ? _saidOf(row)
        : _asJson(card.group, card.pull);
    if (told == _saidOf(row)) return;
    toldNow(pageId);
    _reviews._work.said(pageId);
    _reviews._ons.moved();
    _keep(pageId);
  }

  /// Tells review [pageId]'s card, all it says.
  void toldNow(int pageId) {
    if (_reviews._rows[pageId] case final row?) _told[pageId] = _saidOf(row);
    if (!_reviews._cards.isClosed) _reviews._cards.add(pageId);
  }

  String _saidOf(Review row) => _asJson(groupOf(row), _reviews._known.of(row));

  static String _asJson(ReviewGroup? group, ReviewPull? pull) =>
      jsonEncode([group, pull]);

  /// Keeps review [pageId]'s card on its row as it stands, once for all that
  /// moved meanwhile.
  void _keep(int pageId) {
    if (!_unkept.add(pageId)) return;
    unawaited(
      _reviews
          ._inReview(pageId, () async {
            _unkept.remove(pageId);
            final row = _reviews._rows[pageId];
            final card = row?.card;
            if (row == null || card == null) return;
            final now = kept(row, card);
            if (jsonEncode(now) == jsonEncode(card)) return;
            _reviews._rows[pageId] = await _reviews._updated(
              row.copyWith(card: now),
              (t) => [t.card],
            );
          })
          .catchError((Object error) {
            _reviews._decisions._log.couldNot(
              'keep review $pageId\'s card',
              error,
            );
          }),
    );
  }

  /// Lets go of what's held of review [pageId], whose project was deleted.
  void forget(int pageId) {
    for (final Map<int, Object?> held in [_groups, _waits, _left, _told]) {
      held.remove(pageId);
    }
  }
}
