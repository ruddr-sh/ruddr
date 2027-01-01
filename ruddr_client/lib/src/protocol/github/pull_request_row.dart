/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:ruddr_client/src/protocol/protocol.dart' as _iiuo4gst;
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import '../github/pull_request_issue.dart' as _im3ldyap;
import '../github/pull_request_lane.dart' as _ifrmgeds;
import '../github/pull_request_standing.dart' as _iu80udo2;

/// An open pull request as a project's PRs view lists it (github.md, *PR
/// lanes and a project's PRs*; the GitHub page's Collaborators): what its
/// row draws, as the server reads it from GitHub and works out whose move
/// it is (github.md, *Whose move*).
abstract class PullRequestRow
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  PullRequestRow._({
    required this.number,
    required this.title,
    required this.author,
    required this.avatarUrl,
    required this.byYou,
    required this.closes,
    this.closesElsewhere,
    required this.lane,
    required this.draft,
    required this.dependabot,
    required this.move,
    required this.onYou,
    required this.requestedAgain,
    required this.lines,
    required this.files,
    required this.generatedLines,
    required this.uncounted,
    required this.checks,
    required this.runningChecks,
    required this.failedChecks,
    this.cancelledChecks,
    this.failingCheck,
    required this.openedAt,
    this.pin,
    this.ignored,
    required this.reviewPending,
    this.standing,
  });

  factory PullRequestRow({
    required int number,
    required String title,
    required String author,
    required String avatarUrl,
    required bool byYou,
    required List<_im3ldyap.PullRequestIssue> closes,
    List<_im3ldyap.PullRequestIssue>? closesElsewhere,
    required _ifrmgeds.PullRequestLane lane,
    required bool draft,
    required bool dependabot,
    required String move,
    required bool onYou,
    required bool requestedAgain,
    required int lines,
    required int files,
    required int generatedLines,
    required bool uncounted,
    required int checks,
    required int runningChecks,
    required int failedChecks,
    int? cancelledChecks,
    String? failingCheck,
    required DateTime openedAt,
    int? pin,
    bool? ignored,
    required bool reviewPending,
    _iu80udo2.PullRequestStanding? standing,
  }) = _PullRequestRowImpl;

  factory PullRequestRow.fromJson(Map<String, dynamic> jsonSerialization) {
    return PullRequestRow(
      number: jsonSerialization['number'] as int,
      title: jsonSerialization['title'] as String,
      author: jsonSerialization['author'] as String,
      avatarUrl: jsonSerialization['avatarUrl'] as String,
      byYou: _isc.BoolJsonExtension.fromJson(jsonSerialization['byYou']),
      closes: _iiuo4gst.Protocol()
          .deserialize<List<_im3ldyap.PullRequestIssue>>(
            jsonSerialization['closes'],
          ),
      closesElsewhere: jsonSerialization['closesElsewhere'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_im3ldyap.PullRequestIssue>>(
              jsonSerialization['closesElsewhere'],
            ),
      lane: _ifrmgeds.PullRequestLane.fromJson(
        (jsonSerialization['lane'] as String),
      ),
      draft: _isc.BoolJsonExtension.fromJson(jsonSerialization['draft']),
      dependabot: _isc.BoolJsonExtension.fromJson(
        jsonSerialization['dependabot'],
      ),
      move: jsonSerialization['move'] as String,
      onYou: _isc.BoolJsonExtension.fromJson(jsonSerialization['onYou']),
      requestedAgain: _isc.BoolJsonExtension.fromJson(
        jsonSerialization['requestedAgain'],
      ),
      lines: jsonSerialization['lines'] as int,
      files: jsonSerialization['files'] as int,
      generatedLines: jsonSerialization['generatedLines'] as int,
      uncounted: _isc.BoolJsonExtension.fromJson(
        jsonSerialization['uncounted'],
      ),
      checks: jsonSerialization['checks'] as int,
      runningChecks: jsonSerialization['runningChecks'] as int,
      failedChecks: jsonSerialization['failedChecks'] as int,
      cancelledChecks: jsonSerialization['cancelledChecks'] as int?,
      failingCheck: jsonSerialization['failingCheck'] as String?,
      openedAt: _isc.DateTimeJsonExtension.fromJson(
        jsonSerialization['openedAt'],
      ),
      pin: jsonSerialization['pin'] as int?,
      ignored: jsonSerialization['ignored'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['ignored']),
      reviewPending: _isc.BoolJsonExtension.fromJson(
        jsonSerialization['reviewPending'],
      ),
      standing: jsonSerialization['standing'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_iu80udo2.PullRequestStanding>(
              jsonSerialization['standing'],
            ),
    );
  }

  int number;

  String title;

  /// Its author's login, and the address of their avatar on GitHub, which
  /// opens its row (github-prs/p1 A).
  String author;

  String avatarUrl;

  /// Whether you opened it, which its row says as "you".
  bool byYou;

  /// The issues it closes, as GitHub lists them, those of its own repository
  /// alone, each a badge after its author (github-prs/p2 B).
  List<_im3ldyap.PullRequestIssue> closes;

  /// Those of other repositories that it closes (S1034), each with its own, apart,
  /// as an app before S1034 would take their numbers for its repository's. Null
  /// while the server doesn't know whether it closes any, and from a server before
  /// S1034.
  List<_im3ldyap.PullRequestIssue>? closesElsewhere;

  _ifrmgeds.PullRequestLane lane;

  /// Whether it is a draft, which folds it at its lane's end until it's
  /// marked ready.
  bool draft;

  /// Whether dependabot opened it, which folds it among the lane's
  /// upgrades.
  bool dependabot;

  /// Its tag's words, as *Whose move* says them: "Review requested
  /// again", "Waiting on {author}", "Changes requested" on your own.
  String move;

  /// Whether it's your move, which its tag shows in amber; never for a
  /// draft.
  bool onYou;

  /// Whether its tag is Review requested again, which leads your move.
  bool requestedAgain;

  /// Its review load: the lines and files written by hand, then the lines
  /// of generated code apart, as its repository's .gitattributes marks
  /// them.
  int lines;

  int files;

  int generatedLines;

  /// Whether GitHub left some of its files' lines uncounted, past its
  /// diff's limit, which its load says with a +.
  bool uncounted;

  /// Its CI on its head (`check-runs`, with the older commit statuses):
  /// how many checks ran, none for none, how many of them failed, and the
  /// first that failed, else the first cancelled, by its name; null while
  /// none did.
  int checks;

  /// How many of its checks still run, none once all are done: while
  /// some run and none has failed, its CI reads Running, with how many of
  /// how many are done (S556).
  int runningChecks;

  int failedChecks;

  /// How many were cancelled (S897); null from a
  /// server before it, which counts them among those that ended.
  int? cancelledChecks;

  String? failingCheck;

  /// When it was opened, which its age counts from.
  DateTime openedAt;

  /// Its place among its project's pinned PRs, the lowest first, a pin
  /// taking the next after the last; null while it's not pinned.
  int? pin;

  /// Whether you ignored it, and your review wasn't asked for again since, by
  /// GitHub's time of the request, of you or of a team you're in (S876): it
  /// waits in its lane's fold, and the lane's count leaves it out. Never of
  /// one that's pinned. Null from a server before S876, which has no
  /// `pullRequests.ignore`.
  bool? ignored;

  /// Whether your review of it is pending, not yet submitted: begun on
  /// GitHub, or held here as a draft waiting for Post in the project's
  /// review of it, whether a chat holds that review or not (S567;
  /// github.md: "Left unposted, the row reads 'your review, pending'").
  bool reviewPending;

  /// How it stands on GitHub, who's in its review and what GitHub lets you do
  /// to it (S1006), which its menu offers. Null before the server read it so,
  /// and from a server before S1006: its menu offers none of it.
  _iu80udo2.PullRequestStanding? standing;

  /// Returns a shallow copy of this [PullRequestRow]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  PullRequestRow copyWith({
    int? number,
    String? title,
    String? author,
    String? avatarUrl,
    bool? byYou,
    List<_im3ldyap.PullRequestIssue>? closes,
    List<_im3ldyap.PullRequestIssue>? closesElsewhere =
        const _isc.$UndefinedList<_im3ldyap.PullRequestIssue>(),
    _ifrmgeds.PullRequestLane? lane,
    bool? draft,
    bool? dependabot,
    String? move,
    bool? onYou,
    bool? requestedAgain,
    int? lines,
    int? files,
    int? generatedLines,
    bool? uncounted,
    int? checks,
    int? runningChecks,
    int? failedChecks,
    int? cancelledChecks,
    String? failingCheck,
    DateTime? openedAt,
    int? pin,
    bool? ignored,
    bool? reviewPending,
    _iu80udo2.PullRequestStanding? standing =
        const _UndefinedPullRequestRow$standing(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PullRequestRow',
      'number': number,
      'title': title,
      'author': author,
      'avatarUrl': avatarUrl,
      'byYou': byYou,
      'closes': closes.toJson(valueToJson: (v) => v.toJson()),
      if (closesElsewhere != null)
        'closesElsewhere': closesElsewhere?.toJson(
          valueToJson: (v) => v.toJson(),
        ),
      'lane': lane.toJson(),
      'draft': draft,
      'dependabot': dependabot,
      'move': move,
      'onYou': onYou,
      'requestedAgain': requestedAgain,
      'lines': lines,
      'files': files,
      'generatedLines': generatedLines,
      'uncounted': uncounted,
      'checks': checks,
      'runningChecks': runningChecks,
      'failedChecks': failedChecks,
      if (cancelledChecks != null) 'cancelledChecks': cancelledChecks,
      if (failingCheck != null) 'failingCheck': failingCheck,
      'openedAt': openedAt.toJson(),
      if (pin != null) 'pin': pin,
      if (ignored != null) 'ignored': ignored,
      'reviewPending': reviewPending,
      if (standing != null) 'standing': standing?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'PullRequestRow',
      'number': number,
      'title': title,
      'author': author,
      'avatarUrl': avatarUrl,
      'byYou': byYou,
      'closes': closes.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (closesElsewhere != null)
        'closesElsewhere': closesElsewhere?.toJson(
          valueToJson: (v) => v.toJsonForProtocol(),
        ),
      'lane': lane.toJson(),
      'draft': draft,
      'dependabot': dependabot,
      'move': move,
      'onYou': onYou,
      'requestedAgain': requestedAgain,
      'lines': lines,
      'files': files,
      'generatedLines': generatedLines,
      'uncounted': uncounted,
      'checks': checks,
      'runningChecks': runningChecks,
      'failedChecks': failedChecks,
      if (cancelledChecks != null) 'cancelledChecks': cancelledChecks,
      if (failingCheck != null) 'failingCheck': failingCheck,
      'openedAt': openedAt.toJson(),
      if (pin != null) 'pin': pin,
      if (ignored != null) 'ignored': ignored,
      'reviewPending': reviewPending,
      if (standing != null) 'standing': standing?.toJsonForProtocol(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedPullRequestRow$standing extends _isc.UndefinedSentinel
    implements _iu80udo2.PullRequestStanding {
  const _UndefinedPullRequestRow$standing();
}

class _PullRequestRowImpl extends PullRequestRow {
  _PullRequestRowImpl({
    required int number,
    required String title,
    required String author,
    required String avatarUrl,
    required bool byYou,
    required List<_im3ldyap.PullRequestIssue> closes,
    List<_im3ldyap.PullRequestIssue>? closesElsewhere,
    required _ifrmgeds.PullRequestLane lane,
    required bool draft,
    required bool dependabot,
    required String move,
    required bool onYou,
    required bool requestedAgain,
    required int lines,
    required int files,
    required int generatedLines,
    required bool uncounted,
    required int checks,
    required int runningChecks,
    required int failedChecks,
    int? cancelledChecks,
    String? failingCheck,
    required DateTime openedAt,
    int? pin,
    bool? ignored,
    required bool reviewPending,
    _iu80udo2.PullRequestStanding? standing,
  }) : super._(
         number: number,
         title: title,
         author: author,
         avatarUrl: avatarUrl,
         byYou: byYou,
         closes: closes,
         closesElsewhere: closesElsewhere,
         lane: lane,
         draft: draft,
         dependabot: dependabot,
         move: move,
         onYou: onYou,
         requestedAgain: requestedAgain,
         lines: lines,
         files: files,
         generatedLines: generatedLines,
         uncounted: uncounted,
         checks: checks,
         runningChecks: runningChecks,
         failedChecks: failedChecks,
         cancelledChecks: cancelledChecks,
         failingCheck: failingCheck,
         openedAt: openedAt,
         pin: pin,
         ignored: ignored,
         reviewPending: reviewPending,
         standing: standing,
       );

  /// Returns a shallow copy of this [PullRequestRow]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  PullRequestRow copyWith({
    int? number,
    String? title,
    String? author,
    String? avatarUrl,
    bool? byYou,
    List<_im3ldyap.PullRequestIssue>? closes,
    List<_im3ldyap.PullRequestIssue>? closesElsewhere =
        const _isc.$UndefinedList<_im3ldyap.PullRequestIssue>(),
    _ifrmgeds.PullRequestLane? lane,
    bool? draft,
    bool? dependabot,
    String? move,
    bool? onYou,
    bool? requestedAgain,
    int? lines,
    int? files,
    int? generatedLines,
    bool? uncounted,
    int? checks,
    int? runningChecks,
    int? failedChecks,
    Object? cancelledChecks = _Undefined,
    Object? failingCheck = _Undefined,
    DateTime? openedAt,
    Object? pin = _Undefined,
    Object? ignored = _Undefined,
    bool? reviewPending,
    _iu80udo2.PullRequestStanding? standing =
        const _UndefinedPullRequestRow$standing(),
  }) {
    return PullRequestRow(
      number: number ?? this.number,
      title: title ?? this.title,
      author: author ?? this.author,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      byYou: byYou ?? this.byYou,
      closes: closes ?? this.closes.map((e0) => e0.copyWith()).toList(),
      closesElsewhere: closesElsewhere is _isc.UndefinedSentinel
          ? this.closesElsewhere?.map((e0) => e0.copyWith()).toList()
          : closesElsewhere,
      lane: lane ?? this.lane,
      draft: draft ?? this.draft,
      dependabot: dependabot ?? this.dependabot,
      move: move ?? this.move,
      onYou: onYou ?? this.onYou,
      requestedAgain: requestedAgain ?? this.requestedAgain,
      lines: lines ?? this.lines,
      files: files ?? this.files,
      generatedLines: generatedLines ?? this.generatedLines,
      uncounted: uncounted ?? this.uncounted,
      checks: checks ?? this.checks,
      runningChecks: runningChecks ?? this.runningChecks,
      failedChecks: failedChecks ?? this.failedChecks,
      cancelledChecks: cancelledChecks is int?
          ? cancelledChecks
          : this.cancelledChecks,
      failingCheck: failingCheck is String? ? failingCheck : this.failingCheck,
      openedAt: openedAt ?? this.openedAt,
      pin: pin is int? ? pin : this.pin,
      ignored: ignored is bool? ? ignored : this.ignored,
      reviewPending: reviewPending ?? this.reviewPending,
      standing: standing is _isc.UndefinedSentinel
          ? this.standing?.copyWith()
          : standing,
    );
  }
}
