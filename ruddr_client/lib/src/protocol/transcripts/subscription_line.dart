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
import '../agents/runs_on.dart' as _iqoq7scq;
import '../chats/limit_wait.dart' as _izyc8b3z;
import '../machine/usage_window_kind.dart' as _i5itut1t;

/// A chat's line of its switch at a limit (S204; subscriptions.md, The
/// switch, at the limit), from the server's records (ChatSwitch): the
/// limit's ([ChatItemKind.limitReached]), "Claude's week ran out on Main ·
/// resets Mon 09:00", or the switch's
/// ([ChatItemKind.switchedSubscription]), "Switched session to `Second`
/// subscription · Opus, high". Every field is nullable (SPEC §12.1).
@_isc.immutable
abstract class SubscriptionLine
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  const SubscriptionLine._({
    this.subscription,
    this.window,
    this.resetsAt,
    this.runsOn,
    this.pinned,
    this.picked,
    this.by,
    this.waitsFor,
    this.goesOnAt,
    this.model,
    this.removed,
    this.refused,
    this.goesOnWith,
  });

  const factory SubscriptionLine({
    String? subscription,
    _i5itut1t.UsageWindowKind? window,
    DateTime? resetsAt,
    _iqoq7scq.RunsOn? runsOn,
    bool? pinned,
    bool? picked,
    String? by,
    _izyc8b3z.LimitWait? waitsFor,
    DateTime? goesOnAt,
    String? model,
    bool? removed,
    bool? refused,
    String? goesOnWith,
  }) = _SubscriptionLineImpl;

  factory SubscriptionLine.fromJson(Map<String, dynamic> jsonSerialization) {
    return SubscriptionLine(
      subscription: jsonSerialization['subscription'] as String?,
      window: jsonSerialization['window'] == null
          ? null
          : _i5itut1t.UsageWindowKind.fromJson(
              (jsonSerialization['window'] as String),
            ),
      resetsAt: jsonSerialization['resetsAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['resetsAt']),
      runsOn: jsonSerialization['runsOn'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_iqoq7scq.RunsOn>(
              jsonSerialization['runsOn'],
            ),
      pinned: jsonSerialization['pinned'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['pinned']),
      picked: jsonSerialization['picked'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['picked']),
      by: jsonSerialization['by'] as String?,
      waitsFor: jsonSerialization['waitsFor'] == null
          ? null
          : _izyc8b3z.LimitWait.fromJson(
              (jsonSerialization['waitsFor'] as String),
            ),
      goesOnAt: jsonSerialization['goesOnAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['goesOnAt']),
      model: jsonSerialization['model'] as String?,
      removed: jsonSerialization['removed'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['removed']),
      refused: jsonSerialization['refused'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['refused']),
      goesOnWith: jsonSerialization['goesOnWith'] as String?,
    );
  }

  /// The subscription by its name: the one that ran out, or the one the
  /// chat runs on from here.
  final String? subscription;

  /// The limit's: which window ran out; null for a usage limit alone. A
  /// wait's ([ChatItemKind.limitWait]; S221): the window it waits for, of
  /// [subscription]; null for room, or while not known.
  final _i5itut1t.UsageWindowKind? window;

  /// The limit's: when it resets; null for none known.
  final DateTime? resetsAt;

  /// The switch's: the model, by its card's name, and the effort the
  /// session came back on.
  final _iqoq7scq.RunsOn? runsOn;

  /// A pin's ([ChatItemKind.subscriptionChoice]; S221): true where you
  /// pinned the chat to [subscription], false where you unpinned it; null
  /// for every other line.
  final bool? pinned;

  /// A pick's ([ChatItemKind.subscriptionChoice]; S221): true where the
  /// chat was picked to move to [subscription] at its next rest.
  final bool? picked;

  /// A pin's or a pick's: who chose it, `coordinator` for a member's
  /// coordinator; null for you.
  final String? by;

  /// A wait's ([ChatItemKind.limitWait]; S221): what a usage limit's hold
  /// waits for, the subscription it names in [subscription]: its own for
  /// its reset, the one it moves to as its 5 hours reset, and the one it
  /// runs on for room.
  final _izyc8b3z.LimitWait? waitsFor;

  /// A wait's: the minute its agent resumes at, Ruddr's try past the reset
  /// it waits for, or that reset where its question was answered (L619);
  /// null for none known.
  final DateTime? goesOnAt;

  /// The limit's or a wait's, with a [window] of `model` (S502): the model
  /// whose own week it is, by the name that week goes by, "its Fable
  /// week"; null for the others.
  final String? model;

  /// A removal's ([ChatItemKind.subscriptionChoice]; S779): true where
  /// [subscription] went while the chat was on it, removed by you with the
  /// chat pinned there, or [refused]; the chat's pin went with it, [pinned]
  /// false for one that had one. Null for every other line.
  final bool? removed;

  /// A removal's: true where [subscription] went as Claude refused its
  /// token, added before Claude answered; null where you removed it.
  final bool? refused;

  /// A removal's: the subscription the chat runs on from its next launch,
  /// by its name; null while a usage limit holds it, whose rules say where
  /// it goes in a line of their own.
  final String? goesOnWith;

  /// Returns a shallow copy of this [SubscriptionLine]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  SubscriptionLine copyWith({
    String? subscription,
    _i5itut1t.UsageWindowKind? window,
    DateTime? resetsAt = const _isc.$UndefinedDateTime(),
    _iqoq7scq.RunsOn? runsOn = const _UndefinedSubscriptionLine$runsOn(),
    bool? pinned,
    bool? picked,
    String? by,
    _izyc8b3z.LimitWait? waitsFor,
    DateTime? goesOnAt = const _isc.$UndefinedDateTime(),
    String? model,
    bool? removed,
    bool? refused,
    String? goesOnWith,
  });
  @override
  bool operator ==(Object other) {
    return identical(
          other,
          this,
        ) ||
        other.runtimeType == runtimeType &&
            other is SubscriptionLine &&
            (identical(
                  other.subscription,
                  subscription,
                ) ||
                other.subscription == subscription) &&
            (identical(
                  other.window,
                  window,
                ) ||
                other.window == window) &&
            (identical(
                  other.resetsAt,
                  resetsAt,
                ) ||
                other.resetsAt == resetsAt) &&
            (identical(
                  other.runsOn,
                  runsOn,
                ) ||
                other.runsOn == runsOn) &&
            (identical(
                  other.pinned,
                  pinned,
                ) ||
                other.pinned == pinned) &&
            (identical(
                  other.picked,
                  picked,
                ) ||
                other.picked == picked) &&
            (identical(
                  other.by,
                  by,
                ) ||
                other.by == by) &&
            (identical(
                  other.waitsFor,
                  waitsFor,
                ) ||
                other.waitsFor == waitsFor) &&
            (identical(
                  other.goesOnAt,
                  goesOnAt,
                ) ||
                other.goesOnAt == goesOnAt) &&
            (identical(
                  other.model,
                  model,
                ) ||
                other.model == model) &&
            (identical(
                  other.removed,
                  removed,
                ) ||
                other.removed == removed) &&
            (identical(
                  other.refused,
                  refused,
                ) ||
                other.refused == refused) &&
            (identical(
                  other.goesOnWith,
                  goesOnWith,
                ) ||
                other.goesOnWith == goesOnWith);
  }

  @override
  int get hashCode {
    return Object.hash(
      runtimeType,
      subscription,
      window,
      resetsAt,
      runsOn,
      pinned,
      picked,
      by,
      waitsFor,
      goesOnAt,
      model,
      removed,
      refused,
      goesOnWith,
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'SubscriptionLine',
      if (subscription != null) 'subscription': subscription,
      if (window != null) 'window': window?.toJson(),
      if (resetsAt != null) 'resetsAt': resetsAt?.toJson(),
      if (runsOn != null) 'runsOn': runsOn?.toJson(),
      if (pinned != null) 'pinned': pinned,
      if (picked != null) 'picked': picked,
      if (by != null) 'by': by,
      if (waitsFor != null) 'waitsFor': waitsFor?.toJson(),
      if (goesOnAt != null) 'goesOnAt': goesOnAt?.toJson(),
      if (model != null) 'model': model,
      if (removed != null) 'removed': removed,
      if (refused != null) 'refused': refused,
      if (goesOnWith != null) 'goesOnWith': goesOnWith,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'SubscriptionLine',
      if (subscription != null) 'subscription': subscription,
      if (window != null) 'window': window?.toJson(),
      if (resetsAt != null) 'resetsAt': resetsAt?.toJson(),
      if (runsOn != null) 'runsOn': runsOn?.toJsonForProtocol(),
      if (pinned != null) 'pinned': pinned,
      if (picked != null) 'picked': picked,
      if (by != null) 'by': by,
      if (waitsFor != null) 'waitsFor': waitsFor?.toJson(),
      if (goesOnAt != null) 'goesOnAt': goesOnAt?.toJson(),
      if (model != null) 'model': model,
      if (removed != null) 'removed': removed,
      if (refused != null) 'refused': refused,
      if (goesOnWith != null) 'goesOnWith': goesOnWith,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedSubscriptionLine$runsOn extends _isc.UndefinedSentinel
    implements _iqoq7scq.RunsOn {
  const _UndefinedSubscriptionLine$runsOn();
}

class _SubscriptionLineImpl extends SubscriptionLine {
  const _SubscriptionLineImpl({
    String? subscription,
    _i5itut1t.UsageWindowKind? window,
    DateTime? resetsAt,
    _iqoq7scq.RunsOn? runsOn,
    bool? pinned,
    bool? picked,
    String? by,
    _izyc8b3z.LimitWait? waitsFor,
    DateTime? goesOnAt,
    String? model,
    bool? removed,
    bool? refused,
    String? goesOnWith,
  }) : super._(
         subscription: subscription,
         window: window,
         resetsAt: resetsAt,
         runsOn: runsOn,
         pinned: pinned,
         picked: picked,
         by: by,
         waitsFor: waitsFor,
         goesOnAt: goesOnAt,
         model: model,
         removed: removed,
         refused: refused,
         goesOnWith: goesOnWith,
       );

  /// Returns a shallow copy of this [SubscriptionLine]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  SubscriptionLine copyWith({
    Object? subscription = _Undefined,
    Object? window = _Undefined,
    DateTime? resetsAt = const _isc.$UndefinedDateTime(),
    _iqoq7scq.RunsOn? runsOn = const _UndefinedSubscriptionLine$runsOn(),
    Object? pinned = _Undefined,
    Object? picked = _Undefined,
    Object? by = _Undefined,
    Object? waitsFor = _Undefined,
    DateTime? goesOnAt = const _isc.$UndefinedDateTime(),
    Object? model = _Undefined,
    Object? removed = _Undefined,
    Object? refused = _Undefined,
    Object? goesOnWith = _Undefined,
  }) {
    return SubscriptionLine(
      subscription: subscription is String? ? subscription : this.subscription,
      window: window is _i5itut1t.UsageWindowKind? ? window : this.window,
      resetsAt: resetsAt is _isc.UndefinedSentinel ? this.resetsAt : resetsAt,
      runsOn: runsOn is _isc.UndefinedSentinel
          ? this.runsOn?.copyWith()
          : runsOn,
      pinned: pinned is bool? ? pinned : this.pinned,
      picked: picked is bool? ? picked : this.picked,
      by: by is String? ? by : this.by,
      waitsFor: waitsFor is _izyc8b3z.LimitWait? ? waitsFor : this.waitsFor,
      goesOnAt: goesOnAt is _isc.UndefinedSentinel ? this.goesOnAt : goesOnAt,
      model: model is String? ? model : this.model,
      removed: removed is bool? ? removed : this.removed,
      refused: refused is bool? ? refused : this.refused,
      goesOnWith: goesOnWith is String? ? goesOnWith : this.goesOnWith,
    );
  }
}
