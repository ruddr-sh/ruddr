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
import '../transcripts/scanned_run.dart' as _ied4byfl;

/// What an agent ran beside its turns, as its transcript's scan keeps it (S976;
/// KeptScan.ran; RunLedger), with where the scan it was kept with stopped: a
/// server gone back to, from before S976, keeps the scan further on and leaves
/// this as it was (S990).
abstract class ScannedRuns
    implements _is.SerializableModel, _is.ProtocolSerialization {
  ScannedRuns._({
    required this.readTo,
    required this.mark,
    required this.runs,
  });

  factory ScannedRuns({
    required int readTo,
    required int mark,
    required List<_ied4byfl.ScannedRun> runs,
  }) = _ScannedRunsImpl;

  factory ScannedRuns.fromJson(Map<String, dynamic> jsonSerialization) {
    return ScannedRuns(
      readTo: jsonSerialization['readTo'] as int,
      mark: jsonSerialization['mark'] as int,
      runs: _i9eg9cwp.Protocol().deserialize<List<_ied4byfl.ScannedRun>>(
        jsonSerialization['runs'],
      ),
    );
  }

  /// The scan's own as this was kept ([KeptScan.readTo], [KeptScan.mark]).
  int readTo;

  int mark;

  /// Each start, oldest first.
  List<_ied4byfl.ScannedRun> runs;

  /// Returns a shallow copy of this [ScannedRuns]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  ScannedRuns copyWith({
    int? readTo,
    int? mark,
    List<_ied4byfl.ScannedRun>? runs,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ScannedRuns',
      'readTo': readTo,
      'mark': mark,
      'runs': runs.toJson(valueToJson: (v) => v.toJson()),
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

class _ScannedRunsImpl extends ScannedRuns {
  _ScannedRunsImpl({
    required int readTo,
    required int mark,
    required List<_ied4byfl.ScannedRun> runs,
  }) : super._(
         readTo: readTo,
         mark: mark,
         runs: runs,
       );

  /// Returns a shallow copy of this [ScannedRuns]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  ScannedRuns copyWith({
    int? readTo,
    int? mark,
    List<_ied4byfl.ScannedRun>? runs,
  }) {
    return ScannedRuns(
      readTo: readTo ?? this.readTo,
      mark: mark ?? this.mark,
      runs: runs ?? this.runs.map((e0) => e0.copyWith()).toList(),
    );
  }
}
