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
import 'dart:async' as _ida;
import 'package:command_client/src/protocol/agents/agent_kind.dart'
    as _ibu1gzfl;
import 'package:command_client/src/protocol/agents/agent_session.dart'
    as _i35ryq0w;
import 'package:command_client/src/protocol/agents/agent_view.dart'
    as _ivnvwtfz;
import 'package:command_client/src/protocol/agents/bring_in_result.dart'
    as _ix4288m0;
import 'package:command_client/src/protocol/agents/fleet_event.dart'
    as _i1neo7gj;
import 'package:command_client/src/protocol/agents/launch_request.dart'
    as _ig8hkvz1;
import 'package:command_client/src/protocol/agents/screen_view.dart'
    as _ijahmogw;
import 'package:command_client/src/protocol/approvals/approval_answer.dart'
    as _ikqaf2x9;
import 'package:command_client/src/protocol/chats/chat_event.dart' as _igq66wcj;
import 'package:command_client/src/protocol/chats/chat_list_event.dart'
    as _i91qt07x;
import 'package:command_client/src/protocol/transcripts/chat_page.dart'
    as _i1gwxii6;
import 'package:http/http.dart' as _i85jenna;
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import 'protocol.dart' as _il2as5qe;

/// The agents of the chats (SPEC §12.3). Errors are [AgentException]s.
/// {@category Endpoint}
class EndpointAgents extends _isc.EndpointRef {
  EndpointAgents(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'agents';

  /// The fleet: a snapshot, then changes, and a fresh snapshot after each
  /// hc resync.
  _ida.Stream<_i1neo7gj.FleetEvent> watchFleet() =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_i1neo7gj.FleetEvent>,
        _i1neo7gj.FleetEvent
      >(
        'agents',
        'watchFleet',
        {},
        {},
      );

  /// Starts a chat's agent with the §8 recipe, and creates its chat row;
  /// with a session, resumes it in the new chat (§8.5).
  _ida.Future<_ivnvwtfz.AgentView> launch(_ig8hkvz1.LaunchRequest request) =>
      caller.callServerEndpoint<_ivnvwtfz.AgentView>(
        'agents',
        'launch',
        {'request': request},
      );

  /// Brings [request]'s session in (§8.5), again as often as it's asked:
  /// into a new chat, or the chat that holds it, its agent there already
  /// or its stuck launch gone again. Says which it did.
  _ida.Future<_ix4288m0.BringInResult> bringIn(
    _ig8hkvz1.LaunchRequest request,
  ) => caller.callServerEndpoint<_ix4288m0.BringInResult>(
    'agents',
    'bringIn',
    {'request': request},
  );

  /// The sessions of [kind] in [folder] that no chat holds, newest first,
  /// at most 20, for `bring_in.dart --list` (§8.5).
  _ida.Future<List<_i35ryq0w.AgentSession>> sessions(
    _ibu1gzfl.AgentKind kind,
    String folder,
  ) => caller.callServerEndpoint<List<_i35ryq0w.AgentSession>>(
    'agents',
    'sessions',
    {
      'kind': kind,
      'folder': folder,
    },
  );

  /// Sends [text] straight in (D11); with [interrupt], stops the turn first.
  _ida.Future<void> send(
    String agentId,
    String text, {
    bool? interrupt,
  }) => caller.callServerEndpoint<void>(
    'agents',
    'send',
    {
      'agentId': agentId,
      'text': text,
      'interrupt': interrupt,
    },
  );

  /// Presses the agent's stop key.
  _ida.Future<void> interrupt(String agentId) =>
      caller.callServerEndpoint<void>(
        'agents',
        'interrupt',
        {'agentId': agentId},
      );

  /// The agent's screen as text and when it was read, for the screen view;
  /// the app asks every second while it's open.
  _ida.Future<_ijahmogw.ScreenView> screen(String agentId) =>
      caller.callServerEndpoint<_ijahmogw.ScreenView>(
        'agents',
        'screen',
        {'agentId': agentId},
      );

  /// Presses one key in the agent's terminal: a character, or `enter`,
  /// `esc`, `tab`, `shift+tab`, `backspace`, `up`, `down`, `left`, `right` or
  /// `ctrl+c`. The chat shows it as a line.
  _ida.Future<void> keys(
    String agentId,
    String key,
  ) => caller.callServerEndpoint<void>(
    'agents',
    'keys',
    {
      'agentId': agentId,
      'key': key,
    },
  );

  /// Ends the agent's program and removes its terminal.
  _ida.Future<void> stop(String agentId) => caller.callServerEndpoint<void>(
    'agents',
    'stop',
    {'agentId': agentId},
  );
}

/// The chats' Allow? cards (SPEC §10, §12.3). Errors are [AgentException]s.
/// {@category Endpoint}
class EndpointApprovals extends _isc.EndpointRef {
  EndpointApprovals(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'approvals';

  /// Answers the approval [approvalId] with Allow or Deny. The first answer
  /// wins: a later one gets `alreadyAnswered`, with the first.
  ///
  /// [message] is for a deny's reason; the hook gives Claude its own, "Denied
  /// from the chat" (§8.4), so it isn't used yet.
  _ida.Future<_ikqaf2x9.ApprovalAnswer> answer(
    String approvalId,
    bool allow, {
    String? message,
  }) => caller.callServerEndpoint<_ikqaf2x9.ApprovalAnswer>(
    'approvals',
    'answer',
    {
      'approvalId': approvalId,
      'allow': allow,
      'message': message,
    },
  );
}

/// One chat's history and live stream (SPEC §12.3, §12.4). Errors are
/// [AgentException]s.
/// {@category Endpoint}
class EndpointChat extends _isc.EndpointRef {
  EndpointChat(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'chat';

  /// The page of the chat's history ending at [before], or its newest.
  _ida.Future<_i1gwxii6.ChatPage> page(
    int chatId, {
    String? before,
  }) => caller.callServerEndpoint<_i1gwxii6.ChatPage>(
    'chat',
    'page',
    {
      'chatId': chatId,
      'before': before,
    },
  );

  /// `resync` first, then live items, status and turns.
  _ida.Stream<_igq66wcj.ChatEvent> watch(int chatId) =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_igq66wcj.ChatEvent>,
        _igq66wcj.ChatEvent
      >(
        'chat',
        'watch',
        {'chatId': chatId},
        {},
      );
}

/// The rail's rows (SPEC §12.3).
/// {@category Endpoint}
class EndpointChats extends _isc.EndpointRef {
  EndpointChats(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'chats';

  /// Every chat, the most recently active first, then each change.
  _ida.Stream<_i91qt07x.ChatListEvent> watchList() =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_i91qt07x.ChatListEvent>,
        _i91qt07x.ChatListEvent
      >(
        'chats',
        'watchList',
        {},
        {},
      );
}

class Client extends _isc.ServerpodClientShared {
  Client(
    String host, {
    dynamic securityContext,
    Duration? streamingConnectionTimeout,
    Duration? connectionTimeout,
    Function(
      _isc.MethodCallContext,
      Object,
      StackTrace,
    )?
    onFailedCall,
    Function(_isc.MethodCallContext)? onSucceededCall,
    bool? disconnectStreamsOnLostInternetConnection,
    _i85jenna.Client? httpClientOverride,
  }) : super(
         host,
         _il2as5qe.Protocol(),
         securityContext: securityContext,
         streamingConnectionTimeout: streamingConnectionTimeout,
         connectionTimeout: connectionTimeout,
         onFailedCall: onFailedCall,
         onSucceededCall: onSucceededCall,
         disconnectStreamsOnLostInternetConnection:
             disconnectStreamsOnLostInternetConnection,
         httpClientOverride: httpClientOverride,
       ) {
    agents = EndpointAgents(this);
    approvals = EndpointApprovals(this);
    chat = EndpointChat(this);
    chats = EndpointChats(this);
  }

  late final EndpointAgents agents;

  late final EndpointApprovals approvals;

  late final EndpointChat chat;

  late final EndpointChats chats;

  @override
  Map<String, _isc.EndpointRef> get endpointRefLookup => {
    'agents': agents,
    'approvals': approvals,
    'chat': chat,
    'chats': chats,
  };

  @override
  Map<String, _isc.ModuleEndpointCaller> get moduleLookup => {};
}
