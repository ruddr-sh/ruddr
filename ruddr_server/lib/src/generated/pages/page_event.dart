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
import '../pages/page.dart' as _icr3vdqo;
import '../pages/page_event_kind.dart' as _igc8e5kk;

/// The pages' stream's one envelope (SPEC §12.1; pages.watch): a snapshot
/// of the pointer rows first, then each change.
abstract class PageEvent
    implements _is.SerializableModel, _is.ProtocolSerialization {
  PageEvent._({
    required this.kind,
    this.pages,
    this.page,
  });

  factory PageEvent({
    required _igc8e5kk.PageEventKind kind,
    List<_icr3vdqo.Page>? pages,
    _icr3vdqo.Page? page,
  }) = _PageEventImpl;

  factory PageEvent.fromJson(Map<String, dynamic> jsonSerialization) {
    return PageEvent(
      kind: _igc8e5kk.PageEventKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      pages: jsonSerialization['pages'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<_icr3vdqo.Page>>(
              jsonSerialization['pages'],
            ),
      page: jsonSerialization['page'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<_icr3vdqo.Page>(
              jsonSerialization['page'],
            ),
    );
  }

  _igc8e5kk.PageEventKind kind;

  /// snapshot: every page's row, in the order they were opened.
  List<_icr3vdqo.Page>? pages;

  /// changed: the row as it is now, a new one included.
  _icr3vdqo.Page? page;

  /// Returns a shallow copy of this [PageEvent]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  PageEvent copyWith({
    _igc8e5kk.PageEventKind? kind,
    List<_icr3vdqo.Page>? pages = const _is.$UndefinedList<_icr3vdqo.Page>(),
    _icr3vdqo.Page? page = const _UndefinedPageEvent$page(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PageEvent',
      'kind': kind.toJson(),
      if (pages != null) 'pages': pages?.toJson(valueToJson: (v) => v.toJson()),
      if (page != null) 'page': page?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'PageEvent',
      'kind': kind.toJson(),
      if (pages != null)
        'pages': pages?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (page != null) 'page': page?.toJsonForProtocol(),
    };
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _UndefinedPageEvent$page extends _is.UndefinedSentinel
    implements _icr3vdqo.Page {
  const _UndefinedPageEvent$page();
}

class _PageEventImpl extends PageEvent {
  _PageEventImpl({
    required _igc8e5kk.PageEventKind kind,
    List<_icr3vdqo.Page>? pages,
    _icr3vdqo.Page? page,
  }) : super._(
         kind: kind,
         pages: pages,
         page: page,
       );

  /// Returns a shallow copy of this [PageEvent]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  PageEvent copyWith({
    _igc8e5kk.PageEventKind? kind,
    List<_icr3vdqo.Page>? pages = const _is.$UndefinedList<_icr3vdqo.Page>(),
    _icr3vdqo.Page? page = const _UndefinedPageEvent$page(),
  }) {
    return PageEvent(
      kind: kind ?? this.kind,
      pages: pages is _is.UndefinedSentinel
          ? this.pages?.map((e0) => e0.copyWith()).toList()
          : pages,
      page: page is _is.UndefinedSentinel ? this.page?.copyWith() : page,
    );
  }
}
