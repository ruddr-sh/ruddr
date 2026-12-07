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
import '../state/state_line.dart' as _ifxqry38;

/// What changed on an item since you read it (design page 8, What
/// changed is marked where it stands): the version you read, whether it
/// finished since, and its lines since. The app words it; the agent
/// writes no summary.
abstract class StateNews
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  StateNews._({
    required this.readVersion,
    required this.finished,
    required this.lines,
  });

  factory StateNews({
    required int readVersion,
    required bool finished,
    required List<_ifxqry38.StateLine> lines,
  }) = _StateNewsImpl;

  factory StateNews.fromJson(Map<String, dynamic> jsonSerialization) {
    return StateNews(
      readVersion: jsonSerialization['readVersion'] as int,
      finished: _isc.BoolJsonExtension.fromJson(jsonSerialization['finished']),
      lines: _iiuo4gst.Protocol().deserialize<List<_ifxqry38.StateLine>>(
        jsonSerialization['lines'],
      ),
    );
  }

  /// The newest of its versions you read, by ✓ on its row, a rest or a
  /// click on it, or Mark all read; 0 for none, an item new since.
  int readVersion;

  /// Whether it was done since.
  bool finished;

  /// None (S352): the app draws only that it changed, and its lines
  /// since are its history's, which state.block reads whole. A server
  /// before S352 sent them, the newest first.
  List<_ifxqry38.StateLine> lines;

  /// Returns a shallow copy of this [StateNews]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  StateNews copyWith({
    int? readVersion,
    bool? finished,
    List<_ifxqry38.StateLine>? lines,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'StateNews',
      'readVersion': readVersion,
      'finished': finished,
      'lines': lines.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'StateNews',
      'readVersion': readVersion,
      'finished': finished,
      'lines': lines.toJson(valueToJson: (v) => v.toJsonForProtocol()),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _StateNewsImpl extends StateNews {
  _StateNewsImpl({
    required int readVersion,
    required bool finished,
    required List<_ifxqry38.StateLine> lines,
  }) : super._(
         readVersion: readVersion,
         finished: finished,
         lines: lines,
       );

  /// Returns a shallow copy of this [StateNews]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  StateNews copyWith({
    int? readVersion,
    bool? finished,
    List<_ifxqry38.StateLine>? lines,
  }) {
    return StateNews(
      readVersion: readVersion ?? this.readVersion,
      finished: finished ?? this.finished,
      lines: lines ?? this.lines.map((e0) => e0.copyWith()).toList(),
    );
  }
}
