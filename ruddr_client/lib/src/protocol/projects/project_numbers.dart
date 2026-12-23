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

/// The numbers a project's views show in the rail (S621; shell.md, A
/// Projects view), each what its view's list would count, so that the rail
/// shows them with no list read.
abstract class ProjectNumbers
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ProjectNumbers._({
    required this.pages,
    required this.decisions,
    this.work,
    this.printed,
  });

  factory ProjectNumbers({
    required int pages,
    required int decisions,
    int? work,
    bool? printed,
  }) = _ProjectNumbersImpl;

  factory ProjectNumbers.fromJson(Map<String, dynamic> jsonSerialization) {
    return ProjectNumbers(
      pages: jsonSerialization['pages'] as int,
      decisions: jsonSerialization['decisions'] as int,
      work: jsonSerialization['work'] as int?,
      printed: jsonSerialization['printed'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['printed']),
    );
  }

  /// Pages' count: how many of its pages wait on you, an archived chat's
  /// too, none its agent dropped and none a review: with a question or a
  /// thread waiting on you, or notes of yours to send.
  int pages;

  /// Decisions' count: how many of its decisions wait on you, Not
  /// blocking ones among them.
  int decisions;

  /// Code's count: how many rows of its Work wait on you, from the rows
  /// the server holds, then as each is read again. Null while it doesn't
  /// hold them yet, or can't read them.
  int? work;

  /// Terminals' dot: whether one of its terminals printed since you last
  /// looked at it. Null until hc tells the server its terminals.
  bool? printed;

  /// Returns a shallow copy of this [ProjectNumbers]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ProjectNumbers copyWith({
    int? pages,
    int? decisions,
    int? work,
    bool? printed,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ProjectNumbers',
      'pages': pages,
      'decisions': decisions,
      if (work != null) 'work': work,
      if (printed != null) 'printed': printed,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ProjectNumbers',
      'pages': pages,
      'decisions': decisions,
      if (work != null) 'work': work,
      if (printed != null) 'printed': printed,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ProjectNumbersImpl extends ProjectNumbers {
  _ProjectNumbersImpl({
    required int pages,
    required int decisions,
    int? work,
    bool? printed,
  }) : super._(
         pages: pages,
         decisions: decisions,
         work: work,
         printed: printed,
       );

  /// Returns a shallow copy of this [ProjectNumbers]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ProjectNumbers copyWith({
    int? pages,
    int? decisions,
    Object? work = _Undefined,
    Object? printed = _Undefined,
  }) {
    return ProjectNumbers(
      pages: pages ?? this.pages,
      decisions: decisions ?? this.decisions,
      work: work is int? ? work : this.work,
      printed: printed is bool? ? printed : this.printed,
    );
  }
}
