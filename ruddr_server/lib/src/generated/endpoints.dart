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
import 'package:ruddr_server/src/generated/agents/agent_kind.dart' as _iz9qp2ye;
import 'package:ruddr_server/src/generated/agents/launch_request.dart'
    as _iu2qilf2;
import 'package:serverpod/serverpod.dart' as _is;
import '../agents/agents_endpoint.dart' as _i8yc5wb0;
import '../approvals/approvals_endpoint.dart' as _is1nt0q3;
import '../chats/chat_endpoint.dart' as _islzekqx;
import '../chats/chats_endpoint.dart' as _itdgmvvj;
import '../roles/roles_endpoint.dart' as _inhwd6cx;

class Endpoints extends _is.EndpointDispatch {
  @override
  void initializeEndpoints(_is.Server server) {
    var endpoints = <String, _is.Endpoint>{
      'agents': _i8yc5wb0.AgentsEndpoint()
        ..initialize(
          server,
          'agents',
          null,
        ),
      'approvals': _is1nt0q3.ApprovalsEndpoint()
        ..initialize(
          server,
          'approvals',
          null,
        ),
      'chat': _islzekqx.ChatEndpoint()
        ..initialize(
          server,
          'chat',
          null,
        ),
      'chats': _itdgmvvj.ChatsEndpoint()
        ..initialize(
          server,
          'chats',
          null,
        ),
      'roles': _inhwd6cx.RolesEndpoint()
        ..initialize(
          server,
          'roles',
          null,
        ),
    };
    connectors['agents'] = _is.EndpointConnector(
      name: 'agents',
      endpoint: endpoints['agents']!,
      methodConnectors: {
        'launch': _is.MethodConnector(
          name: 'launch',
          params: {
            'request': _is.ParameterDescription(
              name: 'request',
              type: _is.getType<_iu2qilf2.LaunchRequest>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['agents'] as _i8yc5wb0.AgentsEndpoint).launch(
                    session,
                    params['request'],
                  ),
        ),
        'bringIn': _is.MethodConnector(
          name: 'bringIn',
          params: {
            'request': _is.ParameterDescription(
              name: 'request',
              type: _is.getType<_iu2qilf2.LaunchRequest>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['agents'] as _i8yc5wb0.AgentsEndpoint).bringIn(
                    session,
                    params['request'],
                  ),
        ),
        'sessions': _is.MethodConnector(
          name: 'sessions',
          params: {
            'kind': _is.ParameterDescription(
              name: 'kind',
              type: _is.getType<_iz9qp2ye.AgentKind>(),
              nullable: false,
            ),
            'folder': _is.ParameterDescription(
              name: 'folder',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['agents'] as _i8yc5wb0.AgentsEndpoint).sessions(
                    session,
                    params['kind'],
                    params['folder'],
                  ),
        ),
        'send': _is.MethodConnector(
          name: 'send',
          params: {
            'agentId': _is.ParameterDescription(
              name: 'agentId',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'text': _is.ParameterDescription(
              name: 'text',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'interrupt': _is.ParameterDescription(
              name: 'interrupt',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['agents'] as _i8yc5wb0.AgentsEndpoint).send(
                session,
                params['agentId'],
                params['text'],
                interrupt: params['interrupt'],
              ),
        ),
        'interrupt': _is.MethodConnector(
          name: 'interrupt',
          params: {
            'agentId': _is.ParameterDescription(
              name: 'agentId',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['agents'] as _i8yc5wb0.AgentsEndpoint).interrupt(
                    session,
                    params['agentId'],
                  ),
        ),
        'screen': _is.MethodConnector(
          name: 'screen',
          params: {
            'agentId': _is.ParameterDescription(
              name: 'agentId',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['agents'] as _i8yc5wb0.AgentsEndpoint).screen(
                    session,
                    params['agentId'],
                  ),
        ),
        'keys': _is.MethodConnector(
          name: 'keys',
          params: {
            'agentId': _is.ParameterDescription(
              name: 'agentId',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'key': _is.ParameterDescription(
              name: 'key',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['agents'] as _i8yc5wb0.AgentsEndpoint).keys(
                session,
                params['agentId'],
                params['key'],
              ),
        ),
        'stop': _is.MethodConnector(
          name: 'stop',
          params: {
            'agentId': _is.ParameterDescription(
              name: 'agentId',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['agents'] as _i8yc5wb0.AgentsEndpoint).stop(
                session,
                params['agentId'],
              ),
        ),
        'watchFleet': _is.MethodStreamConnector(
          name: 'watchFleet',
          params: {},
          streamParams: {},
          returnType: _is.MethodStreamReturnType.streamType,
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
                Map<String, Stream> streamParams,
              ) => (endpoints['agents'] as _i8yc5wb0.AgentsEndpoint).watchFleet(
                session,
              ),
        ),
      },
    );
    connectors['approvals'] = _is.EndpointConnector(
      name: 'approvals',
      endpoint: endpoints['approvals']!,
      methodConnectors: {
        'answer': _is.MethodConnector(
          name: 'answer',
          params: {
            'approvalId': _is.ParameterDescription(
              name: 'approvalId',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'allow': _is.ParameterDescription(
              name: 'allow',
              type: _is.getType<bool>(),
              nullable: false,
            ),
            'message': _is.ParameterDescription(
              name: 'message',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['approvals'] as _is1nt0q3.ApprovalsEndpoint)
                  .answer(
                    session,
                    params['approvalId'],
                    params['allow'],
                    message: params['message'],
                  ),
        ),
      },
    );
    connectors['chat'] = _is.EndpointConnector(
      name: 'chat',
      endpoint: endpoints['chat']!,
      methodConnectors: {
        'page': _is.MethodConnector(
          name: 'page',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'before': _is.ParameterDescription(
              name: 'before',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['chat'] as _islzekqx.ChatEndpoint).page(
                session,
                params['chatId'],
                before: params['before'],
              ),
        ),
        'watch': _is.MethodStreamConnector(
          name: 'watch',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          streamParams: {},
          returnType: _is.MethodStreamReturnType.streamType,
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
                Map<String, Stream> streamParams,
              ) => (endpoints['chat'] as _islzekqx.ChatEndpoint).watch(
                session,
                params['chatId'],
              ),
        ),
      },
    );
    connectors['chats'] = _is.EndpointConnector(
      name: 'chats',
      endpoint: endpoints['chats']!,
      methodConnectors: {
        'watchList': _is.MethodStreamConnector(
          name: 'watchList',
          params: {},
          streamParams: {},
          returnType: _is.MethodStreamReturnType.streamType,
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
                Map<String, Stream> streamParams,
              ) => (endpoints['chats'] as _itdgmvvj.ChatsEndpoint).watchList(
                session,
              ),
        ),
      },
    );
    connectors['roles'] = _is.EndpointConnector(
      name: 'roles',
      endpoint: endpoints['roles']!,
      methodConnectors: {
        'list': _is.MethodConnector(
          name: 'list',
          params: {},
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['roles'] as _inhwd6cx.RolesEndpoint).list(session),
        ),
      },
    );
  }
}
