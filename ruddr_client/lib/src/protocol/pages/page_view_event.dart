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
import '../pages/page_entry.dart' as _i4e4nqib;
import '../pages/page_version.dart' as _iv9luq29;
import '../pages/page_view_event_kind.dart' as _iejkz37k;

/// One page's stream's one envelope (SPEC §12.1; pages.get): a snapshot
/// of the version asked for and the thread first, then each new entry of
/// the thread and each version published.
abstract class PageViewEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  PageViewEvent._({
    required this.kind,
    this.version,
    this.thread,
    this.entry,
    this.seenVersion,
  });

  factory PageViewEvent({
    required _iejkz37k.PageViewEventKind kind,
    _iv9luq29.PageVersion? version,
    List<_i4e4nqib.PageEntry>? thread,
    _i4e4nqib.PageEntry? entry,
    int? seenVersion,
  }) = _PageViewEventImpl;

  factory PageViewEvent.fromJson(Map<String, dynamic> jsonSerialization) {
    return PageViewEvent(
      kind: _iejkz37k.PageViewEventKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      version: jsonSerialization['version'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_iv9luq29.PageVersion>(
              jsonSerialization['version'],
            ),
      thread: jsonSerialization['thread'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_i4e4nqib.PageEntry>>(
              jsonSerialization['thread'],
            ),
      entry: jsonSerialization['entry'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_i4e4nqib.PageEntry>(
              jsonSerialization['entry'],
            ),
      seenVersion: jsonSerialization['seenVersion'] as int?,
    );
  }

  _iejkz37k.PageViewEventKind kind;

  /// snapshot: the version asked for. version: the one just published.
  _iv9luq29.PageVersion? version;

  /// snapshot: the thread's entries, in order.
  List<_i4e4nqib.PageEntry>? thread;

  /// entry: the thread's new entry.
  _i4e4nqib.PageEntry? entry;

  /// snapshot: the newest version you looked at, its row's seenVersion
  /// then, 0 for none.
  int? seenVersion;

  /// Returns a shallow copy of this [PageViewEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  PageViewEvent copyWith({
    _iejkz37k.PageViewEventKind? kind,
    _iv9luq29.PageVersion? version = const _UndefinedPageViewEvent$version(),
    List<_i4e4nqib.PageEntry>? thread =
        const _isc.$UndefinedList<_i4e4nqib.PageEntry>(),
    _i4e4nqib.PageEntry? entry = const _UndefinedPageViewEvent$entry(),
    int? seenVersion,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PageViewEvent',
      'kind': kind.toJson(),
      if (version != null) 'version': version?.toJson(),
      if (thread != null)
        'thread': thread?.toJson(valueToJson: (v) => v.toJson()),
      if (entry != null) 'entry': entry?.toJson(),
      if (seenVersion != null) 'seenVersion': seenVersion,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'PageViewEvent',
      'kind': kind.toJson(),
      if (version != null) 'version': version?.toJsonForProtocol(),
      if (thread != null)
        'thread': thread?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (entry != null) 'entry': entry?.toJsonForProtocol(),
      if (seenVersion != null) 'seenVersion': seenVersion,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedPageViewEvent$version extends _isc.UndefinedSentinel
    implements _iv9luq29.PageVersion {
  const _UndefinedPageViewEvent$version();
}

class _UndefinedPageViewEvent$entry extends _isc.UndefinedSentinel
    implements _i4e4nqib.PageEntry {
  const _UndefinedPageViewEvent$entry();
}

class _PageViewEventImpl extends PageViewEvent {
  _PageViewEventImpl({
    required _iejkz37k.PageViewEventKind kind,
    _iv9luq29.PageVersion? version,
    List<_i4e4nqib.PageEntry>? thread,
    _i4e4nqib.PageEntry? entry,
    int? seenVersion,
  }) : super._(
         kind: kind,
         version: version,
         thread: thread,
         entry: entry,
         seenVersion: seenVersion,
       );

  /// Returns a shallow copy of this [PageViewEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  PageViewEvent copyWith({
    _iejkz37k.PageViewEventKind? kind,
    _iv9luq29.PageVersion? version = const _UndefinedPageViewEvent$version(),
    List<_i4e4nqib.PageEntry>? thread =
        const _isc.$UndefinedList<_i4e4nqib.PageEntry>(),
    _i4e4nqib.PageEntry? entry = const _UndefinedPageViewEvent$entry(),
    Object? seenVersion = _Undefined,
  }) {
    return PageViewEvent(
      kind: kind ?? this.kind,
      version: version is _isc.UndefinedSentinel
          ? this.version?.copyWith()
          : version,
      thread: thread is _isc.UndefinedSentinel
          ? this.thread?.map((e0) => e0.copyWith()).toList()
          : thread,
      entry: entry is _isc.UndefinedSentinel ? this.entry?.copyWith() : entry,
      seenVersion: seenVersion is int? ? seenVersion : this.seenVersion,
    );
  }
}
