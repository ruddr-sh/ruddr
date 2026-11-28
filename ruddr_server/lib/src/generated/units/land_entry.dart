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

/// What a land commits (S227): a unit, or its coordinator's own commit,
/// each as a commit of its own, in its land's order.
abstract class LandEntry
    implements _is.SerializableModel, _is.ProtocolSerialization {
  LandEntry._({
    this.unit,
    required this.patch,
    required this.sha,
    required this.message,
    required this.flags,
    required this.readyAt,
    this.commit,
  });

  factory LandEntry({
    int? unit,
    required String patch,
    required String sha,
    required String message,
    required List<String> flags,
    required DateTime readyAt,
    String? commit,
  }) = _LandEntryImpl;

  factory LandEntry.fromJson(Map<String, dynamic> jsonSerialization) {
    return LandEntry(
      unit: jsonSerialization['unit'] as int?,
      patch: jsonSerialization['patch'] as String,
      sha: jsonSerialization['sha'] as String,
      message: jsonSerialization['message'] as String,
      flags: _i9eg9cwp.Protocol().deserialize<List<String>>(
        jsonSerialization['flags'],
      ),
      readyAt: _is.DateTimeJsonExtension.fromJson(jsonSerialization['readyAt']),
      commit: jsonSerialization['commit'] as String?,
    );
  }

  /// The unit's row's id; null for the coordinator's own commit.
  int? unit;

  /// Its patch, as its pass named it or as `ruddr unit commit` kept it,
  /// and its sha256 then.
  String patch;

  String sha;

  /// Its commit's message.
  String message;

  /// What its land flags for you once it landed, in the order given.
  List<String> flags;

  /// When its unit passed, or its commit was asked: its order in a check.
  DateTime readyAt;

  /// The commit it landed as, once made.
  String? commit;

  /// Returns a shallow copy of this [LandEntry]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  LandEntry copyWith({
    int? unit,
    String? patch,
    String? sha,
    String? message,
    List<String>? flags,
    DateTime? readyAt,
    String? commit,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'LandEntry',
      if (unit != null) 'unit': unit,
      'patch': patch,
      'sha': sha,
      'message': message,
      'flags': flags.toJson(),
      'readyAt': readyAt.toJson(),
      if (commit != null) 'commit': commit,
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

class _LandEntryImpl extends LandEntry {
  _LandEntryImpl({
    int? unit,
    required String patch,
    required String sha,
    required String message,
    required List<String> flags,
    required DateTime readyAt,
    String? commit,
  }) : super._(
         unit: unit,
         patch: patch,
         sha: sha,
         message: message,
         flags: flags,
         readyAt: readyAt,
         commit: commit,
       );

  /// Returns a shallow copy of this [LandEntry]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  LandEntry copyWith({
    Object? unit = _Undefined,
    String? patch,
    String? sha,
    String? message,
    List<String>? flags,
    DateTime? readyAt,
    Object? commit = _Undefined,
  }) {
    return LandEntry(
      unit: unit is int? ? unit : this.unit,
      patch: patch ?? this.patch,
      sha: sha ?? this.sha,
      message: message ?? this.message,
      flags: flags ?? this.flags.map((e0) => e0).toList(),
      readyAt: readyAt ?? this.readyAt,
      commit: commit is String? ? commit : this.commit,
    );
  }
}
