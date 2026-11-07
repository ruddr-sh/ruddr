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
import 'package:command_client/src/protocol/agents/agent_view.dart'
    as _ivnvwtfz;
import 'package:command_client/src/protocol/agents/fleet_event.dart'
    as _i1neo7gj;
import 'package:command_client/src/protocol/agents/launch_request.dart'
    as _ig8hkvz1;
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

  /// Starts a chat's agent with the §8 recipe, and creates its chat row.
  _ida.Future<_ivnvwtfz.AgentView> launch(_ig8hkvz1.LaunchRequest request) =>
      caller.callServerEndpoint<_ivnvwtfz.AgentView>(
        'agents',
        'launch',
        {'request': request},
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

  /// Ends the agent's program and removes its terminal.
  _ida.Future<void> stop(String agentId) => caller.callServerEndpoint<void>(
    'agents',
    'stop',
    {'agentId': agentId},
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
  }

  late final EndpointAgents agents;

  @override
  Map<String, _isc.EndpointRef> get endpointRefLookup => {'agents': agents};

  @override
  Map<String, _isc.ModuleEndpointCaller> get moduleLookup => {};
}
