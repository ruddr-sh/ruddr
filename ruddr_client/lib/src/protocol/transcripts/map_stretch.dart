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

/// A stretch of a chat's history in its map (S119): about a page of it,
/// fixed once the next starts, and what the thread draws of it, folded as
/// the thread folds it (thread.dart, entriesOf).
abstract class MapStretch
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  MapStretch._({
    this.cursor,
    required this.from,
    required this.to,
    required this.messages,
    required this.runs,
    required this.lines,
  });

  factory MapStretch({
    String? cursor,
    required DateTime from,
    required DateTime to,
    required int messages,
    required int runs,
    required int lines,
  }) = _MapStretchImpl;

  factory MapStretch.fromJson(Map<String, dynamic> jsonSerialization) {
    return MapStretch(
      cursor: jsonSerialization['cursor'] as String?,
      from: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['from']),
      to: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['to']),
      messages: jsonSerialization['messages'] as int,
      runs: jsonSerialization['runs'] as int,
      lines: jsonSerialization['lines'] as int,
    );
  }

  /// The cursor chat.page reads the page ending at its top with, which
  /// holds it, and may hold older items too; null for the newest, which
  /// the chat's newest page holds.
  String? cursor;

  /// Its oldest item's time and its newest's.
  DateTime from;

  DateTime to;

  /// The bubbles that start in it: your messages, and the agent's
  /// messages in turns of yours.
  int messages;

  /// The folded runs of information lines that start in it.
  int runs;

  /// The lines that stand alone: compactions, pauses and resumes, picks,
  /// Allow?s, and the cards of decisions, pages and threads.
  int lines;

  /// Returns a shallow copy of this [MapStretch]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  MapStretch copyWith({
    String? cursor,
    DateTime? from,
    DateTime? to,
    int? messages,
    int? runs,
    int? lines,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'MapStretch',
      if (cursor != null) 'cursor': cursor,
      'from': from.toJson(),
      'to': to.toJson(),
      'messages': messages,
      'runs': runs,
      'lines': lines,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'MapStretch',
      if (cursor != null) 'cursor': cursor,
      'from': from.toJson(),
      'to': to.toJson(),
      'messages': messages,
      'runs': runs,
      'lines': lines,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _MapStretchImpl extends MapStretch {
  _MapStretchImpl({
    String? cursor,
    required DateTime from,
    required DateTime to,
    required int messages,
    required int runs,
    required int lines,
  }) : super._(
         cursor: cursor,
         from: from,
         to: to,
         messages: messages,
         runs: runs,
         lines: lines,
       );

  /// Returns a shallow copy of this [MapStretch]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  MapStretch copyWith({
    Object? cursor = _Undefined,
    DateTime? from,
    DateTime? to,
    int? messages,
    int? runs,
    int? lines,
  }) {
    return MapStretch(
      cursor: cursor is String? ? cursor : this.cursor,
      from: from ?? this.from,
      to: to ?? this.to,
      messages: messages ?? this.messages,
      runs: runs ?? this.runs,
      lines: lines ?? this.lines,
    );
  }
}
