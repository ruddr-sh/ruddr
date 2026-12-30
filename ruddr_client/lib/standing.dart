/// Where a thing stands, and whether it waits on you (navigation.md, *Every
/// list in three groups*): a page, a thread on one, a decision and a row of
/// a project's work. The one rule the app's lists and the server's numbers
/// of a project count by (S621). It takes plain values, each side's models
/// mapped onto these. Apart from the client's main library, as it holds no
/// protocol.
library;

/// Where something stands in a list, the group it is under (navigation.md,
/// *Every list in three groups*): waiting on you, answered and waiting on
/// its agent, or settled. Each list shows its groups in this order, each
/// while it holds any.
enum Standing {
  waiting('Waiting on you'),
  answered('Answered'),
  settled('Settled');

  const Standing(this.label);

  /// Its section's name, as its heading says it.
  final String label;
}

/// Whom an open decision waits on (design page 2's round 2, S76): you as it
/// opens, and again once its agent replies; its agent once you answer it or
/// write a note, until it replies.
enum WaitsOn { you, agent }

/// Whose turn an open decision is ([decisionTurnOf]).
enum DecisionTurn {
  /// Yours: as it opened, or since its agent replied.
  you,

  /// Its agent's: it has your answer or your note.
  agent,

  /// Your answer to it waits with its page's notes for Send notes (S136;
  /// decisions.md, *An answer waits with them*).
  send,
}

/// Whose turn a decision is: none once it's no longer [open]; its agent's
/// while it [waitsOn] it; your Send's while it waits on no one with your
/// answer, [answered]; else yours, as for one whose server doesn't say whom
/// it waits on, from before S76.
DecisionTurn? decisionTurnOf({
  required bool open,
  required WaitsOn? waitsOn,
  required bool answered,
}) => switch (waitsOn) {
  _ when !open => null,
  WaitsOn.agent => DecisionTurn.agent,
  null when answered => DecisionTurn.send,
  _ => DecisionTurn.you,
};

/// Whether your note, write or answer numbered [number], as 3 for `n3`, on a
/// page or on one of its questions waits to be sent (S81, S136): the page's
/// notes go [together], it came after the last Send notes, [sentUpTo], and
/// its agent wasn't given it, [watchedUpTo] the latest it was.
bool waitsToBeSent(
  int number, {
  required bool together,
  required int sentUpTo,
  required int watchedUpTo,
}) => together && number > sentUpTo && number > watchedUpTo;

/// Whether a row of a project's work waits on you (review.md, *A Code door
/// on each chat*): under [waitingOnYou], or, its review closed, under
/// Reviewed with a thread for you, [asksYou] (S291).
bool workWaitsOnYou({required bool waitingOnYou, required bool asksYou}) =>
    waitingOnYou || asksYou;

/// Where one thread of a page stands (navigation.md, *Every list in three
/// groups*; A151's answer 7), read from its entries in their order: the
/// entry that starts it, then each that writes in it, replies in it,
/// drafts in it for GitHub or closes it.
///
/// It's open while words in it, yours or the note its agent started it
/// with, came after the last it was closed up to (pages.md, *S52's rule* 3
/// and 4), and it stands by who had the last word.
///
/// Its draft for GitHub (S258) is a word of whoever wrote it, and so is
/// what becomes of it: your edit, your discard and your Post are yours
/// (A717). None of them opens it or closes it.
final class ThreadStanding {
  /// A thread that begins with entry [number], as 3 for `n3`: a note, its
  /// [agents] own (S333) or yours.
  ThreadStanding(int number, {bool agents = false})
    : _openedUpTo = number,
      _agentsLast = agents;

  int _openedUpTo;

  /// How far it was closed; null while nothing closed it.
  int? _closedUpTo;

  /// The number of the draft for GitHub that stands in it; null for none.
  int? _draft;

  bool _agentsLast;

  /// Whether its last word is its agent's: a reply or a draft for GitHub
  /// after all of yours, or its own note with none of yours after it.
  bool get agentsLast => _agentsLast;

  /// The number of the latest words that open it: yours, or its agent's own
  /// note that started it.
  int get openedUpTo => _openedUpTo;

  /// Whether nothing closed it, or words in it came after the last it was
  /// closed up to.
  bool get open => switch (_closedUpTo) {
    final closedUpTo? => _openedUpTo > closedUpTo,
    null => true,
  };

