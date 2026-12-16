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
import 'package:serverpod/serverpod.dart' as _is;

/// A test a land's check ran again in its company that passed then, its
/// first failure a flake (S469; SPEC §19, *A check that fails on tests
/// alone*), recorded with the land's result before any commit, for the
/// coordinator to brief its own unit at its cause.
abstract class LandFlake
    implements _is.SerializableModel, _is.ProtocolSerialization {
  LandFlake._({
    required this.attempt,
    required this.partName,
    required this.file,
    required this.name,
    required this.lines,
    required this.log,
  });

  factory LandFlake({
    required int attempt,
    required String partName,
    required String file,
    required String name,
    required String lines,
    required String log,
  }) = _LandFlakeImpl;

  factory LandFlake.fromJson(Map<String, dynamic> jsonSerialization) {
    return LandFlake(
      attempt: jsonSerialization['attempt'] as int,
      partName: jsonSerialization['partName'] as String,
      file: jsonSerialization['file'] as String,
      name: jsonSerialization['name'] as String,
      lines: jsonSerialization['lines'] as String,
      log: jsonSerialization['log'] as String,
    );
  }

  /// The check it came in: how many times its land had gone back to check
  /// again by then ([UnitLand.rechecks]), 0 for its first.
  int attempt;

  /// Its part's name.
  String partName;

  /// Its own file, never its batch's, as its tests' output names it,
  /// from the repository's root where that's in its land's worktree.
  String file;

  /// Its full name within its file; none for a file that failed to load.
  String name;

  /// Its first run's failure: its line, then its message, its stack left
  /// out.
  String lines;

  /// Where its first run's output is kept, apart from its rerun's, which
  /// stays once its land's worktree and log go.
  String log;

  /// Returns a shallow copy of this [LandFlake]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  LandFlake copyWith({
    int? attempt,
    String? partName,
    String? file,
    String? name,
    String? lines,
    String? log,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'LandFlake',
      'attempt': attempt,
      'partName': partName,
      'file': file,
      'name': name,
      'lines': lines,
      'log': log,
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

class _LandFlakeImpl extends LandFlake {
  _LandFlakeImpl({
    required int attempt,
    required String partName,
    required String file,
    required String name,
    required String lines,
    required String log,
  }) : super._(
         attempt: attempt,
         partName: partName,
         file: file,
         name: name,
         lines: lines,
         log: log,
       );

  /// Returns a shallow copy of this [LandFlake]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  LandFlake copyWith({
    int? attempt,
    String? partName,
    String? file,
    String? name,
    String? lines,
    String? log,
  }) {
    return LandFlake(
      attempt: attempt ?? this.attempt,
      partName: partName ?? this.partName,
      file: file ?? this.file,
      name: name ?? this.name,
      lines: lines ?? this.lines,
      log: log ?? this.log,
    );
  }
}
