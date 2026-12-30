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
import 'package:serverpod_serialization/serverpod_serialization.dart' as _iss;
import '../chats/subagent_at.dart' as _i85giife;

/// The subagents of a chat's session as they stand (S976;
/// `chat.watchSubagents`): those that run, and the newest that ended.
@_isc.immutable
abstract class SubagentsNow
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  const SubagentsNow._({required this.subagents});

  const factory SubagentsNow({required List<_i85giife.SubagentAt> subagents}) =
      _SubagentsNowImpl;

  factory SubagentsNow.fromJson(Map<String, dynamic> jsonSerialization) {
    return SubagentsNow(
      subagents: _iiuo4gst.Protocol().deserialize<List<_i85giife.SubagentAt>>(
        jsonSerialization['subagents'],
      ),
    );
  }

  /// In the order they started.
  final List<_i85giife.SubagentAt> subagents;

  /// Returns a shallow copy of this [SubagentsNow]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  SubagentsNow copyWith({List<_i85giife.SubagentAt>? subagents});
  @override
  bool operator ==(Object other) {
    return identical(
          other,
          this,
        ) ||
        other.runtimeType == runtimeType &&
            other is SubagentsNow &&
            const _iss.DeepCollectionEquality().equals(
              other.subagents,
              subagents,
            );
  }

  @override
  int get hashCode {
    return Object.hash(
      runtimeType,
      const _iss.DeepCollectionEquality().hash(subagents),
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'SubagentsNow',
      'subagents': subagents.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'SubagentsNow',
      'subagents': subagents.toJson(valueToJson: (v) => v.toJsonForProtocol()),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _SubagentsNowImpl extends SubagentsNow {
  const _SubagentsNowImpl({required List<_i85giife.SubagentAt> subagents})
    : super._(subagents: subagents);

  /// Returns a shallow copy of this [SubagentsNow]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  SubagentsNow copyWith({List<_i85giife.SubagentAt>? subagents}) {
    return SubagentsNow(
      subagents:
          subagents ?? this.subagents.map((e0) => e0.copyWith()).toList(),
    );
  }
}
