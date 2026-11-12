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
import '../state/state_line.dart' as _ifxqry38;

/// What changed on an item since you read it (design page 8, What
/// changed is marked where it stands): where it stood then, whether it
/// finished since, and its lines since. The app words it; the agent
/// writes no summary.
abstract class StateNews
    implements _is.SerializableModel, _is.ProtocolSerialization {
  StateNews._({
    required this.readVersion,
    this.readStep,
    required this.finished,
    required this.lines,
  });

  factory StateNews({
    required int readVersion,
    String? readStep,
    required bool finished,
    required List<_ifxqry38.StateLine> lines,
  }) = _StateNewsImpl;

  factory StateNews.fromJson(Map<String, dynamic> jsonSerialization) {
    return StateNews(
      readVersion: jsonSerialization['readVersion'] as int,
      readStep: jsonSerialization['readStep'] as String?,
      finished: _is.BoolJsonExtension.fromJson(jsonSerialization['finished']),
      lines: _i9eg9cwp.Protocol().deserialize<List<_ifxqry38.StateLine>>(
        jsonSerialization['lines'],
      ),
    );
  }

  /// The newest of its versions you read, by ✓ on its row, a rest or a
  /// click on it, or Mark all read; 0 for none, an item new since.
  int readVersion;

  /// The step a feature was at, or a fix's stage, as of that version;
  /// null for none, an item new since or up next then included.
  String? readStep;

  /// Whether it was done since.
  bool finished;

  /// Its lines since, the newest first.
  List<_ifxqry38.StateLine> lines;

  /// Returns a shallow copy of this [StateNews]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  StateNews copyWith({
    int? readVersion,
    String? readStep,
    bool? finished,
    List<_ifxqry38.StateLine>? lines,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'StateNews',
      'readVersion': readVersion,
      if (readStep != null) 'readStep': readStep,
      'finished': finished,
      'lines': lines.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'StateNews',
      'readVersion': readVersion,
      if (readStep != null) 'readStep': readStep,
      'finished': finished,
      'lines': lines.toJson(valueToJson: (v) => v.toJsonForProtocol()),
    };
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _StateNewsImpl extends StateNews {
  _StateNewsImpl({
    required int readVersion,
    String? readStep,
    required bool finished,
    required List<_ifxqry38.StateLine> lines,
  }) : super._(
         readVersion: readVersion,
         readStep: readStep,
         finished: finished,
         lines: lines,
       );

  /// Returns a shallow copy of this [StateNews]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  StateNews copyWith({
    int? readVersion,
    Object? readStep = _Undefined,
    bool? finished,
    List<_ifxqry38.StateLine>? lines,
  }) {
    return StateNews(
      readVersion: readVersion ?? this.readVersion,
      readStep: readStep is String? ? readStep : this.readStep,
      finished: finished ?? this.finished,
      lines: lines ?? this.lines.map((e0) => e0.copyWith()).toList(),
    );
  }
}
