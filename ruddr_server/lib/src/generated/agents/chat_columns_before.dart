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
import 'package:ruddr_server/src/generated/protocol.dart' as _i9eg9cwp;
import 'package:serverpod/serverpod.dart' as _is;
import '../agents/coming_in.dart' as _i9s76aw9;
import '../chats/interruption.dart' as _ihnyul6m;
import '../chats/taken_role.dart' as _ip9uheh9;

/// A chat row's state columns as they stood when S170's migration dropped
/// them (Chat.columnsBefore): its record's projection since S167, or its
/// agent's state itself on a row from before its record. The server's
/// start makes the row's record from them, as S167's made it from the
/// columns (AgentRows.fill). Each as the column kept it.
abstract class ChatColumnsBefore
    implements _is.SerializableModel, _is.ProtocolSerialization {
  ChatColumnsBefore._({
    this.hcAddress,
    this.endedAt,
    this.launchUnanswered,
    this.pausing,
    this.pausedAt,
    this.resuming,
    this.relaunching,
    this.pickModel,
    this.pickEffort,
    this.inPauseAll,
    this.comingIn,
    this.freshing,
    this.archivedAt,
    this.takesRole,
    this.compactsForRole,
    this.interruption,
  });

  factory ChatColumnsBefore({
    String? hcAddress,
    DateTime? endedAt,
    bool? launchUnanswered,
    bool? pausing,
    DateTime? pausedAt,
    bool? resuming,
    bool? relaunching,
    String? pickModel,
    String? pickEffort,
    bool? inPauseAll,
    _i9s76aw9.ComingIn? comingIn,
    bool? freshing,
    DateTime? archivedAt,
    _ip9uheh9.TakenRole? takesRole,
    DateTime? compactsForRole,
    _ihnyul6m.Interruption? interruption,
  }) = _ChatColumnsBeforeImpl;

  factory ChatColumnsBefore.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatColumnsBefore(
      hcAddress: jsonSerialization['hcAddress'] as String?,
      endedAt: jsonSerialization['endedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['endedAt']),
      launchUnanswered: jsonSerialization['launchUnanswered'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(
              jsonSerialization['launchUnanswered'],
            ),
      pausing: jsonSerialization['pausing'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['pausing']),
      pausedAt: jsonSerialization['pausedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['pausedAt']),
      resuming: jsonSerialization['resuming'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['resuming']),
      relaunching: jsonSerialization['relaunching'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['relaunching']),
      pickModel: jsonSerialization['pickModel'] as String?,
      pickEffort: jsonSerialization['pickEffort'] as String?,
      inPauseAll: jsonSerialization['inPauseAll'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['inPauseAll']),
      comingIn: jsonSerialization['comingIn'] == null
          ? null
          : _i9s76aw9.ComingIn.fromJson(
              (jsonSerialization['comingIn'] as String),
            ),
      freshing: jsonSerialization['freshing'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['freshing']),
      archivedAt: jsonSerialization['archivedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['archivedAt']),
      takesRole: jsonSerialization['takesRole'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<_ip9uheh9.TakenRole>(
              jsonSerialization['takesRole'],
            ),
      compactsForRole: jsonSerialization['compactsForRole'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(
              jsonSerialization['compactsForRole'],
            ),
      interruption: jsonSerialization['interruption'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<_ihnyul6m.Interruption>(
              jsonSerialization['interruption'],
            ),
    );
  }

  String? hcAddress;

  DateTime? endedAt;

  bool? launchUnanswered;

  bool? pausing;

  DateTime? pausedAt;

  bool? resuming;

  bool? relaunching;

  String? pickModel;

  String? pickEffort;

  bool? inPauseAll;

  _i9s76aw9.ComingIn? comingIn;

  bool? freshing;

  DateTime? archivedAt;

  _ip9uheh9.TakenRole? takesRole;

  DateTime? compactsForRole;

  _ihnyul6m.Interruption? interruption;

  /// Returns a shallow copy of this [ChatColumnsBefore]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  ChatColumnsBefore copyWith({
    String? hcAddress,
    DateTime? endedAt = const _is.$UndefinedDateTime(),
    bool? launchUnanswered,
    bool? pausing,
    DateTime? pausedAt = const _is.$UndefinedDateTime(),
    bool? resuming,
    bool? relaunching,
    String? pickModel,
    String? pickEffort,
    bool? inPauseAll,
    _i9s76aw9.ComingIn? comingIn,
    bool? freshing,
    DateTime? archivedAt = const _is.$UndefinedDateTime(),
    _ip9uheh9.TakenRole? takesRole =
        const _UndefinedChatColumnsBefore$takesRole(),
    DateTime? compactsForRole = const _is.$UndefinedDateTime(),
    _ihnyul6m.Interruption? interruption =
        const _UndefinedChatColumnsBefore$interruption(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatColumnsBefore',
      if (hcAddress != null) 'hcAddress': hcAddress,
      if (endedAt != null) 'endedAt': endedAt?.toJson(),
      if (launchUnanswered != null) 'launchUnanswered': launchUnanswered,
      if (pausing != null) 'pausing': pausing,
      if (pausedAt != null) 'pausedAt': pausedAt?.toJson(),
      if (resuming != null) 'resuming': resuming,
      if (relaunching != null) 'relaunching': relaunching,
      if (pickModel != null) 'pickModel': pickModel,
      if (pickEffort != null) 'pickEffort': pickEffort,
      if (inPauseAll != null) 'inPauseAll': inPauseAll,
      if (comingIn != null) 'comingIn': comingIn?.toJson(),
      if (freshing != null) 'freshing': freshing,
      if (archivedAt != null) 'archivedAt': archivedAt?.toJson(),
      if (takesRole != null) 'takesRole': takesRole?.toJson(),
      if (compactsForRole != null) 'compactsForRole': compactsForRole?.toJson(),
      if (interruption != null) 'interruption': interruption?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedChatColumnsBefore$takesRole extends _is.UndefinedSentinel
    implements _ip9uheh9.TakenRole {
  const _UndefinedChatColumnsBefore$takesRole();
}

class _UndefinedChatColumnsBefore$interruption extends _is.UndefinedSentinel
    implements _ihnyul6m.Interruption {
  const _UndefinedChatColumnsBefore$interruption();
}

class _ChatColumnsBeforeImpl extends ChatColumnsBefore {
  _ChatColumnsBeforeImpl({
    String? hcAddress,
    DateTime? endedAt,
    bool? launchUnanswered,
    bool? pausing,
    DateTime? pausedAt,
    bool? resuming,
    bool? relaunching,
    String? pickModel,
    String? pickEffort,
    bool? inPauseAll,
    _i9s76aw9.ComingIn? comingIn,
    bool? freshing,
    DateTime? archivedAt,
    _ip9uheh9.TakenRole? takesRole,
    DateTime? compactsForRole,
    _ihnyul6m.Interruption? interruption,
  }) : super._(
         hcAddress: hcAddress,
         endedAt: endedAt,
         launchUnanswered: launchUnanswered,
         pausing: pausing,
         pausedAt: pausedAt,
         resuming: resuming,
         relaunching: relaunching,
         pickModel: pickModel,
         pickEffort: pickEffort,
         inPauseAll: inPauseAll,
         comingIn: comingIn,
         freshing: freshing,
         archivedAt: archivedAt,
         takesRole: takesRole,
         compactsForRole: compactsForRole,
         interruption: interruption,
       );

  /// Returns a shallow copy of this [ChatColumnsBefore]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  ChatColumnsBefore copyWith({
    Object? hcAddress = _Undefined,
    DateTime? endedAt = const _is.$UndefinedDateTime(),
    Object? launchUnanswered = _Undefined,
    Object? pausing = _Undefined,
    DateTime? pausedAt = const _is.$UndefinedDateTime(),
    Object? resuming = _Undefined,
    Object? relaunching = _Undefined,
    Object? pickModel = _Undefined,
    Object? pickEffort = _Undefined,
    Object? inPauseAll = _Undefined,
    Object? comingIn = _Undefined,
    Object? freshing = _Undefined,
    DateTime? archivedAt = const _is.$UndefinedDateTime(),
    _ip9uheh9.TakenRole? takesRole =
        const _UndefinedChatColumnsBefore$takesRole(),
    DateTime? compactsForRole = const _is.$UndefinedDateTime(),
    _ihnyul6m.Interruption? interruption =
        const _UndefinedChatColumnsBefore$interruption(),
  }) {
    return ChatColumnsBefore(
      hcAddress: hcAddress is String? ? hcAddress : this.hcAddress,
      endedAt: endedAt is _is.UndefinedSentinel ? this.endedAt : endedAt,
      launchUnanswered: launchUnanswered is bool?
          ? launchUnanswered
          : this.launchUnanswered,
      pausing: pausing is bool? ? pausing : this.pausing,
      pausedAt: pausedAt is _is.UndefinedSentinel ? this.pausedAt : pausedAt,
      resuming: resuming is bool? ? resuming : this.resuming,
      relaunching: relaunching is bool? ? relaunching : this.relaunching,
      pickModel: pickModel is String? ? pickModel : this.pickModel,
      pickEffort: pickEffort is String? ? pickEffort : this.pickEffort,
      inPauseAll: inPauseAll is bool? ? inPauseAll : this.inPauseAll,
      comingIn: comingIn is _i9s76aw9.ComingIn? ? comingIn : this.comingIn,
      freshing: freshing is bool? ? freshing : this.freshing,
      archivedAt: archivedAt is _is.UndefinedSentinel
          ? this.archivedAt
          : archivedAt,
      takesRole: takesRole is _is.UndefinedSentinel
          ? this.takesRole?.copyWith()
          : takesRole,
      compactsForRole: compactsForRole is _is.UndefinedSentinel
          ? this.compactsForRole
          : compactsForRole,
      interruption: interruption is _is.UndefinedSentinel
          ? this.interruption?.copyWith()
          : interruption,
    );
  }
}
