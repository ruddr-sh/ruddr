/// The words an ask's box comes with, for an agent to work on a PR's review,
/// one of its checks or an issue (github.md, *Ask an agent*, *Start*). The
/// app writes them in the box, and the server knows them by these same words:
/// left as they came, they're none of yours (S900).
library;

const _review = ': read its change, then leave your notes on its lines.';
const _issue =
    ': read it and its comments, then show me your plan before implementing.';

/// [_issue]'s words before A806, which an app from before still sends, and a
/// draft kept since then can hold.
const _issueBefore =
    ': read it and its comments, then show me your plan before you change '
    'anything.';
const _failed = ': find why.';
const _running = ': tell me how it ends.';
const _ended = ': read its log, then tell me what it says.';

String _on(int? number) => number == null ? '' : ' on #$number';

/// What Ask an agent's box comes with for the review of PR [number].
String reviewAsk(int? number) =>
    'Review${number == null ? '' : ' #$number'}$_review';

/// What Start's box comes with for issue [number].
String issueAsk(int number) => 'Work on #$number$_issue';

/// Every ask Start's box has come with for issue [number], [issueAsk] first:
/// one left as any of them is none of yours.
List<String> issueAsks(int number) => [
  issueAsk(number),
  'Work on #$number$_issueBefore',
];

/// What Ask an agent's box comes with for check [name] of PR [number], which
/// failed.
String failedCheckAsk(String name, int? number) =>
    '$name failed${_on(number)}$_failed';

/// [failedCheckAsk], for a check that was cancelled (S897).
String cancelledCheckAsk(String name, int? number) =>
    '$name was cancelled${_on(number)}$_failed';

/// [failedCheckAsk], for a check that still runs.
String runningCheckAsk(String name, int? number) =>
    '$name still runs${_on(number)}$_running';

/// [failedCheckAsk], for a check that passed, or was left out.
String endedCheckAsk(String name, int? number) => '$name${_on(number)}$_ended';

/// What Ask an agent's box can come with for check [name] of PR [number],
/// whichever way the check stands.
List<String> checkAsks(String name, int? number) => [
  failedCheckAsk(name, number),
  cancelledCheckAsk(name, number),
  runningCheckAsk(name, number),
  endedCheckAsk(name, number),
];
