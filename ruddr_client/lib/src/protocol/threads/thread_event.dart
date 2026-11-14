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
import '../threads/chat_thread.dart' as _i9mwe651;
import '../threads/thread_event_kind.dart' as _i8t0ve04;

/// A chat's threads' stream's one envelope (SPEC §12.1; threads.watch): a
/// snapshot of the chat's threads first, then each change.
abstract class ThreadEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ThreadEvent._({
    required this.kind,
    this.threads,
    this.thread,
  });

  factory ThreadEvent({
    required _i8t0ve04.ThreadEventKind kind,
    List<_i9mwe651.ChatThread>? threads,
    _i9mwe651.ChatThread? thread,
  }) = _ThreadEventImpl;

  factory ThreadEvent.fromJson(Map<String, dynamic> jsonSerialization) {
    return ThreadEvent(
      kind: _i8t0ve04.ThreadEventKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      threads: jsonSerialization['threads'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_i9mwe651.ChatThread>>(
              jsonSerialization['threads'],
            ),
      thread: jsonSerialization['thread'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_i9mwe651.ChatThread>(
              jsonSerialization['thread'],
            ),
    );
  }

  _i8t0ve04.ThreadEventKind kind;

  /// snapshot: each of the chat's threads, in the order they were started.
  List<_i9mwe651.ChatThread>? threads;

  /// changed: the thread as it is now, a new one included.
  _i9mwe651.ChatThread? thread;

  /// Returns a shallow copy of this [ThreadEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ThreadEvent copyWith({
    _i8t0ve04.ThreadEventKind? kind,
    List<_i9mwe651.ChatThread>? threads =
        const _isc.$UndefinedList<_i9mwe651.ChatThread>(),
    _i9mwe651.ChatThread? thread = const _UndefinedThreadEvent$thread(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ThreadEvent',
      'kind': kind.toJson(),
      if (threads != null)
        'threads': threads?.toJson(valueToJson: (v) => v.toJson()),
      if (thread != null) 'thread': thread?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ThreadEvent',
      'kind': kind.toJson(),
      if (threads != null)
        'threads': threads?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (thread != null) 'thread': thread?.toJsonForProtocol(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _UndefinedThreadEvent$thread extends _isc.UndefinedSentinel
    implements _i9mwe651.ChatThread {
  const _UndefinedThreadEvent$thread();
}

class _ThreadEventImpl extends ThreadEvent {
  _ThreadEventImpl({
    required _i8t0ve04.ThreadEventKind kind,
    List<_i9mwe651.ChatThread>? threads,
    _i9mwe651.ChatThread? thread,
  }) : super._(
         kind: kind,
         threads: threads,
         thread: thread,
       );

  /// Returns a shallow copy of this [ThreadEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ThreadEvent copyWith({
    _i8t0ve04.ThreadEventKind? kind,
    List<_i9mwe651.ChatThread>? threads =
        const _isc.$UndefinedList<_i9mwe651.ChatThread>(),
    _i9mwe651.ChatThread? thread = const _UndefinedThreadEvent$thread(),
  }) {
    return ThreadEvent(
      kind: kind ?? this.kind,
      threads: threads is _isc.UndefinedSentinel
          ? this.threads?.map((e0) => e0.copyWith()).toList()
          : threads,
      thread: thread is _isc.UndefinedSentinel
          ? this.thread?.copyWith()
          : thread,
    );
  }
}
