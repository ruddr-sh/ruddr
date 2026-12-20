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

/// A part of a project, as the team's settings declare it (S227): the
/// paths that are its, its check, which a land runs once any patch it
/// lands touches one of them, its tests, which run after its check, and
/// the line that reruns some of them (S469), the line that lists its
/// test files (S487), its after-step, which runs once that land landed,
/// the parts it reads (S280), and the guard its steps run under (S537).
abstract class LandPart
    implements _is.SerializableModel, _is.ProtocolSerialization {
  LandPart._({
    required this.name,
    required this.paths,
    this.check,
    this.tests,
    this.rerun,
    this.files,
    this.after,
    this.reads,
    this.guard,
  });

  factory LandPart({
    required String name,
    required List<String> paths,
    String? check,
    String? tests,
    String? rerun,
    String? files,
    String? after,
    List<String>? reads,
    String? guard,
  }) = _LandPartImpl;

  factory LandPart.fromJson(Map<String, dynamic> jsonSerialization) {
    return LandPart(
      name: jsonSerialization['name'] as String,
      paths: _i9eg9cwp.Protocol().deserialize<List<String>>(
        jsonSerialization['paths'],
      ),
      check: jsonSerialization['check'] as String?,
      tests: jsonSerialization['tests'] as String?,
      rerun: jsonSerialization['rerun'] as String?,
      files: jsonSerialization['files'] as String?,
      after: jsonSerialization['after'] as String?,
      reads: jsonSerialization['reads'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<String>>(
              jsonSerialization['reads'],
            ),
      guard: jsonSerialization['guard'] as String?,
    );
  }

  String name;

  List<String> paths;

  String? check;

  /// Its tests, a shell's script run after its check, last in the part,
  /// to their end whatever fails (S469; SPEC §19, *A check that fails on
  /// tests alone*); null for none, or on a land from before S469.
  String? tests;

  /// The line that runs again those of its tests in the files it's
  /// given, as `$1` on, each as its tests' output named it, in their
  /// company and their order: their batch, where the part batches its
  /// files, or else their file (S469); null for none, whose tests never
  /// run again.
  String? rerun;

  /// The line that prints its test files, a path a line, as its rerun
  /// line takes them (S487; SPEC §19, *A check that fails on tests
  /// alone*): with it, its tests stop at their first failure, which runs
  /// again then, and the files that didn't pass whole run after it,
  /// through its rerun line; null for none, whose tests run to their end.
  String? files;

  String? after;

  /// The parts it reads, by their names (S280): a commit touching one of
  /// them that lands while a land of this part checks makes that land
  /// check this part again; null for none, or on a land from before S280.
  List<String>? reads;

  /// Its guard words, a command handed `<log> <command…>`, which its check
  /// and its tests each run under in place of its checker's or its
  /// project's (S537); null for theirs, or on a land from before S537.
  String? guard;

  /// Returns a shallow copy of this [LandPart]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  LandPart copyWith({
    String? name,
    List<String>? paths,
    String? check,
    String? tests,
    String? rerun,
    String? files,
    String? after,
    List<String>? reads = const _is.$UndefinedList<String>(),
    String? guard,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'LandPart',
      'name': name,
      'paths': paths.toJson(),
      if (check != null) 'check': check,
      if (tests != null) 'tests': tests,
      if (rerun != null) 'rerun': rerun,
      if (files != null) 'files': files,
      if (after != null) 'after': after,
      if (reads != null) 'reads': reads?.toJson(),
      if (guard != null) 'guard': guard,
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

class _LandPartImpl extends LandPart {
  _LandPartImpl({
    required String name,
    required List<String> paths,
    String? check,
    String? tests,
    String? rerun,
    String? files,
    String? after,
    List<String>? reads,
    String? guard,
  }) : super._(
         name: name,
         paths: paths,
         check: check,
         tests: tests,
         rerun: rerun,
         files: files,
         after: after,
         reads: reads,
         guard: guard,
       );

  /// Returns a shallow copy of this [LandPart]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  LandPart copyWith({
    String? name,
    List<String>? paths,
    Object? check = _Undefined,
    Object? tests = _Undefined,
    Object? rerun = _Undefined,
    Object? files = _Undefined,
    Object? after = _Undefined,
    List<String>? reads = const _is.$UndefinedList<String>(),
    Object? guard = _Undefined,
  }) {
    return LandPart(
      name: name ?? this.name,
      paths: paths ?? this.paths.map((e0) => e0).toList(),
      check: check is String? ? check : this.check,
      tests: tests is String? ? tests : this.tests,
      rerun: rerun is String? ? rerun : this.rerun,
      files: files is String? ? files : this.files,
      after: after is String? ? after : this.after,
      reads: reads is _is.UndefinedSentinel
          ? this.reads?.map((e0) => e0).toList()
          : reads,
      guard: guard is String? ? guard : this.guard,
    );
  }
}
