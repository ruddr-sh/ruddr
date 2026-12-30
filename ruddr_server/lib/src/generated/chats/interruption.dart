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
import 'package:serverpod/serverpod.dart' as _is;
import '../chats/interruption_cause.dart' as _ip0x67ji;
import '../chats/limit_wait.dart' as _izyc8b3z;
import '../machine/usage_window_kind.dart' as _i5itut1t;

/// An agent whose turn ended short on a cause Ruddr resumes (S146;
/// agents.md, Auto resume), from that end until a later turn of its gets
/// through: kept on its chat (Chat.interruption), so a restart takes it
/// up again, and told on its row (ChatListRow.interruption), where the
/// app's working line, its row, the status bar's end and the Pause all
/// panel read it. Every field is nullable (SPEC §12.1).
@_is.immutable
abstract class Interruption
    implements _is.SerializableModel, _is.ProtocolSerialization {
  const Interruption._({
    this.cause,
    this.since,
    this.lastAt,
    this.asleepMs,
    this.attempt,
    this.triedBeforeSleep,
    this.nextTryAt,
    this.resetsAt,
    this.waitsForYouSince,
    this.checkId,
    this.switchingTo,
    this.answeredAt,
    this.window,
    this.limitReport,
    this.waitsFor,
    this.waitsOn,
    this.goesOnAt,
    this.waitsWindow,
    this.model,
    this.resumesAt,
  });

  const factory Interruption({
    _ip0x67ji.InterruptionCause? cause,
    DateTime? since,
    DateTime? lastAt,
    int? asleepMs,
    int? attempt,
    int? triedBeforeSleep,
    DateTime? nextTryAt,
    DateTime? resetsAt,
    DateTime? waitsForYouSince,
    int? checkId,
    String? switchingTo,
    DateTime? answeredAt,
    _i5itut1t.UsageWindowKind? window,
    int? limitReport,
    _izyc8b3z.LimitWait? waitsFor,
    String? waitsOn,
    DateTime? goesOnAt,
    _i5itut1t.UsageWindowKind? waitsWindow,
    String? model,
    DateTime? resumesAt,
  }) = _InterruptionImpl;

  factory Interruption.fromJson(Map<String, dynamic> jsonSerialization) {
    return Interruption(
      cause: jsonSerialization['cause'] == null
          ? null
          : _ip0x67ji.InterruptionCause.fromJson(
              (jsonSerialization['cause'] as String),
            ),
      since: jsonSerialization['since'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['since']),
      lastAt: jsonSerialization['lastAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['lastAt']),
      asleepMs: jsonSerialization['asleepMs'] as int?,
      attempt: jsonSerialization['attempt'] as int?,
      triedBeforeSleep: jsonSerialization['triedBeforeSleep'] as int?,
      nextTryAt: jsonSerialization['nextTryAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['nextTryAt']),
      resetsAt: jsonSerialization['resetsAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['resetsAt']),
      waitsForYouSince: jsonSerialization['waitsForYouSince'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(
              jsonSerialization['waitsForYouSince'],
            ),
      checkId: jsonSerialization['checkId'] as int?,
      switchingTo: jsonSerialization['switchingTo'] as String?,
      answeredAt: jsonSerialization['answeredAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['answeredAt']),
      window: jsonSerialization['window'] == null
          ? null
          : _i5itut1t.UsageWindowKind.fromJson(
              (jsonSerialization['window'] as String),
            ),
      limitReport: jsonSerialization['limitReport'] as int?,
      waitsFor: jsonSerialization['waitsFor'] == null
          ? null
          : _izyc8b3z.LimitWait.fromJson(
              (jsonSerialization['waitsFor'] as String),
            ),
      waitsOn: jsonSerialization['waitsOn'] as String?,
      goesOnAt: jsonSerialization['goesOnAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['goesOnAt']),
      waitsWindow: jsonSerialization['waitsWindow'] == null
          ? null
          : _i5itut1t.UsageWindowKind.fromJson(
              (jsonSerialization['waitsWindow'] as String),
            ),
      model: jsonSerialization['model'] as String?,
      resumesAt: jsonSerialization['resumesAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['resumesAt']),
    );
  }

  /// Why its turn ended.
  final _ip0x67ji.InterruptionCause? cause;

  /// When the first end of this run of them was read: the 6 hours of a
  /// lost connection or of capacity count from it.
  final DateTime? since;

  /// When the latest was read.
  final DateTime? lastAt;

  /// How long of the time since [since] the computer slept or was off, in
  /// milliseconds (S866): time asleep isn't time spent trying, so the 6
  /// hours, and how long it was tried, leave it out. Null for none.
  final int? asleepMs;

  /// How many resumes Ruddr typed in since [since]; 0 before the first.
  final int? attempt;

  /// How many of those the waits between tries leave out, as they begin
  /// again each time the computer wakes (S866): those that went in before,
  /// and the one it's tried with as it wakes. Null while it never slept.
  final int? triedBeforeSleep;

  /// When Ruddr tries next, "Continue where you stopped."; null while it
  /// waits for your login, or for you.
  final DateTime? nextTryAt;

  /// A usage limit's reset, as the agent named it, else as the Providers
  /// panel reads its window; null for the other causes, or none known.
  final DateTime? resetsAt;

  /// When it came to wait for you: 6 hours of a lost connection or of
  /// capacity without getting through. The chat goes to Needs you then,
  /// with Resume; null before.
  final DateTime? waitsForYouSince;

  /// The login's check this chat opened, "Log Claude in" or "Log Codex
  /// in", by its decision's row id: the first chat a login stopped opens
  /// it, and settles it once the login works again.
  final int? checkId;

  /// A usage limit's, when another of Claude's subscriptions has room
  /// (S204; subscriptions.md, The switch, at the limit): the one its chat
  /// switches to, by its name, from the limit's read until its turn gets
  /// through. Its try restarts the agent's process on it, its session as
  /// it ran, then types "Continue where you stopped.", at once. The app's
  /// working line and the chat's row say "Switching session to `Second`
  /// subscription…" while it does; null for every other.
  final String? switchingTo;

  /// A usage limit's, when no subscription has room (S182; agents.md,
  /// Auto resume): when Ruddr answered the agent's limit question for
  /// you, its option that waits here and goes on at the reset. The agent
  /// holds its turn and goes on by itself, so Ruddr's own try waits
  /// until 5 minutes past the reset, and the app's lines say it goes on
  /// at the reset; null while none was answered.
  final DateTime? answeredAt;

  /// A usage limit's (S219): which window of its subscription ran out, as
  /// the agent's limit named it, else as that subscription's windows
  /// read; null for the other causes, or none known.
  final _i5itut1t.UsageWindowKind? window;

  /// A usage limit's (L239; team/p21 A): its report of what ran out, by
  /// that report's own row (SubscriptionLimit), as its first evidence
  /// wrote it. Later evidence of the limit corrects that report alone,
  /// never one another limit wrote. Below 0 for a report no store kept,
  /// this run's alone; null for the other causes.
  final int? limitReport;

  /// A usage limit's, while it holds the chat and no move is under way
  /// (S219; subscriptions.md, The switch, at the limit): what it waits
  /// for, the window's reset where it runs, another subscription's five
  /// hours to move there, or room. Null while it moves, and for the other
  /// causes.
  final _izyc8b3z.LimitWait? waitsFor;

  /// The subscription it waits for, by its name: where it runs for
  /// `itsReset`, the one it moves to for `moveAt`; null for `room`, which
  /// names none, however many there are.
  final String? waitsOn;

  /// When it goes on: the window's reset where it runs, the other one's
  /// five hours' reset, or the first week known to reset; null for none
  /// known.
  final DateTime? goesOnAt;

  /// The window it waits for (S221), of [waitsOn]: for `itsReset`, the one
  /// that holds it out where it runs until [goesOnAt], its week before its
  /// five hours, whichever the limit named; for `moveAt`, the other one's
  /// five hours; null for `room`, and while none is known.
  final _i5itut1t.UsageWindowKind? waitsWindow;

  /// A usage limit's (S502): the model whose own week [window] or
  /// [waitsWindow] is, when either is `model`, by the name that week goes
  /// by, as Fable. A model not in the plan's (S506): that model, as the
  /// agent names it, as "GPT-6 Luna". Null for the others.
  final String? model;

  /// When its agent resumes, as every place says it (S855; L619): the
  /// minute of Ruddr's next try, or the reset where its limit's question
  /// was answered, as its agent goes on by itself then. While a limit's
  /// try goes in, the minute it went in at. The app says it as it is. Null
  /// while it waits for you or your login, or for none known.
  final DateTime? resumesAt;

  /// Returns a shallow copy of this [Interruption]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  Interruption copyWith({
    _ip0x67ji.InterruptionCause? cause,
    DateTime? since = const _is.$UndefinedDateTime(),
    DateTime? lastAt = const _is.$UndefinedDateTime(),
    int? asleepMs,
    int? attempt,
    int? triedBeforeSleep,
    DateTime? nextTryAt = const _is.$UndefinedDateTime(),
    DateTime? resetsAt = const _is.$UndefinedDateTime(),
    DateTime? waitsForYouSince = const _is.$UndefinedDateTime(),
    int? checkId,
    String? switchingTo,
    DateTime? answeredAt = const _is.$UndefinedDateTime(),
    _i5itut1t.UsageWindowKind? window,
    int? limitReport,
    _izyc8b3z.LimitWait? waitsFor,
    String? waitsOn,
    DateTime? goesOnAt = const _is.$UndefinedDateTime(),
    _i5itut1t.UsageWindowKind? waitsWindow,
    String? model,
    DateTime? resumesAt = const _is.$UndefinedDateTime(),
  });
  @override
  bool operator ==(Object other) {
    return identical(
          other,
          this,
        ) ||
        other.runtimeType == runtimeType &&
            other is Interruption &&
            (identical(
                  other.cause,
                  cause,
                ) ||
                other.cause == cause) &&
            (identical(
                  other.since,
                  since,
                ) ||
                other.since == since) &&
            (identical(
                  other.lastAt,
                  lastAt,
                ) ||
                other.lastAt == lastAt) &&
            (identical(
                  other.asleepMs,
                  asleepMs,
                ) ||
                other.asleepMs == asleepMs) &&
            (identical(
                  other.attempt,
                  attempt,
                ) ||
                other.attempt == attempt) &&
            (identical(
                  other.triedBeforeSleep,
                  triedBeforeSleep,
                ) ||
                other.triedBeforeSleep == triedBeforeSleep) &&
            (identical(
                  other.nextTryAt,
                  nextTryAt,
                ) ||
                other.nextTryAt == nextTryAt) &&
            (identical(
                  other.resetsAt,
                  resetsAt,
                ) ||
                other.resetsAt == resetsAt) &&
            (identical(
                  other.waitsForYouSince,
                  waitsForYouSince,
                ) ||
                other.waitsForYouSince == waitsForYouSince) &&
            (identical(
                  other.checkId,
                  checkId,
                ) ||
                other.checkId == checkId) &&
            (identical(
                  other.switchingTo,
                  switchingTo,
                ) ||
                other.switchingTo == switchingTo) &&
            (identical(
                  other.answeredAt,
                  answeredAt,
                ) ||
                other.answeredAt == answeredAt) &&
            (identical(
                  other.window,
                  window,
                ) ||
                other.window == window) &&
            (identical(
                  other.limitReport,
                  limitReport,
                ) ||
                other.limitReport == limitReport) &&
            (identical(
                  other.waitsFor,
                  waitsFor,
                ) ||
                other.waitsFor == waitsFor) &&
            (identical(
                  other.waitsOn,
                  waitsOn,
                ) ||
                other.waitsOn == waitsOn) &&
            (identical(
                  other.goesOnAt,
                  goesOnAt,
                ) ||
                other.goesOnAt == goesOnAt) &&
            (identical(
                  other.waitsWindow,
                  waitsWindow,
                ) ||
                other.waitsWindow == waitsWindow) &&
            (identical(
                  other.model,
                  model,
                ) ||
                other.model == model) &&
            (identical(
                  other.resumesAt,
                  resumesAt,
                ) ||
                other.resumesAt == resumesAt);
  }

  @override
  int get hashCode {
    return Object.hashAll([
      runtimeType,
      cause,
      since,
      lastAt,
      asleepMs,
      attempt,
      triedBeforeSleep,
      nextTryAt,
      resetsAt,
      waitsForYouSince,
      checkId,
      switchingTo,
      answeredAt,
      window,
      limitReport,
      waitsFor,
      waitsOn,
      goesOnAt,
      waitsWindow,
      model,
      resumesAt,
    ]);
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'Interruption',
      if (cause != null) 'cause': cause?.toJson(),
      if (since != null) 'since': since?.toJson(),
      if (lastAt != null) 'lastAt': lastAt?.toJson(),
      if (asleepMs != null) 'asleepMs': asleepMs,
      if (attempt != null) 'attempt': attempt,
      if (triedBeforeSleep != null) 'triedBeforeSleep': triedBeforeSleep,
      if (nextTryAt != null) 'nextTryAt': nextTryAt?.toJson(),
      if (resetsAt != null) 'resetsAt': resetsAt?.toJson(),
      if (waitsForYouSince != null)
        'waitsForYouSince': waitsForYouSince?.toJson(),
      if (checkId != null) 'checkId': checkId,
      if (switchingTo != null) 'switchingTo': switchingTo,
      if (answeredAt != null) 'answeredAt': answeredAt?.toJson(),
      if (window != null) 'window': window?.toJson(),
      if (limitReport != null) 'limitReport': limitReport,
      if (waitsFor != null) 'waitsFor': waitsFor?.toJson(),
      if (waitsOn != null) 'waitsOn': waitsOn,
      if (goesOnAt != null) 'goesOnAt': goesOnAt?.toJson(),
      if (waitsWindow != null) 'waitsWindow': waitsWindow?.toJson(),
      if (model != null) 'model': model,
      if (resumesAt != null) 'resumesAt': resumesAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'Interruption',
      if (cause != null) 'cause': cause?.toJson(),
      if (since != null) 'since': since?.toJson(),
      if (lastAt != null) 'lastAt': lastAt?.toJson(),
      if (asleepMs != null) 'asleepMs': asleepMs,
      if (attempt != null) 'attempt': attempt,
      if (nextTryAt != null) 'nextTryAt': nextTryAt?.toJson(),
      if (resetsAt != null) 'resetsAt': resetsAt?.toJson(),
      if (waitsForYouSince != null)
        'waitsForYouSince': waitsForYouSince?.toJson(),
      if (switchingTo != null) 'switchingTo': switchingTo,
      if (answeredAt != null) 'answeredAt': answeredAt?.toJson(),
      if (window != null) 'window': window?.toJson(),
      if (waitsFor != null) 'waitsFor': waitsFor?.toJson(),
      if (waitsOn != null) 'waitsOn': waitsOn,
      if (goesOnAt != null) 'goesOnAt': goesOnAt?.toJson(),
      if (waitsWindow != null) 'waitsWindow': waitsWindow?.toJson(),
      if (model != null) 'model': model,
      if (resumesAt != null) 'resumesAt': resumesAt?.toJson(),
    };
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _InterruptionImpl extends Interruption {
  const _InterruptionImpl({
    _ip0x67ji.InterruptionCause? cause,
    DateTime? since,
    DateTime? lastAt,
    int? asleepMs,
    int? attempt,
    int? triedBeforeSleep,
    DateTime? nextTryAt,
    DateTime? resetsAt,
    DateTime? waitsForYouSince,
    int? checkId,
    String? switchingTo,
    DateTime? answeredAt,
    _i5itut1t.UsageWindowKind? window,
    int? limitReport,
    _izyc8b3z.LimitWait? waitsFor,
    String? waitsOn,
    DateTime? goesOnAt,
    _i5itut1t.UsageWindowKind? waitsWindow,
    String? model,
    DateTime? resumesAt,
  }) : super._(
         cause: cause,
         since: since,
         lastAt: lastAt,
         asleepMs: asleepMs,
         attempt: attempt,
         triedBeforeSleep: triedBeforeSleep,
         nextTryAt: nextTryAt,
         resetsAt: resetsAt,
         waitsForYouSince: waitsForYouSince,
         checkId: checkId,
         switchingTo: switchingTo,
         answeredAt: answeredAt,
         window: window,
         limitReport: limitReport,
         waitsFor: waitsFor,
         waitsOn: waitsOn,
         goesOnAt: goesOnAt,
         waitsWindow: waitsWindow,
         model: model,
         resumesAt: resumesAt,
       );

  /// Returns a shallow copy of this [Interruption]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  Interruption copyWith({
    Object? cause = _Undefined,
    DateTime? since = const _is.$UndefinedDateTime(),
    DateTime? lastAt = const _is.$UndefinedDateTime(),
    Object? asleepMs = _Undefined,
    Object? attempt = _Undefined,
    Object? triedBeforeSleep = _Undefined,
    DateTime? nextTryAt = const _is.$UndefinedDateTime(),
    DateTime? resetsAt = const _is.$UndefinedDateTime(),
    DateTime? waitsForYouSince = const _is.$UndefinedDateTime(),
    Object? checkId = _Undefined,
    Object? switchingTo = _Undefined,
    DateTime? answeredAt = const _is.$UndefinedDateTime(),
    Object? window = _Undefined,
    Object? limitReport = _Undefined,
    Object? waitsFor = _Undefined,
    Object? waitsOn = _Undefined,
    DateTime? goesOnAt = const _is.$UndefinedDateTime(),
    Object? waitsWindow = _Undefined,
    Object? model = _Undefined,
    DateTime? resumesAt = const _is.$UndefinedDateTime(),
  }) {
    return Interruption(
      cause: cause is _ip0x67ji.InterruptionCause? ? cause : this.cause,
      since: since is _is.UndefinedSentinel ? this.since : since,
      lastAt: lastAt is _is.UndefinedSentinel ? this.lastAt : lastAt,
      asleepMs: asleepMs is int? ? asleepMs : this.asleepMs,
      attempt: attempt is int? ? attempt : this.attempt,
      triedBeforeSleep: triedBeforeSleep is int?
          ? triedBeforeSleep
          : this.triedBeforeSleep,
      nextTryAt: nextTryAt is _is.UndefinedSentinel
          ? this.nextTryAt
          : nextTryAt,
      resetsAt: resetsAt is _is.UndefinedSentinel ? this.resetsAt : resetsAt,
      waitsForYouSince: waitsForYouSince is _is.UndefinedSentinel
          ? this.waitsForYouSince
          : waitsForYouSince,
      checkId: checkId is int? ? checkId : this.checkId,
      switchingTo: switchingTo is String? ? switchingTo : this.switchingTo,
      answeredAt: answeredAt is _is.UndefinedSentinel
          ? this.answeredAt
          : answeredAt,
      window: window is _i5itut1t.UsageWindowKind? ? window : this.window,
      limitReport: limitReport is int? ? limitReport : this.limitReport,
      waitsFor: waitsFor is _izyc8b3z.LimitWait? ? waitsFor : this.waitsFor,
      waitsOn: waitsOn is String? ? waitsOn : this.waitsOn,
      goesOnAt: goesOnAt is _is.UndefinedSentinel ? this.goesOnAt : goesOnAt,
      waitsWindow: waitsWindow is _i5itut1t.UsageWindowKind?
          ? waitsWindow
          : this.waitsWindow,
      model: model is String? ? model : this.model,
      resumesAt: resumesAt is _is.UndefinedSentinel
          ? this.resumesAt
          : resumesAt,
    );
  }
}
