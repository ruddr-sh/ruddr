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
import '../agents/message_chip_kind.dart' as _itpmrhqi;

/// A chip of your message (S230; shortcuts.md, What the agent gets, p3 A):
/// the part of its text from [start] to [end], in UTF-16 code units as
/// Dart counts them, that you picked as a skill, a command or a file; the
/// server writes it in the agent's own form (AgentProgram.skillIn,
/// commandIn, fileIn), whatever its text in your words. [value] is the
/// skill's or the command's name with no mark, or the file's path: from
/// its project's top, or from `/` or `~/` for one outside it. The agent
/// gets the path, never the file's contents.
@_isc.immutable
abstract class MessageChip
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  const MessageChip._({
    required this.kind,
    required this.start,
    required this.end,
    required this.value,
  });

  const factory MessageChip({
    required _itpmrhqi.MessageChipKind kind,
    required int start,
    required int end,
    required String value,
  }) = _MessageChipImpl;

  factory MessageChip.fromJson(Map<String, dynamic> jsonSerialization) {
    return MessageChip(
      kind: _itpmrhqi.MessageChipKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      start: jsonSerialization['start'] as int,
      end: jsonSerialization['end'] as int,
      value: jsonSerialization['value'] as String,
    );
  }

  final _itpmrhqi.MessageChipKind kind;

  final int start;

  final int end;

  final String value;

  /// Returns a shallow copy of this [MessageChip]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  MessageChip copyWith({
    _itpmrhqi.MessageChipKind? kind,
    int? start,
    int? end,
    String? value,
  });
  @override
  bool operator ==(Object other) {
    return identical(
          other,
          this,
        ) ||
        other.runtimeType == runtimeType &&
            other is MessageChip &&
            (identical(
                  other.kind,
                  kind,
                ) ||
                other.kind == kind) &&
            (identical(
                  other.start,
                  start,
                ) ||
                other.start == start) &&
            (identical(
                  other.end,
                  end,
                ) ||
                other.end == end) &&
            (identical(
                  other.value,
                  value,
                ) ||
                other.value == value);
  }

  @override
  int get hashCode {
    return Object.hash(
      runtimeType,
      kind,
      start,
      end,
      value,
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'MessageChip',
      'kind': kind.toJson(),
      'start': start,
      'end': end,
      'value': value,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'MessageChip',
      'kind': kind.toJson(),
      'start': start,
      'end': end,
      'value': value,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _MessageChipImpl extends MessageChip {
  const _MessageChipImpl({
    required _itpmrhqi.MessageChipKind kind,
    required int start,
    required int end,
    required String value,
  }) : super._(
         kind: kind,
         start: start,
         end: end,
         value: value,
       );

  /// Returns a shallow copy of this [MessageChip]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  MessageChip copyWith({
    _itpmrhqi.MessageChipKind? kind,
    int? start,
    int? end,
    String? value,
  }) {
    return MessageChip(
      kind: kind ?? this.kind,
      start: start ?? this.start,
      end: end ?? this.end,
      value: value ?? this.value,
    );
  }
}
