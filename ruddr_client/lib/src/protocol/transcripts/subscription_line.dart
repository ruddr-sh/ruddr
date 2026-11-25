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
import '../machine/usage_window_kind.dart' as _i5itut1t;

/// A chat's line of its switch at a limit (S204; subscriptions.md, The
/// switch, at the limit), from the server's records (ChatSwitch): the
/// limit's ([ChatItemKind.limitReached]), "Claude's week ran out on Main ·
/// resets Mon 09:00", or the switch's
/// ([ChatItemKind.switchedSubscription]), "Switched session to `Second`
/// subscription · Opus, high". Every field is nullable (SPEC §12.1).
abstract class SubscriptionLine
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  SubscriptionLine._({
    this.subscription,
    this.window,
    this.resetsAt,
    this.runsOn,
  });

  factory SubscriptionLine({
    String? subscription,
    _i5itut1t.UsageWindowKind? window,
    DateTime? resetsAt,
    _iqoq7scq.RunsOn? runsOn,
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
    );
  }

  /// The subscription by its name: the one that ran out, or the one the
  /// chat runs on from here.
  String? subscription;

  /// The limit's: which window ran out; null for a usage limit alone.
  _i5itut1t.UsageWindowKind? window;

  /// The limit's: when it resets; null for none known.
  DateTime? resetsAt;

  /// The switch's: the model, by its card's name, and the effort the
  /// session came back on.
  _iqoq7scq.RunsOn? runsOn;

  /// Returns a shallow copy of this [SubscriptionLine]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  SubscriptionLine copyWith({
    String? subscription,
    _i5itut1t.UsageWindowKind? window,
    DateTime? resetsAt = const _isc.$UndefinedDateTime(),
    _iqoq7scq.RunsOn? runsOn = const _UndefinedSubscriptionLine$runsOn(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'SubscriptionLine',
      if (subscription != null) 'subscription': subscription,
      if (window != null) 'window': window?.toJson(),
      if (resetsAt != null) 'resetsAt': resetsAt?.toJson(),
      if (runsOn != null) 'runsOn': runsOn?.toJson(),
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
  _SubscriptionLineImpl({
    String? subscription,
    _i5itut1t.UsageWindowKind? window,
    DateTime? resetsAt,
    _iqoq7scq.RunsOn? runsOn,
  }) : super._(
         subscription: subscription,
         window: window,
         resetsAt: resetsAt,
         runsOn: runsOn,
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
  }) {
    return SubscriptionLine(
      subscription: subscription is String? ? subscription : this.subscription,
      window: window is _i5itut1t.UsageWindowKind? ? window : this.window,
      resetsAt: resetsAt is _isc.UndefinedSentinel ? this.resetsAt : resetsAt,
      runsOn: runsOn is _isc.UndefinedSentinel
          ? this.runsOn?.copyWith()
          : runsOn,
    );
  }
}
