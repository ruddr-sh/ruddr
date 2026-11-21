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
import '../files/files_entry.dart' as _ilh8adlp;
import '../files/files_tree_event_kind.dart' as _iz3un5wo;

/// What Files' tree stream sends of a worktree (S148): each of its
/// folders and files, as the server keeps them, whole, first and again
/// after each change to them.
abstract class FilesTreeEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  FilesTreeEvent._({
    required this.kind,
    this.entries,
  });

  factory FilesTreeEvent({
    required _iz3un5wo.FilesTreeEventKind kind,
    List<_ilh8adlp.FilesEntry>? entries,
  }) = _FilesTreeEventImpl;

  factory FilesTreeEvent.fromJson(Map<String, dynamic> jsonSerialization) {
    return FilesTreeEvent(
      kind: _iz3un5wo.FilesTreeEventKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      entries: jsonSerialization['entries'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_ilh8adlp.FilesEntry>>(
              jsonSerialization['entries'],
            ),
    );
  }

  _iz3un5wo.FilesTreeEventKind kind;

  /// Every folder and file of the worktree, those git tracks and those it
  /// doesn't ignore, each by its path from its top, its folders first,
  /// each by its path, case aside; for [FilesTreeEventKind.tree].
  List<_ilh8adlp.FilesEntry>? entries;

  /// Returns a shallow copy of this [FilesTreeEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  FilesTreeEvent copyWith({
    _iz3un5wo.FilesTreeEventKind? kind,
    List<_ilh8adlp.FilesEntry>? entries =
        const _isc.$UndefinedList<_ilh8adlp.FilesEntry>(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'FilesTreeEvent',
      'kind': kind.toJson(),
      if (entries != null)
        'entries': entries?.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'FilesTreeEvent',
      'kind': kind.toJson(),
      if (entries != null)
        'entries': entries?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _FilesTreeEventImpl extends FilesTreeEvent {
  _FilesTreeEventImpl({
    required _iz3un5wo.FilesTreeEventKind kind,
    List<_ilh8adlp.FilesEntry>? entries,
  }) : super._(
         kind: kind,
         entries: entries,
       );

  /// Returns a shallow copy of this [FilesTreeEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  FilesTreeEvent copyWith({
    _iz3un5wo.FilesTreeEventKind? kind,
    List<_ilh8adlp.FilesEntry>? entries =
        const _isc.$UndefinedList<_ilh8adlp.FilesEntry>(),
  }) {
    return FilesTreeEvent(
      kind: kind ?? this.kind,
      entries: entries is _isc.UndefinedSentinel
          ? this.entries?.map((e0) => e0.copyWith()).toList()
          : entries,
    );
  }
}