  /// Waiting on you while open with its agent's word last, a reply or a
  /// draft for GitHub you haven't answered; answered while open with yours
  /// last, waiting on its agent, even while those words wait for Send notes
  /// (S81), or for Post review (A717): they wait on your Send or your Post,
  /// not on you, and its button counts them (small/p1 A; A205), as your
  /// answer that waits with them leaves its question answered (S136);
  /// settled once closed.
  Standing get standing => !open
      ? Standing.settled
      : _agentsLast
      ? Standing.waiting
      : Standing.answered;

  /// You wrote entry [number] in it, which opens it again.
  void wrote(int number) {
    if (number > _openedUpTo) _openedUpTo = number;
    _agentsLast = false;
  }

  /// Its agent replied in it.
  void replied() => _agentsLast = true;

  /// Its draft for GitHub was written, entry [number]: by its agent, or
  /// [byYou], your edit or your comment.
  void drafted(int number, {required bool byYou}) {
    _draft = number;
    _agentsLast = !byYou;
  }

  /// You discarded its draft for GitHub.
  void discarded() {
    _draft = null;
    _agentsLast = false;
  }

  /// You posted its draft for GitHub, entry [sent], or the one that stood
  /// where null. Whether that's its last word: a draft written while it went
  /// stands, and is.
  bool posted(int? sent) {
    if (sent != null && _draft != null && sent != _draft) return false;
    _draft = null;
    _agentsLast = false;
    return true;
  }

  /// A resolve, or a version that answers it, closed it up to [number], the
  /// latest of your words its agent had been given.
  void closed(int number) {
    if (number > (_closedUpTo ?? -1)) _closedUpTo = number;
  }

  /// Words of yours on their way in it open it again, before the server took
  /// them (A425), and so do you with none, as you open GitHub's thread that
  /// it's in again (S1006): it stands by its last word that's there, as one
  /// nothing closed.
  void openedAgain() => _closedUpTo = null;
}

/// What of a page waits, on you or on its agent, by kind, and so where it
/// stands in its lists (navigation.md, *Every list in three groups*: a
/// page stands for its questions, and its threads with them).
final class PageStanding {
  const PageStanding({
    this.questions = 0,
    this.toSend = 0,
    this.threads = 0,
    this.questionsOnAgent = 0,
    this.threadsOnAgent = 0,
  });

  /// What of a page waits, by where each of its [threads] stands, whose
  /// turn each of its [questions] is, and how many of your notes on it and
  /// on them wait to be sent, [toSend] ([waitsToBeSent]): words of yours
  /// waiting to be sent are counted there alone (A205's ruling).
  factory PageStanding.of({
    required Iterable<Standing> threads,
    required Iterable<DecisionTurn?> questions,
    required int toSend,
  }) {
    var waiting = 0;
    var answered = 0;
    for (final standing in threads) {
      if (standing == Standing.waiting) waiting++;
      if (standing == Standing.answered) answered++;
    }
    var onYou = 0;
    var onAgent = 0;
    for (final turn in questions) {
      if (turn == DecisionTurn.you) onYou++;
      if (turn == DecisionTurn.agent) onAgent++;
    }
    return PageStanding(
      questions: onYou,
      toSend: toSend,
      threads: waiting,
      questionsOnAgent: onAgent,
      threadsOnAgent: answered,
    );
  }

  /// How many of its questions wait on you.
  final int questions;

  /// How many of your notes on it and its questions wait to be sent (S81).
  final int toSend;

  /// How many of its threads wait on you: open, their last word their
  /// agent's.
  final int threads;

  /// How many of its questions wait on its agent, with your answer or note.
  final int questionsOnAgent;

  /// How many of its threads wait on its agent: open, their last word
  /// yours. One whose last words wait to be sent counts too, which shows
  /// nowhere: [toSend] stands the page waiting on you meanwhile.
  final int threadsOnAgent;

  /// Waiting while one of its questions or threads waits on you, or a note
  /// of yours waits to be sent; answered while none does and one waits on
  /// its agent; settled once none is open.
  Standing get standing => questions + toSend + threads > 0
      ? Standing.waiting
      : questionsOnAgent + threadsOnAgent > 0
      ? Standing.answered
      : Standing.settled;

  @override
  bool operator ==(Object other) =>
      other is PageStanding &&
      other.questions == questions &&
      other.toSend == toSend &&
      other.threads == threads &&
      other.questionsOnAgent == questionsOnAgent &&
      other.threadsOnAgent == threadsOnAgent;

  @override
  int get hashCode =>
      Object.hash(questions, toSend, threads, questionsOnAgent, threadsOnAgent);
}
