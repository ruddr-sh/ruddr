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
import '../chats/chat_event.dart' as _icdvpz4v;
import '../chats/subagent_run.dart' as _il511wvq;
import '../transcripts/chat_page.dart' as _it55v757;

/// What a subagent's run tells while it's open (S976; `chat.watchSubagent`),
/// one of these at a time.
abstract class SubagentEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  SubagentEvent._({
    this.run,
    this.page,
    this.event,
  });

  factory SubagentEvent({
    _il511wvq.SubagentRun? run,
    _it55v757.ChatPage? page,
    _icdvpz4v.ChatEvent? event,
  }) = _SubagentEventImpl;

  factory SubagentEvent.fromJson(Map<String, dynamic> jsonSerialization) {
    return SubagentEvent(
      run: jsonSerialization['run'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_il511wvq.SubagentRun>(
              jsonSerialization['run'],
            ),
      page: jsonSerialization['page'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_it55v757.ChatPage>(
              jsonSerialization['page'],
            ),
      event: jsonSerialization['event'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_icdvpz4v.ChatEvent>(
              jsonSerialization['event'],
            ),
    );
  }

  /// What it says of itself now: first, and each time that moves, its step and
  /// its tokens at most once a second.
  _il511wvq.SubagentRun? run;

  /// Its newest page, as a chat's: once it opened, and whole again each time it
  /// goes on after its end. None for one that can't be read.
  _it55v757.ChatPage? page;

  /// What came in it, or what of it changed, as a chat's stream tells it:
  /// `items` and `turnFinished` alone.
  _icdvpz4v.ChatEvent? event;

  /// Returns a shallow copy of this [SubagentEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  SubagentEvent copyWith({
    _il511wvq.SubagentRun? run = const _UndefinedSubagentEvent$run(),
    _it55v757.ChatPage? page = const _UndefinedSubagentEvent$page(),
    _icdvpz4v.ChatEvent? event = const _UndefinedSubagentEvent$event(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'SubagentEvent',
      if (run != null) 'run': run?.toJson(),
      if (page != null) 'page': page?.toJson(),
      if (event != null) 'event': event?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'SubagentEvent',
      if (run != null) 'run': run?.toJsonForProtocol(),
      if (page != null) 'page': page?.toJsonForProtocol(),
      if (event != null) 'event': event?.toJsonForProtocol(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _UndefinedSubagentEvent$run extends _isc.UndefinedSentinel
    implements _il511wvq.SubagentRun {
  const _UndefinedSubagentEvent$run();
}

class _UndefinedSubagentEvent$page extends _isc.UndefinedSentinel
    implements _it55v757.ChatPage {
  const _UndefinedSubagentEvent$page();
}

class _UndefinedSubagentEvent$event extends _isc.UndefinedSentinel
    implements _icdvpz4v.ChatEvent {
  const _UndefinedSubagentEvent$event();
}

class _SubagentEventImpl extends SubagentEvent {
  _SubagentEventImpl({
    _il511wvq.SubagentRun? run,
    _it55v757.ChatPage? page,
    _icdvpz4v.ChatEvent? event,
  }) : super._(
         run: run,
         page: page,
         event: event,
       );

  /// Returns a shallow copy of this [SubagentEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  SubagentEvent copyWith({
    _il511wvq.SubagentRun? run = const _UndefinedSubagentEvent$run(),
    _it55v757.ChatPage? page = const _UndefinedSubagentEvent$page(),
    _icdvpz4v.ChatEvent? event = const _UndefinedSubagentEvent$event(),
  }) {
    return SubagentEvent(
      run: run is _isc.UndefinedSentinel ? this.run?.copyWith() : run,
      page: page is _isc.UndefinedSentinel ? this.page?.copyWith() : page,
      event: event is _isc.UndefinedSentinel ? this.event?.copyWith() : event,
    );
  }
}
