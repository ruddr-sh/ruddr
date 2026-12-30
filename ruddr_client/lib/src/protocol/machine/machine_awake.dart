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
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import '../machine/awake_pick.dart' as _ivtuttkv;

/// What keeps this computer awake (S892; machine.md, Awake while your agents
/// work), and why. The words are the app's.
abstract class MachineAwake
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  MachineAwake._({
    required this.pick,
    required this.wanted,
    required this.held,
    required this.onBattery,
    required this.working,
    required this.waiting,
    required this.resuming,
    this.resumesAt,
    required this.awakeSince,
  });

  factory MachineAwake({
    required _ivtuttkv.AwakePick pick,
    required bool wanted,
    required bool held,
    required bool onBattery,
    required int working,
    required int waiting,
    required int resuming,
    DateTime? resumesAt,
    required DateTime awakeSince,
  }) = _MachineAwakeImpl;

  factory MachineAwake.fromJson(Map<String, dynamic> jsonSerialization) {
    return MachineAwake(
      pick: _ivtuttkv.AwakePick.fromJson((jsonSerialization['pick'] as String)),
      wanted: _isc.BoolJsonExtension.fromJson(jsonSerialization['wanted']),
      held: _isc.BoolJsonExtension.fromJson(jsonSerialization['held']),
      onBattery: _isc.BoolJsonExtension.fromJson(
        jsonSerialization['onBattery'],
      ),
      working: jsonSerialization['working'] as int,
      waiting: jsonSerialization['waiting'] as int,
      resuming: jsonSerialization['resuming'] as int,
      resumesAt: jsonSerialization['resumesAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['resumesAt']),
      awakeSince: _isc.DateTimeJsonExtension.fromJson(
        jsonSerialization['awakeSince'],
      ),
    );
  }

  /// What you picked (`machine.setAwakePick`).
  _ivtuttkv.AwakePick pick;

  /// Whether it's to be held awake now, by the pick and the work, whatever
  /// it runs on: what the app on Windows holds by, on the adapter.
  bool wanted;

  /// Whether something holds it awake now: false only once it's sure that
  /// nothing does. For 20 s after the server's start, after the app's stream
  /// was cut, or after a new wish the app hasn't answered, it stays as it
  /// was. True whenever [wanted] is on a machine that doesn't sleep by
  /// itself.
  bool held;

  /// Whether it runs on its battery, where nothing holds it; false while
  /// nobody said.
  bool onBattery;

  /// The agents at work, each once: in a turn, with a command left running,
  /// with a message on its way, or with what Ruddr runs for it, as the check
  /// of its unit's land; and for two minutes after its work ended.
  int working;

  /// The others that wait for you, each for 12 hours at most.
  int waiting;

  /// The others that go on by themselves within 12 hours, as at a limit's
  /// reset.
  int resuming;

  /// When the first of those in [resuming] goes on; null while there's none.
  DateTime? resumesAt;

  /// Since when it's known to be awake, by the server's clock: its last wake,
  /// or the server's start. A word of its sleep from before that is over,
  /// however late it comes.
  DateTime awakeSince;

  /// Returns a shallow copy of this [MachineAwake]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  MachineAwake copyWith({
    _ivtuttkv.AwakePick? pick,
    bool? wanted,
    bool? held,
    bool? onBattery,
    int? working,
    int? waiting,
    int? resuming,
    DateTime? resumesAt = const _isc.$UndefinedDateTime(),
    DateTime? awakeSince,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'MachineAwake',
      'pick': pick.toJson(),
      'wanted': wanted,
      'held': held,
      'onBattery': onBattery,
      'working': working,
      'waiting': waiting,
      'resuming': resuming,
      if (resumesAt != null) 'resumesAt': resumesAt?.toJson(),
      'awakeSince': awakeSince.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'MachineAwake',
      'pick': pick.toJson(),
      'wanted': wanted,
      'held': held,
      'onBattery': onBattery,
      'working': working,
      'waiting': waiting,
      'resuming': resuming,
      if (resumesAt != null) 'resumesAt': resumesAt?.toJson(),
      'awakeSince': awakeSince.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _MachineAwakeImpl extends MachineAwake {
  _MachineAwakeImpl({
    required _ivtuttkv.AwakePick pick,
    required bool wanted,
    required bool held,
    required bool onBattery,
    required int working,
    required int waiting,
    required int resuming,
    DateTime? resumesAt,
    required DateTime awakeSince,
  }) : super._(
         pick: pick,
         wanted: wanted,
         held: held,
         onBattery: onBattery,
         working: working,
         waiting: waiting,
         resuming: resuming,
         resumesAt: resumesAt,
         awakeSince: awakeSince,
       );

  /// Returns a shallow copy of this [MachineAwake]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  MachineAwake copyWith({
    _ivtuttkv.AwakePick? pick,
    bool? wanted,
    bool? held,
    bool? onBattery,
    int? working,
    int? waiting,
    int? resuming,
    DateTime? resumesAt = const _isc.$UndefinedDateTime(),
    DateTime? awakeSince,
  }) {
    return MachineAwake(
      pick: pick ?? this.pick,
      wanted: wanted ?? this.wanted,
      held: held ?? this.held,
      onBattery: onBattery ?? this.onBattery,
      working: working ?? this.working,
      waiting: waiting ?? this.waiting,
      resuming: resuming ?? this.resuming,
      resumesAt: resumesAt is _isc.UndefinedSentinel
          ? this.resumesAt
          : resumesAt,
      awakeSince: awakeSince ?? this.awakeSince,
    );
  }
}
