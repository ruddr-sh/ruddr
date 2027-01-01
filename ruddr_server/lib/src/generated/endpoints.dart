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
import 'package:ruddr_cloud_client/src/protocol/machines/site_link_page.dart'
    as _ijnyggib;
import 'package:ruddr_cloud_client/src/protocol/plans/machine_plan_cycle.dart'
    as _iywzmq32;
import 'package:ruddr_cloud_client/src/protocol/plans/machine_plan_name.dart'
    as _isb09lma;
import 'package:ruddr_server/src/generated/agents/agent_kind.dart' as _iz9qp2ye;
import 'package:ruddr_server/src/generated/agents/launch_request.dart'
    as _iu2qilf2;
import 'package:ruddr_server/src/generated/agents/message_chip.dart'
    as _ihhibz0x;
import 'package:ruddr_server/src/generated/agents/next_agent.dart' as _inzw1516;
import 'package:ruddr_server/src/generated/agents/terminal_view.dart'
    as _ibwqvhse;
import 'package:ruddr_server/src/generated/calls/app_place.dart' as _it3ac9iu;
import 'package:ruddr_server/src/generated/calls/call_type.dart' as _i88kr0rk;
import 'package:ruddr_server/src/generated/calls/device_platform.dart'
    as _i1330vsi;
import 'package:ruddr_server/src/generated/chats/chat_image.dart' as _iq5rt0mt;
import 'package:ruddr_server/src/generated/chats/draft_image.dart' as _iqihcwyl;
import 'package:ruddr_server/src/generated/chats/draft_place.dart' as _i7b1k3mo;
import 'package:ruddr_server/src/generated/chats/draft_write.dart' as _iu6obcrp;
import 'package:ruddr_server/src/generated/chats/model/chat_view.dart'
    as _i1qw39bd;
import 'package:ruddr_server/src/generated/chats/model/held_chat.dart'
    as _iodsdy6r;
import 'package:ruddr_server/src/generated/chats/new_chat_draft.dart'
    as _i6b8v68g;
import 'package:ruddr_server/src/generated/decisions/decision_kind.dart'
    as _ig9qb99z;
import 'package:ruddr_server/src/generated/feedback/answered_wrong.dart'
    as _ig2bro0f;
import 'package:ruddr_server/src/generated/files/files_noted.dart' as _i0x9932r;
import 'package:ruddr_server/src/generated/files/named_text.dart' as _i48h6zuz;
import 'package:ruddr_server/src/generated/future_calls.dart' as _islq0jtz;
import 'package:ruddr_server/src/generated/github/issue_tab.dart' as _isciew2a;
import 'package:ruddr_server/src/generated/github/pull_request_act.dart'
    as _idg5z4wg;
import 'package:ruddr_server/src/generated/github/pull_request_place.dart'
    as _ie9k74ep;
import 'package:ruddr_server/src/generated/machine/awake_held.dart'
    as _i552e70f;
import 'package:ruddr_server/src/generated/machine/awake_pick.dart'
    as _ibq8hf8r;
import 'package:ruddr_server/src/generated/machine/subscription_plan.dart'
    as _ifbwupbm;
import 'package:ruddr_server/src/generated/pages/markdown_change.dart'
    as _i5yo7ogr;
import 'package:ruddr_server/src/generated/pages/page_notes.dart' as _if0v2oxw;
import 'package:ruddr_server/src/generated/pages/pages_style.dart' as _izv4c110;
import 'package:ruddr_server/src/generated/projects/note_place.dart'
    as _ivib2mdu;
import 'package:ruddr_server/src/generated/projects/note_view.dart'
    as _i0g739lz;
import 'package:ruddr_server/src/generated/reviews/review_box.dart'
    as _irs2zuic;
import 'package:ruddr_server/src/generated/reviews/review_side.dart'
    as _ikbun945;
import 'package:ruddr_server/src/generated/reviews/review_verdict.dart'
    as _i2j9tn10;
import 'package:ruddr_server/src/generated/roles/role_template.dart'
    as _ihfn8etx;
import 'package:ruddr_server/src/generated/roles/team_template.dart'
    as _izi3j5yl;
import 'package:ruddr_server/src/generated/roles/template_place.dart'
    as _ivikbtwv;
import 'package:ruddr_server/src/generated/state/state_item_kind.dart'
    as _imc3iblo;
import 'package:ruddr_server/src/generated/threads/quoted_words.dart'
    as _i4vdkbz7;
import 'package:ruddr_server/src/generated/timing/scroll_stretch.dart'
    as _it5512g9;
import 'package:serverpod/serverpod.dart' as _is;
import '../account/account_endpoint.dart' as _it9bm8zx;
import '../agents/agents_endpoint.dart' as _i8yc5wb0;
import '../agents/hooks_endpoint.dart' as _iz35j3qa;
import '../approvals/approvals_endpoint.dart' as _is1nt0q3;
import '../calls/calls_endpoint.dart' as _iqvni65q;
import '../calls/devices_endpoint.dart' as _inkksyx2;
import '../changes/changes_endpoint.dart' as _izd73mre;
import '../chats/chat_endpoint.dart' as _islzekqx;
import '../chats/chats_endpoint.dart' as _itdgmvvj;
import '../chats/drafts_endpoint.dart' as _i4z5zdgx;
import '../chats/pictures_endpoint.dart' as _i78s0548;
import '../decisions/decisions_endpoint.dart' as _inug42qn;
import '../feedback/feedback_endpoint.dart' as _i3n4p88h;
import '../feedback/reported_answers_endpoint.dart' as _i8unk7c2;
import '../files/files_endpoint.dart' as _idx8vriz;
import '../github/issues_endpoint.dart' as _imtvp2gm;
import '../github/pull_requests_endpoint.dart' as _i9r9dxb6;
import '../github/unposted_endpoint.dart' as _ikbjmeez;
import '../machine/machine_endpoint.dart' as _ir192hjv;
import '../machine/ruddr_endpoint.dart' as _io2crpkn;
import '../pages/pages_endpoint.dart' as _i9w6z8f8;
import '../pairing/pairing_endpoint.dart' as _iku2870h;
import '../projects/notes_endpoint.dart' as _ihmy47b3;
import '../projects/projects_endpoint.dart' as _ip2j6v1h;
import '../reviews/reviews_endpoint.dart' as _iiv23w4j;
import '../roles/roles_endpoint.dart' as _inhwd6cx;
import '../routines/routines_endpoint.dart' as _ityg3r93;
import '../rows/rows_endpoint.dart' as _ir9tvt00;
import '../star/star_endpoint.dart' as _ixi9ht1r;
import '../state/state_endpoint.dart' as _i13fkwog;
import '../team/team_endpoint.dart' as _i0haph79;
import '../terminals/terminals_endpoint.dart' as _i3zsjxqv;
import '../threads/threads_endpoint.dart' as _ic7a5ntr;
import '../units/units_endpoint.dart' as _idwbktqj;
import '../units/wakes_endpoint.dart' as _idkdk07p;
export 'future_calls.dart' show ServerpodFutureCallsGetter;

class Endpoints extends _is.EndpointDispatch {
  @override
  void initializeEndpoints(_is.Server server) {
    initializeOwnEndpoints(server);
  }

  @override
  void initializeOwnEndpoints(_is.Server server) {
    var endpoints = <String, _is.Endpoint>{
      'account': _it9bm8zx.AccountEndpoint()
        ..initialize(
          server,
          'account',
          null,
        ),
      'agents': _i8yc5wb0.AgentsEndpoint()
        ..initialize(
          server,
          'agents',
          null,
        ),
      'hooks': _iz35j3qa.HooksEndpoint()
        ..initialize(
          server,
          'hooks',
          null,
        ),
      'approvals': _is1nt0q3.ApprovalsEndpoint()
        ..initialize(
          server,
          'approvals',
          null,
        ),
      'calls': _iqvni65q.CallsEndpoint()
        ..initialize(
          server,
          'calls',
          null,
        ),
      'devices': _inkksyx2.DevicesEndpoint()
        ..initialize(
          server,
          'devices',
          null,
        ),
      'changes': _izd73mre.ChangesEndpoint()
        ..initialize(
          server,
          'changes',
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
      'drafts': _i4z5zdgx.DraftsEndpoint()
        ..initialize(
          server,
          'drafts',
          null,
        ),
      'pictures': _i78s0548.PicturesEndpoint()
        ..initialize(
          server,
          'pictures',
          null,
        ),
      'decisions': _inug42qn.DecisionsEndpoint()
        ..initialize(
          server,
          'decisions',
          null,
        ),
      'feedback': _i3n4p88h.FeedbackEndpoint()
        ..initialize(
          server,
          'feedback',
          null,
        ),
      'reportedAnswers': _i8unk7c2.ReportedAnswersEndpoint()
        ..initialize(
          server,
          'reportedAnswers',
          null,
        ),
      'files': _idx8vriz.FilesEndpoint()
        ..initialize(
          server,
          'files',
          null,
        ),
      'issues': _imtvp2gm.IssuesEndpoint()
        ..initialize(
          server,
          'issues',
          null,
        ),
      'pullRequests': _i9r9dxb6.PullRequestsEndpoint()
        ..initialize(
          server,
          'pullRequests',
          null,
        ),
      'unposted': _ikbjmeez.UnpostedEndpoint()
        ..initialize(
          server,
          'unposted',
          null,
        ),
      'machine': _ir192hjv.MachineEndpoint()
        ..initialize(
          server,
          'machine',
          null,
        ),
      'ruddr': _io2crpkn.RuddrEndpoint()
        ..initialize(
          server,
          'ruddr',
          null,
        ),
      'pages': _i9w6z8f8.PagesEndpoint()
        ..initialize(
          server,
          'pages',
          null,
        ),
      'pairing': _iku2870h.PairingEndpoint()
        ..initialize(
          server,
          'pairing',
          null,
        ),
      'notes': _ihmy47b3.NotesEndpoint()
        ..initialize(
          server,
          'notes',
          null,
        ),
      'projects': _ip2j6v1h.ProjectsEndpoint()
        ..initialize(
          server,
          'projects',
          null,
        ),
      'reviews': _iiv23w4j.ReviewsEndpoint()
        ..initialize(
          server,
          'reviews',
          null,
        ),
      'roles': _inhwd6cx.RolesEndpoint()
        ..initialize(
          server,
          'roles',
          null,
        ),
      'routines': _ityg3r93.RoutinesEndpoint()
        ..initialize(
          server,
          'routines',
          null,
        ),
      'rows': _ir9tvt00.RowsEndpoint()
        ..initialize(
          server,
          'rows',
          null,
        ),
      'star': _ixi9ht1r.StarEndpoint()
        ..initialize(
          server,
          'star',
          null,
        ),
      'state': _i13fkwog.StateEndpoint()
        ..initialize(
          server,
          'state',
          null,
        ),
      'team': _i0haph79.TeamEndpoint()
        ..initialize(
          server,
          'team',
          null,
        ),
      'terminals': _i3zsjxqv.TerminalsEndpoint()
        ..initialize(
          server,
          'terminals',
          null,
        ),
      'threads': _ic7a5ntr.ThreadsEndpoint()
        ..initialize(
          server,
          'threads',
          null,
        ),
      'units': _idwbktqj.UnitsEndpoint()
        ..initialize(
          server,
          'units',
          null,
        ),
      'wakes': _idkdk07p.WakesEndpoint()
        ..initialize(
          server,
          'wakes',
          null,
        ),
    };
    connectors['account'] = _is.EndpointConnector(
      name: 'account',
      endpoint: endpoints['account']!,
      methodConnectors: {
        'signIn': _is.MethodConnector(
          name: 'signIn',
          params: {
            'plan': _is.ParameterDescription(
              name: 'plan',
              type: _is.getType<_isb09lma.MachinePlanName?>(),
              nullable: true,
            ),
            'cycle': _is.ParameterDescription(
              name: 'cycle',
              type: _is.getType<_iywzmq32.MachinePlanCycle?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['account'] as _it9bm8zx.AccountEndpoint).signIn(
                    session,
                    plan: params['plan'],
                    cycle: params['cycle'],
                  ),
        ),
        'cancelSignIn': _is.MethodConnector(
          name: 'cancelSignIn',
          params: {},
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['account'] as _it9bm8zx.AccountEndpoint)
                  .cancelSignIn(session),
        ),
        'signOut': _is.MethodConnector(
          name: 'signOut',
          params: {},
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['account'] as _it9bm8zx.AccountEndpoint)
                  .signOut(session),
        ),
        'readPlan': _is.MethodConnector(
          name: 'readPlan',
          params: {
            'atFront': _is.ParameterDescription(
              name: 'atFront',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['account'] as _it9bm8zx.AccountEndpoint).readPlan(
                    session,
                    atFront: params['atFront'],
                  ),
        ),
        'price': _is.MethodConnector(
          name: 'price',
          params: {},
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['account'] as _it9bm8zx.AccountEndpoint)
                  .price(session),
        ),
        'siteLink': _is.MethodConnector(
          name: 'siteLink',
          params: {
            'page': _is.ParameterDescription(
              name: 'page',
              type: _is.getType<_ijnyggib.SiteLinkPage>(),
              nullable: false,
            ),
            'plan': _is.ParameterDescription(
              name: 'plan',
              type: _is.getType<_isb09lma.MachinePlanName?>(),
              nullable: true,
            ),
            'cycle': _is.ParameterDescription(
              name: 'cycle',
              type: _is.getType<_iywzmq32.MachinePlanCycle?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['account'] as _it9bm8zx.AccountEndpoint).siteLink(
                    session,
                    params['page'],
                    plan: params['plan'],
                    cycle: params['cycle'],
                  ),
        ),
        'watch': _is.MethodStreamConnector(
          name: 'watch',
          params: {},
          streamParams: {},
          returnType: _is.MethodStreamReturnType.streamType,
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
                Map<String, Stream> streamParams,
              ) => (endpoints['account'] as _it9bm8zx.AccountEndpoint).watch(
                session,
              ),
        ),
      },
    );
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
            'sendId': _is.ParameterDescription(
              name: 'sendId',
              type: _is.getType<String?>(),
              nullable: true,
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
                    sendId: params['sendId'],
                  ),
        ),
        'descriptors': _is.MethodConnector(
          name: 'descriptors',
          params: {},
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['agents'] as _i8yc5wb0.AgentsEndpoint)
                  .descriptors(session),
        ),
        'bringInFound': _is.MethodConnector(
          name: 'bringInFound',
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
              ) async => (endpoints['agents'] as _i8yc5wb0.AgentsEndpoint)
                  .bringInFound(
                    session,
                    params['request'],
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
        'pullQueue': _is.MethodConnector(
          name: 'pullQueue',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['agents'] as _i8yc5wb0.AgentsEndpoint).pullQueue(
                    session,
                    params['chatId'],
                  ),
        ),
        'pullQueueOf': _is.MethodConnector(
          name: 'pullQueueOf',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'threadId': _is.ParameterDescription(
              name: 'threadId',
              type: _is.getType<int?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['agents'] as _i8yc5wb0.AgentsEndpoint).pullQueueOf(
                    session,
                    params['chatId'],
                    threadId: params['threadId'],
                  ),
        ),
        'pause': _is.MethodConnector(
          name: 'pause',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'now': _is.ParameterDescription(
              name: 'now',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['agents'] as _i8yc5wb0.AgentsEndpoint).pause(
                    session,
                    params['chatId'],
                    now: params['now'],
                  ),
        ),
        'resume': _is.MethodConnector(
          name: 'resume',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['agents'] as _i8yc5wb0.AgentsEndpoint).resume(
                    session,
                    params['chatId'],
                  ),
        ),
        'startFresh': _is.MethodConnector(
          name: 'startFresh',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['agents'] as _i8yc5wb0.AgentsEndpoint).startFresh(
                    session,
                    params['chatId'],
                  ),
        ),
        'undoFresh': _is.MethodConnector(
          name: 'undoFresh',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['agents'] as _i8yc5wb0.AgentsEndpoint).undoFresh(
                    session,
                    params['chatId'],
                  ),
        ),
        'archive': _is.MethodConnector(
          name: 'archive',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['agents'] as _i8yc5wb0.AgentsEndpoint).archive(
                    session,
                    params['chatId'],
                  ),
        ),
        'reopen': _is.MethodConnector(
          name: 'reopen',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['agents'] as _i8yc5wb0.AgentsEndpoint).reopen(
                    session,
                    params['chatId'],
                  ),
        ),
        'startTeam': _is.MethodConnector(
          name: 'startTeam',
          params: {
            'cwd': _is.ParameterDescription(
              name: 'cwd',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'template': _is.ParameterDescription(
              name: 'template',
              type: _is.getType<_izi3j5yl.TeamTemplate>(),
              nullable: false,
            ),
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['agents'] as _i8yc5wb0.AgentsEndpoint).startTeam(
                    session,
                    params['cwd'],
                    params['template'],
                    name: params['name'],
                  ),
        ),
        'pauseAll': _is.MethodConnector(
          name: 'pauseAll',
          params: {
            'now': _is.ParameterDescription(
              name: 'now',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
            'compactFirst': _is.ParameterDescription(
              name: 'compactFirst',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['agents'] as _i8yc5wb0.AgentsEndpoint).pauseAll(
                    session,
                    now: params['now'],
                    compactFirst: params['compactFirst'],
                  ),
        ),
        'setResumesAfterRestart': _is.MethodConnector(
          name: 'setResumesAfterRestart',
          params: {
            'on': _is.ParameterDescription(
              name: 'on',
              type: _is.getType<bool>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['agents'] as _i8yc5wb0.AgentsEndpoint)
                  .setResumesAfterRestart(
                    session,
                    params['on'],
                  ),
        ),
        'resumeAll': _is.MethodConnector(
          name: 'resumeAll',
          params: {},
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['agents'] as _i8yc5wb0.AgentsEndpoint)
                  .resumeAll(session),
        ),
        'resumeInterrupted': _is.MethodConnector(
          name: 'resumeInterrupted',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['agents'] as _i8yc5wb0.AgentsEndpoint)
                  .resumeInterrupted(
                    session,
                    params['chatId'],
                  ),
        ),
        'resumeAllInterrupted': _is.MethodConnector(
          name: 'resumeAllInterrupted',
          params: {},
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['agents'] as _i8yc5wb0.AgentsEndpoint)
                  .resumeAllInterrupted(session),
        ),
        'updateAll': _is.MethodConnector(
          name: 'updateAll',
          params: {},
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['agents'] as _i8yc5wb0.AgentsEndpoint)
                  .updateAll(session),
        ),
        'models': _is.MethodConnector(
          name: 'models',
          params: {},
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['agents'] as _i8yc5wb0.AgentsEndpoint)
                  .models(session),
        ),
        'pick': _is.MethodConnector(
          name: 'pick',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'model': _is.ParameterDescription(
              name: 'model',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'effort': _is.ParameterDescription(
              name: 'effort',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['agents'] as _i8yc5wb0.AgentsEndpoint).pick(
                session,
                params['chatId'],
                params['model'],
                params['effort'],
              ),
        ),
        'pickAgent': _is.MethodConnector(
          name: 'pickAgent',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'next': _is.ParameterDescription(
              name: 'next',
              type: _is.getType<_inzw1516.NextAgent>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['agents'] as _i8yc5wb0.AgentsEndpoint).pickAgent(
                    session,
                    params['chatId'],
                    params['next'],
                  ),
        ),
        'pickSubscription': _is.MethodConnector(
          name: 'pickSubscription',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'subscriptionId': _is.ParameterDescription(
              name: 'subscriptionId',
              type: _is.getType<int?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['agents'] as _i8yc5wb0.AgentsEndpoint)
                  .pickSubscription(
                    session,
                    params['chatId'],
                    params['subscriptionId'],
                  ),
        ),
        'pinSubscription': _is.MethodConnector(
          name: 'pinSubscription',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'pinned': _is.ParameterDescription(
              name: 'pinned',
              type: _is.getType<bool>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['agents'] as _i8yc5wb0.AgentsEndpoint)
                  .pinSubscription(
                    session,
                    params['chatId'],
                    params['pinned'],
                  ),
        ),
        'sendToChat': _is.MethodConnector(
          name: 'sendToChat',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'text': _is.ParameterDescription(
              name: 'text',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'images': _is.ParameterDescription(
              name: 'images',
              type: _is.getType<List<_iq5rt0mt.ChatImage>?>(),
              nullable: true,
            ),
            'keepsDraft': _is.ParameterDescription(
              name: 'keepsDraft',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
            'chips': _is.ParameterDescription(
              name: 'chips',
              type: _is.getType<List<_ihhibz0x.MessageChip>?>(),
              nullable: true,
            ),
            'sendId': _is.ParameterDescription(
              name: 'sendId',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'stopsLoop': _is.ParameterDescription(
              name: 'stopsLoop',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['agents'] as _i8yc5wb0.AgentsEndpoint).sendToChat(
                    session,
                    params['chatId'],
                    params['text'],
                    images: params['images'],
                    keepsDraft: params['keepsDraft'],
                    chips: params['chips'],
                    sendId: params['sendId'],
                    stopsLoop: params['stopsLoop'],
                  ),
        ),
        'sendFate': _is.MethodConnector(
          name: 'sendFate',
          params: {
            'sendId': _is.ParameterDescription(
              name: 'sendId',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['agents'] as _i8yc5wb0.AgentsEndpoint).sendFate(
                    session,
                    params['sendId'],
                  ),
        ),
        'cancel': _is.MethodConnector(
          name: 'cancel',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'messageId': _is.ParameterDescription(
              name: 'messageId',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['agents'] as _i8yc5wb0.AgentsEndpoint).cancel(
                    session,
                    params['chatId'],
                    params['messageId'],
                  ),
        ),
        'sendAgain': _is.MethodConnector(
          name: 'sendAgain',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'messageId': _is.ParameterDescription(
              name: 'messageId',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['agents'] as _i8yc5wb0.AgentsEndpoint).sendAgain(
                    session,
                    params['chatId'],
                    params['messageId'],
                  ),
        ),
        'watchFound': _is.MethodStreamConnector(
          name: 'watchFound',
          params: {},
          streamParams: {},
          returnType: _is.MethodStreamReturnType.streamType,
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
                Map<String, Stream> streamParams,
              ) => (endpoints['agents'] as _i8yc5wb0.AgentsEndpoint).watchFound(
                session,
              ),
        ),
        'watchShortcuts': _is.MethodStreamConnector(
          name: 'watchShortcuts',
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
              ) => (endpoints['agents'] as _i8yc5wb0.AgentsEndpoint)
                  .watchShortcuts(
                    session,
                    params['chatId'],
                  ),
        ),
        'watchShortcutsFor': _is.MethodStreamConnector(
          name: 'watchShortcutsFor',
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
            'role': _is.ParameterDescription(
              name: 'role',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int?>(),
              nullable: true,
            ),
          },
          streamParams: {},
          returnType: _is.MethodStreamReturnType.streamType,
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
                Map<String, Stream> streamParams,
              ) => (endpoints['agents'] as _i8yc5wb0.AgentsEndpoint)
                  .watchShortcutsFor(
                    session,
                    params['kind'],
                    params['folder'],
                    role: params['role'],
                    projectId: params['projectId'],
                  ),
        ),
        'sizedTerminal': _is.MethodStreamConnector(
          name: 'sizedTerminal',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          streamParams: {
            'view': _is.StreamParameterDescription<_ibwqvhse.TerminalView>(
              name: 'view',
              nullable: false,
            ),
          },
          returnType: _is.MethodStreamReturnType.streamType,
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
                Map<String, Stream> streamParams,
              ) => (endpoints['agents'] as _i8yc5wb0.AgentsEndpoint)
                  .sizedTerminal(
                    session,
                    params['chatId'],
                    streamParams['view']!.cast<_ibwqvhse.TerminalView>(),
                  ),
        ),
        'watchPauseAll': _is.MethodStreamConnector(
          name: 'watchPauseAll',
          params: {},
          streamParams: {},
          returnType: _is.MethodStreamReturnType.streamType,
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
                Map<String, Stream> streamParams,
              ) => (endpoints['agents'] as _i8yc5wb0.AgentsEndpoint)
                  .watchPauseAll(session),
        ),
      },
    );
    connectors['hooks'] = _is.EndpointConnector(
      name: 'hooks',
      endpoint: endpoints['hooks']!,
      methodConnectors: {
        'statusLine': _is.MethodConnector(
          name: 'statusLine',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'terminal': _is.ParameterDescription(
              name: 'terminal',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'input': _is.ParameterDescription(
              name: 'input',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['hooks'] as _iz35j3qa.HooksEndpoint).statusLine(
                    session,
                    params['token'],
                    params['terminal'],
                    params['input'],
                  ),
        ),
        'stop': _is.MethodConnector(
          name: 'stop',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'input': _is.ParameterDescription(
              name: 'input',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['hooks'] as _iz35j3qa.HooksEndpoint).stop(
                session,
                params['token'],
                params['input'],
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
    connectors['calls'] = _is.EndpointConnector(
      name: 'calls',
      endpoint: endpoints['calls']!,
      methodConnectors: {
        'read': _is.MethodConnector(
          name: 'read',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'type': _is.ParameterDescription(
              name: 'type',
              type: _is.getType<_i88kr0rk.CallType>(),
              nullable: false,
            ),
            'decisionId': _is.ParameterDescription(
              name: 'decisionId',
              type: _is.getType<int?>(),
              nullable: true,
            ),
            'approvalId': _is.ParameterDescription(
              name: 'approvalId',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['calls'] as _iqvni65q.CallsEndpoint).read(
                session,
                params['chatId'],
                params['type'],
                params['decisionId'],
                params['approvalId'],
              ),
        ),
        'watch': _is.MethodStreamConnector(
          name: 'watch',
          params: {},
          streamParams: {
            'place': _is.StreamParameterDescription<_it3ac9iu.AppPlace>(
              name: 'place',
              nullable: false,
            ),
          },
          returnType: _is.MethodStreamReturnType.streamType,
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
                Map<String, Stream> streamParams,
              ) => (endpoints['calls'] as _iqvni65q.CallsEndpoint).watch(
                session,
                streamParams['place']!.cast<_it3ac9iu.AppPlace>(),
              ),
        ),
      },
    );
    connectors['devices'] = _is.EndpointConnector(
      name: 'devices',
      endpoint: endpoints['devices']!,
      methodConnectors: {
        'register': _is.MethodConnector(
          name: 'register',
          params: {
            'platform': _is.ParameterDescription(
              name: 'platform',
              type: _is.getType<_i1330vsi.DevicePlatform>(),
              nullable: false,
            ),
            'fcmToken': _is.ParameterDescription(
              name: 'fcmToken',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'noteKey': _is.ParameterDescription(
              name: 'noteKey',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['devices'] as _inkksyx2.DevicesEndpoint).register(
                    session,
                    params['platform'],
                    params['fcmToken'],
                    noteKey: params['noteKey'],
                  ),
        ),
        'scrolled': _is.MethodConnector(
          name: 'scrolled',
          params: {
            'stretches': _is.ParameterDescription(
              name: 'stretches',
              type: _is.getType<List<_it5512g9.ScrollStretch>>(),
              nullable: false,
            ),
            'version': _is.ParameterDescription(
              name: 'version',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['devices'] as _inkksyx2.DevicesEndpoint).scrolled(
                    session,
                    params['stretches'],
                    version: params['version'],
                  ),
        ),
      },
    );
    connectors['changes'] = _is.EndpointConnector(
      name: 'changes',
      endpoint: endpoints['changes']!,
      methodConnectors: {
        'list': _is.MethodConnector(
          name: 'list',
          params: {
            'held': _is.ParameterDescription(
              name: 'held',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['changes'] as _izd73mre.ChangesEndpoint).list(
                    session,
                    held: params['held'],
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
        'model': _is.MethodConnector(
          name: 'model',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'cards': _is.ParameterDescription(
              name: 'cards',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
            'holdsNone': _is.ParameterDescription(
              name: 'holdsNone',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
            'messagesFirst': _is.ParameterDescription(
              name: 'messagesFirst',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
            'recentUnits': _is.ParameterDescription(
              name: 'recentUnits',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['chat'] as _islzekqx.ChatEndpoint).model(
                session,
                params['chatId'],
                cards: params['cards'],
                holdsNone: params['holdsNone'],
                messagesFirst: params['messagesFirst'],
                recentUnits: params['recentUnits'],
              ),
        ),
        'history': _is.MethodConnector(
          name: 'history',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'before': _is.ParameterDescription(
              name: 'before',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'pieces': _is.ParameterDescription(
              name: 'pieces',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
            'holdsNone': _is.ParameterDescription(
              name: 'holdsNone',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['chat'] as _islzekqx.ChatEndpoint).history(
                session,
                params['chatId'],
                params['before'],
                pieces: params['pieces'],
                holdsNone: params['holdsNone'],
              ),
        ),
        'fill': _is.MethodConnector(
          name: 'fill',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'key': _is.ParameterDescription(
              name: 'key',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'holdsNone': _is.ParameterDescription(
              name: 'holdsNone',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['chat'] as _islzekqx.ChatEndpoint).fill(
                session,
                params['chatId'],
                params['key'],
                holdsNone: params['holdsNone'],
              ),
        ),
        'item': _is.MethodConnector(
          name: 'item',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'wholeAt': _is.ParameterDescription(
              name: 'wholeAt',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['chat'] as _islzekqx.ChatEndpoint).item(
                session,
                params['chatId'],
                params['wholeAt'],
              ),
        ),
        'message': _is.MethodConnector(
          name: 'message',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'itemId': _is.ParameterDescription(
              name: 'itemId',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['chat'] as _islzekqx.ChatEndpoint).message(
                session,
                params['chatId'],
                params['itemId'],
              ),
        ),
        'map': _is.MethodConnector(
          name: 'map',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['chat'] as _islzekqx.ChatEndpoint).map(
                session,
                params['chatId'],
              ),
        ),
        'links': _is.MethodConnector(
          name: 'links',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['chat'] as _islzekqx.ChatEndpoint).links(
                session,
                params['chatId'],
              ),
        ),
        'artifactPicture': _is.MethodConnector(
          name: 'artifactPicture',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'url': _is.ParameterDescription(
              name: 'url',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'dark': _is.ParameterDescription(
              name: 'dark',
              type: _is.getType<bool>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['chat'] as _islzekqx.ChatEndpoint).artifactPicture(
                    session,
                    params['chatId'],
                    params['url'],
                    params['dark'],
                  ),
        ),
        'removeLink': _is.MethodConnector(
          name: 'removeLink',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'url': _is.ParameterDescription(
              name: 'url',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['chat'] as _islzekqx.ChatEndpoint).removeLink(
                    session,
                    params['chatId'],
                    params['url'],
                  ),
        ),
        'unlink': _is.MethodConnector(
          name: 'unlink',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'repository': _is.ParameterDescription(
              name: 'repository',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'number': _is.ParameterDescription(
              name: 'number',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['chat'] as _islzekqx.ChatEndpoint).unlink(
                session,
                params['chatId'],
                params['repository'],
                params['number'],
              ),
        ),
        'subagentPage': _is.MethodConnector(
          name: 'subagentPage',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'id': _is.ParameterDescription(
              name: 'id',
              type: _is.getType<String>(),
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
              ) async =>
                  (endpoints['chat'] as _islzekqx.ChatEndpoint).subagentPage(
                    session,
                    params['chatId'],
                    params['id'],
                    before: params['before'],
                  ),
        ),
        'setDraft': _is.MethodConnector(
          name: 'setDraft',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'text': _is.ParameterDescription(
              name: 'text',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'images': _is.ParameterDescription(
              name: 'images',
              type: _is.getType<List<_iqihcwyl.DraftImage>?>(),
              nullable: true,
            ),
            'chips': _is.ParameterDescription(
              name: 'chips',
              type: _is.getType<List<_ihhibz0x.MessageChip>?>(),
              nullable: true,
            ),
            'extra': _is.ParameterDescription(
              name: 'extra',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'typedAgo': _is.ParameterDescription(
              name: 'typedAgo',
              type: _is.getType<Duration?>(),
              nullable: true,
            ),
            'typedOver': _is.ParameterDescription(
              name: 'typedOver',
              type: _is.getType<int?>(),
              nullable: true,
            ),
            'write': _is.ParameterDescription(
              name: 'write',
              type: _is.getType<_iu6obcrp.DraftWrite?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['chat'] as _islzekqx.ChatEndpoint).setDraft(
                session,
                params['chatId'],
                params['text'],
                images: params['images'],
                chips: params['chips'],
                extra: params['extra'],
                typedAgo: params['typedAgo'],
                typedOver: params['typedOver'],
                write: params['write'],
              ),
        ),
        'stage': _is.MethodConnector(
          name: 'stage',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'text': _is.ParameterDescription(
              name: 'text',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'images': _is.ParameterDescription(
              name: 'images',
              type: _is.getType<List<_iqihcwyl.DraftImage>?>(),
              nullable: true,
            ),
            'chips': _is.ParameterDescription(
              name: 'chips',
              type: _is.getType<List<_ihhibz0x.MessageChip>?>(),
              nullable: true,
            ),
            'extra': _is.ParameterDescription(
              name: 'extra',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'sendId': _is.ParameterDescription(
              name: 'sendId',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['chat'] as _islzekqx.ChatEndpoint).stage(
                session,
                params['chatId'],
                params['text'],
                images: params['images'],
                chips: params['chips'],
                extra: params['extra'],
                sendId: params['sendId'],
              ),
        ),
        'bringBack': _is.MethodConnector(
          name: 'bringBack',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'stagedId': _is.ParameterDescription(
              name: 'stagedId',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['chat'] as _islzekqx.ChatEndpoint).bringBack(
                    session,
                    params['chatId'],
                    params['stagedId'],
                  ),
        ),
        'discardStaged': _is.MethodConnector(
          name: 'discardStaged',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'stagedId': _is.ParameterDescription(
              name: 'stagedId',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['chat'] as _islzekqx.ChatEndpoint).discardStaged(
                    session,
                    params['chatId'],
                    params['stagedId'],
                  ),
        ),
        'image': _is.MethodConnector(
          name: 'image',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'imageId': _is.ParameterDescription(
              name: 'imageId',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['chat'] as _islzekqx.ChatEndpoint).image(
                session,
                params['chatId'],
                params['imageId'],
              ),
        ),
        'watchOn': _is.MethodStreamConnector(
          name: 'watchOn',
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
              ) => (endpoints['chat'] as _islzekqx.ChatEndpoint).watchOn(
                session,
                params['chatId'],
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
        'watchSubagents': _is.MethodStreamConnector(
          name: 'watchSubagents',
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
              ) => (endpoints['chat'] as _islzekqx.ChatEndpoint).watchSubagents(
                session,
                params['chatId'],
              ),
        ),
        'watchSubagent': _is.MethodStreamConnector(
          name: 'watchSubagent',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'id': _is.ParameterDescription(
              name: 'id',
              type: _is.getType<String>(),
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
              ) => (endpoints['chat'] as _islzekqx.ChatEndpoint).watchSubagent(
                session,
                params['chatId'],
                params['id'],
              ),
        ),
        'findSubagent': _is.MethodStreamConnector(
          name: 'findSubagent',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'id': _is.ParameterDescription(
              name: 'id',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'words': _is.ParameterDescription(
              name: 'words',
              type: _is.getType<String>(),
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
              ) => (endpoints['chat'] as _islzekqx.ChatEndpoint).findSubagent(
                session,
                params['chatId'],
                params['id'],
                params['words'],
              ),
        ),
        'watchCommand': _is.MethodStreamConnector(
          name: 'watchCommand',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'id': _is.ParameterDescription(
              name: 'id',
              type: _is.getType<String>(),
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
              ) => (endpoints['chat'] as _islzekqx.ChatEndpoint).watchCommand(
                session,
                params['chatId'],
                params['id'],
              ),
        ),
        'find': _is.MethodStreamConnector(
          name: 'find',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'words': _is.ParameterDescription(
              name: 'words',
              type: _is.getType<String>(),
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
              ) => (endpoints['chat'] as _islzekqx.ChatEndpoint).find(
                session,
                params['chatId'],
                params['words'],
              ),
        ),
      },
    );
    connectors['chats'] = _is.EndpointConnector(
      name: 'chats',
      endpoint: endpoints['chats']!,
      methodConnectors: {
        'rename': _is.MethodConnector(
          name: 'rename',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['chats'] as _itdgmvvj.ChatsEndpoint).rename(
                session,
                params['chatId'],
                params['name'],
              ),
        ),
        'setRole': _is.MethodConnector(
          name: 'setRole',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'role': _is.ParameterDescription(
              name: 'role',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['chats'] as _itdgmvvj.ChatsEndpoint).setRole(
                    session,
                    params['chatId'],
                    params['role'],
                  ),
        ),
        'delete': _is.MethodConnector(
          name: 'delete',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['chats'] as _itdgmvvj.ChatsEndpoint).delete(
                session,
                params['chatId'],
              ),
        ),
        'seen': _is.MethodConnector(
          name: 'seen',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'shows': _is.ParameterDescription(
              name: 'shows',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
            'upTo': _is.ParameterDescription(
              name: 'upTo',
              type: _is.getType<DateTime?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['chats'] as _itdgmvvj.ChatsEndpoint).seen(
                session,
                params['chatId'],
                shows: params['shows'],
                upTo: params['upTo'],
              ),
        ),
        'compact': _is.MethodConnector(
          name: 'compact',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['chats'] as _itdgmvvj.ChatsEndpoint).compact(
                    session,
                    params['chatId'],
                  ),
        ),
        'setAutoCompact': _is.MethodConnector(
          name: 'setAutoCompact',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'on': _is.ParameterDescription(
              name: 'on',
              type: _is.getType<bool>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['chats'] as _itdgmvvj.ChatsEndpoint)
                  .setAutoCompact(
                    session,
                    params['chatId'],
                    params['on'],
                  ),
        ),
        'renameByAgent': _is.MethodConnector(
          name: 'renameByAgent',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'chat': _is.ParameterDescription(
              name: 'chat',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['chats'] as _itdgmvvj.ChatsEndpoint).renameByAgent(
                    session,
                    params['token'],
                    params['chat'],
                    params['name'],
                  ),
        ),
        'archiveByAgent': _is.MethodConnector(
          name: 'archiveByAgent',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'chat': _is.ParameterDescription(
              name: 'chat',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['chats'] as _itdgmvvj.ChatsEndpoint)
                  .archiveByAgent(
                    session,
                    params['token'],
                    params['chat'],
                  ),
        ),
        'deleteByAgent': _is.MethodConnector(
          name: 'deleteByAgent',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'chat': _is.ParameterDescription(
              name: 'chat',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['chats'] as _itdgmvvj.ChatsEndpoint).deleteByAgent(
                    session,
                    params['token'],
                    params['chat'],
                  ),
        ),
        'listByAgent': _is.MethodConnector(
          name: 'listByAgent',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['chats'] as _itdgmvvj.ChatsEndpoint).listByAgent(
                    session,
                    params['token'],
                  ),
        ),
        'watchList': _is.MethodStreamConnector(
          name: 'watchList',
          params: {
            'agents': _is.ParameterDescription(
              name: 'agents',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
          },
          streamParams: {},
          returnType: _is.MethodStreamReturnType.streamType,
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
                Map<String, Stream> streamParams,
              ) => (endpoints['chats'] as _itdgmvvj.ChatsEndpoint).watchList(
                session,
                agents: params['agents'],
              ),
        ),
        'watchModels': _is.MethodStreamConnector(
          name: 'watchModels',
          params: {
            'view': _is.ParameterDescription(
              name: 'view',
              type: _is.getType<_i1qw39bd.ChatView?>(),
              nullable: true,
            ),
            'cards': _is.ParameterDescription(
              name: 'cards',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
            'holdsNone': _is.ParameterDescription(
              name: 'holdsNone',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
            'holds': _is.ParameterDescription(
              name: 'holds',
              type: _is.getType<List<_iodsdy6r.HeldChat>?>(),
              nullable: true,
            ),
            'recentUnits': _is.ParameterDescription(
              name: 'recentUnits',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
            'shows': _is.ParameterDescription(
              name: 'shows',
              type: _is.getType<int?>(),
              nullable: true,
            ),
          },
          streamParams: {},
          returnType: _is.MethodStreamReturnType.streamType,
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
                Map<String, Stream> streamParams,
              ) => (endpoints['chats'] as _itdgmvvj.ChatsEndpoint).watchModels(
                session,
                params['view'],
                cards: params['cards'],
                holdsNone: params['holdsNone'],
                holds: params['holds'],
                recentUnits: params['recentUnits'],
                shows: params['shows'],
              ),
        ),
        'findSaid': _is.MethodStreamConnector(
          name: 'findSaid',
          params: {
            'words': _is.ParameterDescription(
              name: 'words',
              type: _is.getType<String>(),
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
              ) => (endpoints['chats'] as _itdgmvvj.ChatsEndpoint).findSaid(
                session,
                params['words'],
              ),
        ),
      },
    );
    connectors['drafts'] = _is.EndpointConnector(
      name: 'drafts',
      endpoint: endpoints['drafts']!,
      methodConnectors: {
        'set': _is.MethodConnector(
          name: 'set',
          params: {
            'place': _is.ParameterDescription(
              name: 'place',
              type: _is.getType<_i7b1k3mo.DraftPlace>(),
              nullable: false,
            ),
            'text': _is.ParameterDescription(
              name: 'text',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'images': _is.ParameterDescription(
              name: 'images',
              type: _is.getType<List<_iqihcwyl.DraftImage>?>(),
              nullable: true,
            ),
            'chips': _is.ParameterDescription(
              name: 'chips',
              type: _is.getType<List<_ihhibz0x.MessageChip>?>(),
              nullable: true,
            ),
            'title': _is.ParameterDescription(
              name: 'title',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'newChat': _is.ParameterDescription(
              name: 'newChat',
              type: _is.getType<_i6b8v68g.NewChatDraft?>(),
              nullable: true,
            ),
            'extra': _is.ParameterDescription(
              name: 'extra',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'typedAgo': _is.ParameterDescription(
              name: 'typedAgo',
              type: _is.getType<Duration?>(),
              nullable: true,
            ),
            'typedOver': _is.ParameterDescription(
              name: 'typedOver',
              type: _is.getType<int?>(),
              nullable: true,
            ),
            'write': _is.ParameterDescription(
              name: 'write',
              type: _is.getType<_iu6obcrp.DraftWrite?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['drafts'] as _i4z5zdgx.DraftsEndpoint).set(
                session,
                params['place'],
                params['text'],
                images: params['images'],
                chips: params['chips'],
                title: params['title'],
                newChat: params['newChat'],
                extra: params['extra'],
                typedAgo: params['typedAgo'],
                typedOver: params['typedOver'],
                write: params['write'],
              ),
        ),
        'putUp': _is.MethodConnector(
          name: 'putUp',
          params: {
            'image': _is.ParameterDescription(
              name: 'image',
              type: _is.getType<_iq5rt0mt.ChatImage>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['drafts'] as _i4z5zdgx.DraftsEndpoint).putUp(
                    session,
                    params['image'],
                  ),
        ),
        'image': _is.MethodConnector(
          name: 'image',
          params: {
            'id': _is.ParameterDescription(
              name: 'id',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['drafts'] as _i4z5zdgx.DraftsEndpoint).image(
                    session,
                    params['id'],
                  ),
        ),
        'watch': _is.MethodStreamConnector(
          name: 'watch',
          params: {},
          streamParams: {},
          returnType: _is.MethodStreamReturnType.streamType,
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
                Map<String, Stream> streamParams,
              ) => (endpoints['drafts'] as _i4z5zdgx.DraftsEndpoint).watch(
                session,
              ),
        ),
      },
    );
    connectors['pictures'] = _is.EndpointConnector(
      name: 'pictures',
      endpoint: endpoints['pictures']!,
      methodConnectors: {
        'begin': _is.MethodConnector(
          name: 'begin',
          params: {
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'key': _is.ParameterDescription(
              name: 'key',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'size': _is.ParameterDescription(
              name: 'size',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['pictures'] as _i78s0548.PicturesEndpoint).begin(
                    session,
                    params['name'],
                    params['key'],
                    params['size'],
                  ),
        ),
      },
    );
    connectors['decisions'] = _is.EndpointConnector(
      name: 'decisions',
      endpoint: endpoints['decisions']!,
      methodConnectors: {
        'open': _is.MethodConnector(
          name: 'open',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'topic': _is.ParameterDescription(
              name: 'topic',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'kind': _is.ParameterDescription(
              name: 'kind',
              type: _is.getType<_ig9qb99z.DecisionKind>(),
              nullable: false,
            ),
            'waits': _is.ParameterDescription(
              name: 'waits',
              type: _is.getType<bool>(),
              nullable: false,
            ),
            'goesOnWith': _is.ParameterDescription(
              name: 'goesOnWith',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'markdown': _is.ParameterDescription(
              name: 'markdown',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'pageAt': _is.ParameterDescription(
              name: 'pageAt',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'pageOn': _is.ParameterDescription(
              name: 'pageOn',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'fromNote': _is.ParameterDescription(
              name: 'fromNote',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'checkAnswer': _is.ParameterDescription(
              name: 'checkAnswer',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['decisions'] as _inug42qn.DecisionsEndpoint).open(
                    session,
                    params['token'],
                    params['topic'],
                    params['kind'],
                    params['waits'],
                    params['goesOnWith'],
                    params['markdown'],
                    pageAt: params['pageAt'],
                    pageOn: params['pageOn'],
                    fromNote: params['fromNote'],
                    checkAnswer: params['checkAnswer'],
                  ),
        ),
        'ask': _is.MethodConnector(
          name: 'ask',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'input': _is.ParameterDescription(
              name: 'input',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['decisions'] as _inug42qn.DecisionsEndpoint).ask(
                    session,
                    params['token'],
                    params['input'],
                  ),
        ),
        'show': _is.MethodConnector(
          name: 'show',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'id': _is.ParameterDescription(
              name: 'id',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'version': _is.ParameterDescription(
              name: 'version',
              type: _is.getType<int?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['decisions'] as _inug42qn.DecisionsEndpoint).show(
                    session,
                    params['token'],
                    params['id'],
                    params['version'],
                  ),
        ),
        'patch': _is.MethodConnector(
          name: 'patch',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'id': _is.ParameterDescription(
              name: 'id',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'block': _is.ParameterDescription(
              name: 'block',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'markdown': _is.ParameterDescription(
              name: 'markdown',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['decisions'] as _inug42qn.DecisionsEndpoint).patch(
                    session,
                    params['token'],
                    params['id'],
                    params['block'],
                    params['markdown'],
                  ),
        ),
        'addCaptures': _is.MethodConnector(
          name: 'addCaptures',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'id': _is.ParameterDescription(
              name: 'id',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'paths': _is.ParameterDescription(
              name: 'paths',
              type: _is.getType<List<String>>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['decisions'] as _inug42qn.DecisionsEndpoint)
                  .addCaptures(
                    session,
                    params['token'],
                    params['id'],
                    params['paths'],
                  ),
        ),
        'wait': _is.MethodConnector(
          name: 'wait',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'id': _is.ParameterDescription(
              name: 'id',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['decisions'] as _inug42qn.DecisionsEndpoint).wait(
                    session,
                    params['token'],
                    params['id'],
                  ),
        ),
        'settle': _is.MethodConnector(
          name: 'settle',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'id': _is.ParameterDescription(
              name: 'id',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'options': _is.ParameterDescription(
              name: 'options',
              type: _is.getType<List<String>>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['decisions'] as _inug42qn.DecisionsEndpoint)
                  .settle(
                    session,
                    params['token'],
                    params['id'],
                    params['options'],
                  ),
        ),
        'withdraw': _is.MethodConnector(
          name: 'withdraw',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'id': _is.ParameterDescription(
              name: 'id',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'reason': _is.ParameterDescription(
              name: 'reason',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['decisions'] as _inug42qn.DecisionsEndpoint)
                  .withdraw(
                    session,
                    params['token'],
                    params['id'],
                    params['reason'],
                  ),
        ),
        'link': _is.MethodConnector(
          name: 'link',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'id': _is.ParameterDescription(
              name: 'id',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'commits': _is.ParameterDescription(
              name: 'commits',
              type: _is.getType<List<String>>(),
              nullable: false,
            ),
            'folder': _is.ParameterDescription(
              name: 'folder',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['decisions'] as _inug42qn.DecisionsEndpoint).link(
                    session,
                    params['token'],
                    params['id'],
                    params['commits'],
                    folder: params['folder'],
                  ),
        ),
        'listOpen': _is.MethodConnector(
          name: 'listOpen',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['decisions'] as _inug42qn.DecisionsEndpoint)
                  .listOpen(
                    session,
                    params['token'],
                  ),
        ),
        'find': _is.MethodConnector(
          name: 'find',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'text': _is.ParameterDescription(
              name: 'text',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['decisions'] as _inug42qn.DecisionsEndpoint).find(
                    session,
                    params['token'],
                    params['text'],
                  ),
        ),
        'reply': _is.MethodConnector(
          name: 'reply',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'id': _is.ParameterDescription(
              name: 'id',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'note': _is.ParameterDescription(
              name: 'note',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'markdown': _is.ParameterDescription(
              name: 'markdown',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['decisions'] as _inug42qn.DecisionsEndpoint).reply(
                    session,
                    params['token'],
                    params['id'],
                    params['note'],
                    params['markdown'],
                  ),
        ),
        'search': _is.MethodConnector(
          name: 'search',
          params: {
            'text': _is.ParameterDescription(
              name: 'text',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int?>(),
              nullable: true,
            ),
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['decisions'] as _inug42qn.DecisionsEndpoint)
                  .search(
                    session,
                    params['text'],
                    projectId: params['projectId'],
                    chatId: params['chatId'],
                  ),
        ),
        'capture': _is.MethodConnector(
          name: 'capture',
          params: {
            'decisionId': _is.ParameterDescription(
              name: 'decisionId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['decisions'] as _inug42qn.DecisionsEndpoint)
                  .capture(
                    session,
                    params['decisionId'],
                    params['name'],
                  ),
        ),
        'note': _is.MethodConnector(
          name: 'note',
          params: {
            'decisionId': _is.ParameterDescription(
              name: 'decisionId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'version': _is.ParameterDescription(
              name: 'version',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'pin': _is.ParameterDescription(
              name: 'pin',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'text': _is.ParameterDescription(
              name: 'text',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'path': _is.ParameterDescription(
              name: 'path',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'element': _is.ParameterDescription(
              name: 'element',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'address': _is.ParameterDescription(
              name: 'address',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'pageVersion': _is.ParameterDescription(
              name: 'pageVersion',
              type: _is.getType<int?>(),
              nullable: true,
            ),
            'images': _is.ParameterDescription(
              name: 'images',
              type: _is.getType<List<_iq5rt0mt.ChatImage>?>(),
              nullable: true,
            ),
            'chips': _is.ParameterDescription(
              name: 'chips',
              type: _is.getType<List<_ihhibz0x.MessageChip>?>(),
              nullable: true,
            ),
            'words': _is.ParameterDescription(
              name: 'words',
              type: _is.getType<_i4vdkbz7.QuotedWords?>(),
              nullable: true,
            ),
            'sendId': _is.ParameterDescription(
              name: 'sendId',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'box': _is.ParameterDescription(
              name: 'box',
              type: _is.getType<_i7b1k3mo.DraftPlace?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['decisions'] as _inug42qn.DecisionsEndpoint).note(
                    session,
                    params['decisionId'],
                    params['version'],
                    params['pin'],
                    params['text'],
                    path: params['path'],
                    element: params['element'],
                    address: params['address'],
                    pageVersion: params['pageVersion'],
                    images: params['images'],
                    chips: params['chips'],
                    words: params['words'],
                    sendId: params['sendId'],
                    box: params['box'],
                  ),
        ),
        'answer': _is.MethodConnector(
          name: 'answer',
          params: {
            'decisionId': _is.ParameterDescription(
              name: 'decisionId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'version': _is.ParameterDescription(
              name: 'version',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'options': _is.ParameterDescription(
              name: 'options',
              type: _is.getType<List<String>>(),
              nullable: false,
            ),
            'note': _is.ParameterDescription(
              name: 'note',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'images': _is.ParameterDescription(
              name: 'images',
              type: _is.getType<List<_iq5rt0mt.ChatImage>?>(),
              nullable: true,
            ),
            'chips': _is.ParameterDescription(
              name: 'chips',
              type: _is.getType<List<_ihhibz0x.MessageChip>?>(),
              nullable: true,
            ),
            'withNotes': _is.ParameterDescription(
              name: 'withNotes',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
            'sendId': _is.ParameterDescription(
              name: 'sendId',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'box': _is.ParameterDescription(
              name: 'box',
              type: _is.getType<_i7b1k3mo.DraftPlace?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['decisions'] as _inug42qn.DecisionsEndpoint)
                  .answer(
                    session,
                    params['decisionId'],
                    params['version'],
                    params['options'],
                    params['note'],
                    images: params['images'],
                    chips: params['chips'],
                    withNotes: params['withNotes'],
                    sendId: params['sendId'],
                    box: params['box'],
                  ),
        ),
        'delete': _is.MethodConnector(
          name: 'delete',
          params: {
            'decisionId': _is.ParameterDescription(
              name: 'decisionId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'note': _is.ParameterDescription(
              name: 'note',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['decisions'] as _inug42qn.DecisionsEndpoint)
                  .delete(
                    session,
                    params['decisionId'],
                    params['note'],
                  ),
        ),
        'edit': _is.MethodConnector(
          name: 'edit',
          params: {
            'decisionId': _is.ParameterDescription(
              name: 'decisionId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'note': _is.ParameterDescription(
              name: 'note',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'text': _is.ParameterDescription(
              name: 'text',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'images': _is.ParameterDescription(
              name: 'images',
              type: _is.getType<List<_iq5rt0mt.ChatImage>?>(),
              nullable: true,
            ),
            'chips': _is.ParameterDescription(
              name: 'chips',
              type: _is.getType<List<_ihhibz0x.MessageChip>?>(),
              nullable: true,
            ),
            'sendId': _is.ParameterDescription(
              name: 'sendId',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'box': _is.ParameterDescription(
              name: 'box',
              type: _is.getType<_i7b1k3mo.DraftPlace?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['decisions'] as _inug42qn.DecisionsEndpoint).edit(
                    session,
                    params['decisionId'],
                    params['note'],
                    params['text'],
                    images: params['images'],
                    chips: params['chips'],
                    sendId: params['sendId'],
                    box: params['box'],
                  ),
        ),
        'seen': _is.MethodConnector(
          name: 'seen',
          params: {
            'decisionId': _is.ParameterDescription(
              name: 'decisionId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'version': _is.ParameterDescription(
              name: 'version',
              type: _is.getType<int?>(),
              nullable: true,
            ),
            'upTo': _is.ParameterDescription(
              name: 'upTo',
              type: _is.getType<int?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['decisions'] as _inug42qn.DecisionsEndpoint).seen(
                    session,
                    params['decisionId'],
                    version: params['version'],
                    upTo: params['upTo'],
                  ),
        ),
        'watch': _is.MethodStreamConnector(
          name: 'watch',
          params: {},
          streamParams: {},
          returnType: _is.MethodStreamReturnType.streamType,
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
                Map<String, Stream> streamParams,
              ) => (endpoints['decisions'] as _inug42qn.DecisionsEndpoint)
                  .watch(session),
        ),
        'get': _is.MethodStreamConnector(
          name: 'get',
          params: {
            'decisionId': _is.ParameterDescription(
              name: 'decisionId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'version': _is.ParameterDescription(
              name: 'version',
              type: _is.getType<int?>(),
              nullable: true,
            ),
          },
          streamParams: {},
          returnType: _is.MethodStreamReturnType.streamType,
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
                Map<String, Stream> streamParams,
              ) => (endpoints['decisions'] as _inug42qn.DecisionsEndpoint).get(
                session,
                params['decisionId'],
                params['version'],
              ),
        ),
      },
    );
    connectors['feedback'] = _is.EndpointConnector(
      name: 'feedback',
      endpoint: endpoints['feedback']!,
      methodConnectors: {
        'answer': _is.MethodConnector(
          name: 'answer',
          params: {
            'answer': _is.ParameterDescription(
              name: 'answer',
              type: _is.getType<_ig2bro0f.AnsweredWrong>(),
              nullable: false,
            ),
            'sendId': _is.ParameterDescription(
              name: 'sendId',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['feedback'] as _i3n4p88h.FeedbackEndpoint).answer(
                    session,
                    params['answer'],
                    sendId: params['sendId'],
                  ),
        ),
      },
    );
    connectors['reportedAnswers'] = _is.EndpointConnector(
      name: 'reportedAnswers',
      endpoint: endpoints['reportedAnswers']!,
      methodConnectors: {
        'list': _is.MethodConnector(
          name: 'list',
          params: {
            'onlyNew': _is.ParameterDescription(
              name: 'onlyNew',
              type: _is.getType<bool>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['reportedAnswers']
                          as _i8unk7c2.ReportedAnswersEndpoint)
                      .list(
                        session,
                        onlyNew: params['onlyNew'],
                      ),
        ),
        'show': _is.MethodConnector(
          name: 'show',
          params: {
            'id': _is.ParameterDescription(
              name: 'id',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['reportedAnswers']
                          as _i8unk7c2.ReportedAnswersEndpoint)
                      .show(
                        session,
                        params['id'],
                      ),
        ),
        'remove': _is.MethodConnector(
          name: 'remove',
          params: {
            'id': _is.ParameterDescription(
              name: 'id',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['reportedAnswers']
                          as _i8unk7c2.ReportedAnswersEndpoint)
                      .remove(
                        session,
                        params['id'],
                      ),
        ),
      },
    );
    connectors['files'] = _is.EndpointConnector(
      name: 'files',
      endpoint: endpoints['files']!,
      methodConnectors: {
        'worktrees': _is.MethodConnector(
          name: 'worktrees',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['files'] as _idx8vriz.FilesEndpoint).worktrees(
                    session,
                    params['projectId'],
                  ),
        ),
        'tree': _is.MethodConnector(
          name: 'tree',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'worktree': _is.ParameterDescription(
              name: 'worktree',
              type: _is.getType<String>(),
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
              ) async => (endpoints['files'] as _idx8vriz.FilesEndpoint).tree(
                session,
                params['projectId'],
                params['worktree'],
                params['folder'],
              ),
        ),
        'machineFolder': _is.MethodConnector(
          name: 'machineFolder',
          params: {
            'path': _is.ParameterDescription(
              name: 'path',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['files'] as _idx8vriz.FilesEndpoint).machineFolder(
                    session,
                    params['path'],
                  ),
        ),
        'file': _is.MethodConnector(
          name: 'file',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'worktree': _is.ParameterDescription(
              name: 'worktree',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'path': _is.ParameterDescription(
              name: 'path',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['files'] as _idx8vriz.FilesEndpoint).file(
                session,
                params['projectId'],
                params['worktree'],
                params['path'],
              ),
        ),
        'code': _is.MethodConnector(
          name: 'code',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'worktree': _is.ParameterDescription(
              name: 'worktree',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'path': _is.ParameterDescription(
              name: 'path',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'hash': _is.ParameterDescription(
              name: 'hash',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['files'] as _idx8vriz.FilesEndpoint).code(
                session,
                params['projectId'],
                params['worktree'],
                params['path'],
                params['hash'],
              ),
        ),
        'places': _is.MethodConnector(
          name: 'places',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'worktree': _is.ParameterDescription(
              name: 'worktree',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'path': _is.ParameterDescription(
              name: 'path',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'line': _is.ParameterDescription(
              name: 'line',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'start': _is.ParameterDescription(
              name: 'start',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['files'] as _idx8vriz.FilesEndpoint).places(
                session,
                params['projectId'],
                params['worktree'],
                params['path'],
                params['line'],
                params['start'],
              ),
        ),
        'blame': _is.MethodConnector(
          name: 'blame',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'worktree': _is.ParameterDescription(
              name: 'worktree',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'path': _is.ParameterDescription(
              name: 'path',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'hash': _is.ParameterDescription(
              name: 'hash',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['files'] as _idx8vriz.FilesEndpoint).blame(
                session,
                params['projectId'],
                params['worktree'],
                params['path'],
                params['hash'],
              ),
        ),
        'hover': _is.MethodConnector(
          name: 'hover',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'worktree': _is.ParameterDescription(
              name: 'worktree',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'path': _is.ParameterDescription(
              name: 'path',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'line': _is.ParameterDescription(
              name: 'line',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'start': _is.ParameterDescription(
              name: 'start',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['files'] as _idx8vriz.FilesEndpoint).hover(
                session,
                params['projectId'],
                params['worktree'],
                params['path'],
                params['line'],
                params['start'],
              ),
        ),
        'definition': _is.MethodConnector(
          name: 'definition',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'worktree': _is.ParameterDescription(
              name: 'worktree',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'path': _is.ParameterDescription(
              name: 'path',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'line': _is.ParameterDescription(
              name: 'line',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'start': _is.ParameterDescription(
              name: 'start',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['files'] as _idx8vriz.FilesEndpoint).definition(
                    session,
                    params['projectId'],
                    params['worktree'],
                    params['path'],
                    params['line'],
                    params['start'],
                  ),
        ),
        'usages': _is.MethodConnector(
          name: 'usages',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'worktree': _is.ParameterDescription(
              name: 'worktree',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'path': _is.ParameterDescription(
              name: 'path',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'line': _is.ParameterDescription(
              name: 'line',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'start': _is.ParameterDescription(
              name: 'start',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['files'] as _idx8vriz.FilesEndpoint).usages(
                session,
                params['projectId'],
                params['worktree'],
                params['path'],
                params['line'],
                params['start'],
              ),
        ),
        'implementations': _is.MethodConnector(
          name: 'implementations',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'worktree': _is.ParameterDescription(
              name: 'worktree',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'path': _is.ParameterDescription(
              name: 'path',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'line': _is.ParameterDescription(
              name: 'line',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'start': _is.ParameterDescription(
              name: 'start',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['files'] as _idx8vriz.FilesEndpoint)
                  .implementations(
                    session,
                    params['projectId'],
                    params['worktree'],
                    params['path'],
                    params['line'],
                    params['start'],
                  ),
        ),
        'named': _is.MethodConnector(
          name: 'named',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'texts': _is.ParameterDescription(
              name: 'texts',
              type: _is.getType<List<_i48h6zuz.NamedText>>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['files'] as _idx8vriz.FilesEndpoint).named(
                session,
                params['chatId'],
                params['texts'],
              ),
        ),
        'findByName': _is.MethodConnector(
          name: 'findByName',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'worktree': _is.ParameterDescription(
              name: 'worktree',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'words': _is.ParameterDescription(
              name: 'words',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['files'] as _idx8vriz.FilesEndpoint).findByName(
                    session,
                    params['projectId'],
                    params['worktree'],
                    params['words'],
                  ),
        ),
        'findWords': _is.MethodConnector(
          name: 'findWords',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'worktree': _is.ParameterDescription(
              name: 'worktree',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'words': _is.ParameterDescription(
              name: 'words',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['files'] as _idx8vriz.FilesEndpoint).findWords(
                    session,
                    params['projectId'],
                    params['worktree'],
                    params['words'],
                  ),
        ),
        'findByNameInReview': _is.MethodConnector(
          name: 'findByNameInReview',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'folder': _is.ParameterDescription(
              name: 'folder',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'words': _is.ParameterDescription(
              name: 'words',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['files'] as _idx8vriz.FilesEndpoint)
                  .findByNameInReview(
                    session,
                    params['pageId'],
                    params['folder'],
                    params['words'],
                  ),
        ),
        'findWordsInReview': _is.MethodConnector(
          name: 'findWordsInReview',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'folder': _is.ParameterDescription(
              name: 'folder',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'words': _is.ParameterDescription(
              name: 'words',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['files'] as _idx8vriz.FilesEndpoint)
                  .findWordsInReview(
                    session,
                    params['pageId'],
                    params['folder'],
                    params['words'],
                  ),
        ),
        'writer': _is.MethodConnector(
          name: 'writer',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'worktree': _is.ParameterDescription(
              name: 'worktree',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'path': _is.ParameterDescription(
              name: 'path',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['files'] as _idx8vriz.FilesEndpoint).writer(
                session,
                params['projectId'],
                params['worktree'],
                params['path'],
              ),
        ),
        'note': _is.MethodConnector(
          name: 'note',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'worktree': _is.ParameterDescription(
              name: 'worktree',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'path': _is.ParameterDescription(
              name: 'path',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'first': _is.ParameterDescription(
              name: 'first',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'last': _is.ParameterDescription(
              name: 'last',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'text': _is.ParameterDescription(
              name: 'text',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'topic': _is.ParameterDescription(
              name: 'topic',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int?>(),
              nullable: true,
            ),
            'images': _is.ParameterDescription(
              name: 'images',
              type: _is.getType<List<_iq5rt0mt.ChatImage>?>(),
              nullable: true,
            ),
            'chips': _is.ParameterDescription(
              name: 'chips',
              type: _is.getType<List<_ihhibz0x.MessageChip>?>(),
              nullable: true,
            ),
            'sendId': _is.ParameterDescription(
              name: 'sendId',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'box': _is.ParameterDescription(
              name: 'box',
              type: _is.getType<_i7b1k3mo.DraftPlace?>(),
              nullable: true,
            ),
            'noted': _is.ParameterDescription(
              name: 'noted',
              type: _is.getType<_i0x9932r.FilesNoted?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['files'] as _idx8vriz.FilesEndpoint).note(
                session,
                params['projectId'],
                params['worktree'],
                params['path'],
                params['first'],
                params['last'],
                params['text'],
                topic: params['topic'],
                chatId: params['chatId'],
                images: params['images'],
                chips: params['chips'],
                sendId: params['sendId'],
                box: params['box'],
                noted: params['noted'],
              ),
        ),
        'save': _is.MethodConnector(
          name: 'save',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'worktree': _is.ParameterDescription(
              name: 'worktree',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'path': _is.ParameterDescription(
              name: 'path',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'opened': _is.ParameterDescription(
              name: 'opened',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'changes': _is.ParameterDescription(
              name: 'changes',
              type: _is.getType<List<_i5yo7ogr.MarkdownChange>>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['files'] as _idx8vriz.FilesEndpoint).save(
                session,
                params['projectId'],
                params['worktree'],
                params['path'],
                params['opened'],
                params['changes'],
              ),
        ),
        'page': _is.MethodConnector(
          name: 'page',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'worktree': _is.ParameterDescription(
              name: 'worktree',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'path': _is.ParameterDescription(
              name: 'path',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'hasLetters': _is.ParameterDescription(
              name: 'hasLetters',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['files'] as _idx8vriz.FilesEndpoint).page(
                session,
                params['projectId'],
                params['worktree'],
                params['path'],
                hasLetters: params['hasLetters'],
              ),
        ),
        'pageFile': _is.MethodConnector(
          name: 'pageFile',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'worktree': _is.ParameterDescription(
              name: 'worktree',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'path': _is.ParameterDescription(
              name: 'path',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['files'] as _idx8vriz.FilesEndpoint).pageFile(
                    session,
                    params['projectId'],
                    params['worktree'],
                    params['path'],
                  ),
        ),
        'pageFilePart': _is.MethodConnector(
          name: 'pageFilePart',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'worktree': _is.ParameterDescription(
              name: 'worktree',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'path': _is.ParameterDescription(
              name: 'path',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'first': _is.ParameterDescription(
              name: 'first',
              type: _is.getType<int?>(),
              nullable: true,
            ),
            'last': _is.ParameterDescription(
              name: 'last',
              type: _is.getType<int?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['files'] as _idx8vriz.FilesEndpoint).pageFilePart(
                    session,
                    params['projectId'],
                    params['worktree'],
                    params['path'],
                    params['first'],
                    params['last'],
                  ),
        ),
        'linked': _is.MethodConnector(
          name: 'linked',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'worktree': _is.ParameterDescription(
              name: 'worktree',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'from': _is.ParameterDescription(
              name: 'from',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'address': _is.ParameterDescription(
              name: 'address',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['files'] as _idx8vriz.FilesEndpoint).linked(
                session,
                params['projectId'],
                params['worktree'],
                params['from'],
                params['address'],
              ),
        ),
        'watchFilesTree': _is.MethodStreamConnector(
          name: 'watchFilesTree',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'worktree': _is.ParameterDescription(
              name: 'worktree',
              type: _is.getType<String>(),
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
              ) => (endpoints['files'] as _idx8vriz.FilesEndpoint)
                  .watchFilesTree(
                    session,
                    params['projectId'],
                    params['worktree'],
                  ),
        ),
        'watchFile': _is.MethodStreamConnector(
          name: 'watchFile',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'worktree': _is.ParameterDescription(
              name: 'worktree',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'path': _is.ParameterDescription(
              name: 'path',
              type: _is.getType<String>(),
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
              ) => (endpoints['files'] as _idx8vriz.FilesEndpoint).watchFile(
                session,
                params['projectId'],
                params['worktree'],
                params['path'],
              ),
        ),
        'notes': _is.MethodStreamConnector(
          name: 'notes',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'worktree': _is.ParameterDescription(
              name: 'worktree',
              type: _is.getType<String>(),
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
              ) => (endpoints['files'] as _idx8vriz.FilesEndpoint).notes(
                session,
                params['projectId'],
                params['worktree'],
              ),
        ),
      },
    );
    connectors['issues'] = _is.EndpointConnector(
      name: 'issues',
      endpoint: endpoints['issues']!,
      methodConnectors: {
        'reply': _is.MethodConnector(
          name: 'reply',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'number': _is.ParameterDescription(
              name: 'number',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'words': _is.ParameterDescription(
              name: 'words',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'repository': _is.ParameterDescription(
              name: 'repository',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'joins': _is.ParameterDescription(
              name: 'joins',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
            'box': _is.ParameterDescription(
              name: 'box',
              type: _is.getType<_i7b1k3mo.DraftPlace?>(),
              nullable: true,
            ),
            'takes': _is.ParameterDescription(
              name: 'takes',
              type: _is.getType<int?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['issues'] as _imtvp2gm.IssuesEndpoint).reply(
                    session,
                    params['projectId'],
                    params['number'],
                    params['words'],
                    repository: params['repository'],
                    joins: params['joins'],
                    box: params['box'],
                    takes: params['takes'],
                  ),
        ),
        'replyFromBox': _is.MethodConnector(
          name: 'replyFromBox',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'number': _is.ParameterDescription(
              name: 'number',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'repository': _is.ParameterDescription(
              name: 'repository',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['issues'] as _imtvp2gm.IssuesEndpoint)
                  .replyFromBox(
                    session,
                    params['projectId'],
                    params['number'],
                    repository: params['repository'],
                  ),
        ),
        'discardReply': _is.MethodConnector(
          name: 'discardReply',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'number': _is.ParameterDescription(
              name: 'number',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'repository': _is.ParameterDescription(
              name: 'repository',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['issues'] as _imtvp2gm.IssuesEndpoint)
                  .discardReply(
                    session,
                    params['projectId'],
                    params['number'],
                    repository: params['repository'],
                  ),
        ),
        'postSheet': _is.MethodConnector(
          name: 'postSheet',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'number': _is.ParameterDescription(
              name: 'number',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'repository': _is.ParameterDescription(
              name: 'repository',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['issues'] as _imtvp2gm.IssuesEndpoint).postSheet(
                    session,
                    params['projectId'],
                    params['number'],
                    repository: params['repository'],
                  ),
        ),
        'post': _is.MethodConnector(
          name: 'post',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'number': _is.ParameterDescription(
              name: 'number',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'words': _is.ParameterDescription(
              name: 'words',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'repository': _is.ParameterDescription(
              name: 'repository',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['issues'] as _imtvp2gm.IssuesEndpoint).post(
                session,
                params['projectId'],
                params['number'],
                params['words'],
                repository: params['repository'],
              ),
        ),
        'lookedAt': _is.MethodConnector(
          name: 'lookedAt',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'tab': _is.ParameterDescription(
              name: 'tab',
              type: _is.getType<_isciew2a.IssueTab>(),
              nullable: false,
            ),
            'upTo': _is.ParameterDescription(
              name: 'upTo',
              type: _is.getType<DateTime>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['issues'] as _imtvp2gm.IssuesEndpoint).lookedAt(
                    session,
                    params['projectId'],
                    params['tab'],
                    params['upTo'],
                  ),
        ),
        'find': _is.MethodConnector(
          name: 'find',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'tab': _is.ParameterDescription(
              name: 'tab',
              type: _is.getType<_isciew2a.IssueTab>(),
              nullable: false,
            ),
            'words': _is.ParameterDescription(
              name: 'words',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['issues'] as _imtvp2gm.IssuesEndpoint).find(
                session,
                params['projectId'],
                params['tab'],
                params['words'],
              ),
        ),
        'findAll': _is.MethodConnector(
          name: 'findAll',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'tab': _is.ParameterDescription(
              name: 'tab',
              type: _is.getType<_isciew2a.IssueTab>(),
              nullable: false,
            ),
            'words': _is.ParameterDescription(
              name: 'words',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['issues'] as _imtvp2gm.IssuesEndpoint).findAll(
                    session,
                    params['projectId'],
                    params['tab'],
                    params['words'],
                  ),
        ),
        'giveTo': _is.MethodConnector(
          name: 'giveTo',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'number': _is.ParameterDescription(
              name: 'number',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'ask': _is.ParameterDescription(
              name: 'ask',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'chips': _is.ParameterDescription(
              name: 'chips',
              type: _is.getType<List<_ihhibz0x.MessageChip>?>(),
              nullable: true,
            ),
            'sendId': _is.ParameterDescription(
              name: 'sendId',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'box': _is.ParameterDescription(
              name: 'box',
              type: _is.getType<_i7b1k3mo.DraftPlace?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['issues'] as _imtvp2gm.IssuesEndpoint).giveTo(
                    session,
                    params['projectId'],
                    params['number'],
                    params['chatId'],
                    params['ask'],
                    chips: params['chips'],
                    sendId: params['sendId'],
                    box: params['box'],
                  ),
        ),
        'startCoordinator': _is.MethodConnector(
          name: 'startCoordinator',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'number': _is.ParameterDescription(
              name: 'number',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'request': _is.ParameterDescription(
              name: 'request',
              type: _is.getType<_iu2qilf2.LaunchRequest>(),
              nullable: false,
            ),
            'element': _is.ParameterDescription(
              name: 'element',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'text': _is.ParameterDescription(
              name: 'text',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'words': _is.ParameterDescription(
              name: 'words',
              type: _is.getType<_i4vdkbz7.QuotedWords?>(),
              nullable: true,
            ),
            'images': _is.ParameterDescription(
              name: 'images',
              type: _is.getType<List<_iq5rt0mt.ChatImage>?>(),
              nullable: true,
            ),
            'chips': _is.ParameterDescription(
              name: 'chips',
              type: _is.getType<List<_ihhibz0x.MessageChip>?>(),
              nullable: true,
            ),
            'draft': _is.ParameterDescription(
              name: 'draft',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
            'sendId': _is.ParameterDescription(
              name: 'sendId',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'box': _is.ParameterDescription(
              name: 'box',
              type: _is.getType<_i7b1k3mo.DraftPlace?>(),
              nullable: true,
            ),
            'takes': _is.ParameterDescription(
              name: 'takes',
              type: _is.getType<int?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['issues'] as _imtvp2gm.IssuesEndpoint)
                  .startCoordinator(
                    session,
                    params['projectId'],
                    params['number'],
                    params['request'],
                    element: params['element'],
                    text: params['text'],
                    words: params['words'],
                    images: params['images'],
                    chips: params['chips'],
                    draft: params['draft'],
                    sendId: params['sendId'],
                    box: params['box'],
                    takes: params['takes'],
                  ),
        ),
        'takeBack': _is.MethodConnector(
          name: 'takeBack',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'number': _is.ParameterDescription(
              name: 'number',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['issues'] as _imtvp2gm.IssuesEndpoint).takeBack(
                    session,
                    params['projectId'],
                    params['number'],
                  ),
        ),
        'open': _is.MethodConnector(
          name: 'open',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'number': _is.ParameterDescription(
              name: 'number',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'repository': _is.ParameterDescription(
              name: 'repository',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['issues'] as _imtvp2gm.IssuesEndpoint).open(
                session,
                params['projectId'],
                params['number'],
                repository: params['repository'],
              ),
        ),
        'noteTo': _is.MethodConnector(
          name: 'noteTo',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'number': _is.ParameterDescription(
              name: 'number',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'element': _is.ParameterDescription(
              name: 'element',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'text': _is.ParameterDescription(
              name: 'text',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'words': _is.ParameterDescription(
              name: 'words',
              type: _is.getType<_i4vdkbz7.QuotedWords?>(),
              nullable: true,
            ),
            'images': _is.ParameterDescription(
              name: 'images',
              type: _is.getType<List<_iq5rt0mt.ChatImage>?>(),
              nullable: true,
            ),
            'chips': _is.ParameterDescription(
              name: 'chips',
              type: _is.getType<List<_ihhibz0x.MessageChip>?>(),
              nullable: true,
            ),
            'draft': _is.ParameterDescription(
              name: 'draft',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
            'sendId': _is.ParameterDescription(
              name: 'sendId',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'box': _is.ParameterDescription(
              name: 'box',
              type: _is.getType<_i7b1k3mo.DraftPlace?>(),
              nullable: true,
            ),
            'takes': _is.ParameterDescription(
              name: 'takes',
              type: _is.getType<int?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['issues'] as _imtvp2gm.IssuesEndpoint).noteTo(
                    session,
                    params['projectId'],
                    params['number'],
                    params['chatId'],
                    params['element'],
                    params['text'],
                    words: params['words'],
                    images: params['images'],
                    chips: params['chips'],
                    draft: params['draft'],
                    sendId: params['sendId'],
                    box: params['box'],
                    takes: params['takes'],
                  ),
        ),
        'askDraft': _is.MethodConnector(
          name: 'askDraft',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'number': _is.ParameterDescription(
              name: 'number',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'note': _is.ParameterDescription(
              name: 'note',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'text': _is.ParameterDescription(
              name: 'text',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'chips': _is.ParameterDescription(
              name: 'chips',
              type: _is.getType<List<_ihhibz0x.MessageChip>?>(),
              nullable: true,
            ),
            'repository': _is.ParameterDescription(
              name: 'repository',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'sendId': _is.ParameterDescription(
              name: 'sendId',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'box': _is.ParameterDescription(
              name: 'box',
              type: _is.getType<_i7b1k3mo.DraftPlace?>(),
              nullable: true,
            ),
            'keepsDraft': _is.ParameterDescription(
              name: 'keepsDraft',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
            'takes': _is.ParameterDescription(
              name: 'takes',
              type: _is.getType<int?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['issues'] as _imtvp2gm.IssuesEndpoint).askDraft(
                    session,
                    params['projectId'],
                    params['number'],
                    params['note'],
                    params['text'],
                    chips: params['chips'],
                    repository: params['repository'],
                    sendId: params['sendId'],
                    box: params['box'],
                    keepsDraft: params['keepsDraft'],
                    takes: params['takes'],
                  ),
        ),
        'seen': _is.MethodConnector(
          name: 'seen',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'number': _is.ParameterDescription(
              name: 'number',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'upTo': _is.ParameterDescription(
              name: 'upTo',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'repository': _is.ParameterDescription(
              name: 'repository',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['issues'] as _imtvp2gm.IssuesEndpoint).seen(
                session,
                params['projectId'],
                params['number'],
                params['upTo'],
                repository: params['repository'],
              ),
        ),
        'setDraft': _is.MethodConnector(
          name: 'setDraft',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'number': _is.ParameterDescription(
              name: 'number',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'text': _is.ParameterDescription(
              name: 'text',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'note': _is.ParameterDescription(
              name: 'note',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
            'repository': _is.ParameterDescription(
              name: 'repository',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'images': _is.ParameterDescription(
              name: 'images',
              type: _is.getType<List<_iqihcwyl.DraftImage>?>(),
              nullable: true,
            ),
            'chips': _is.ParameterDescription(
              name: 'chips',
              type: _is.getType<List<_ihhibz0x.MessageChip>?>(),
              nullable: true,
            ),
            'extra': _is.ParameterDescription(
              name: 'extra',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'typedAgo': _is.ParameterDescription(
              name: 'typedAgo',
              type: _is.getType<Duration?>(),
              nullable: true,
            ),
            'typedOver': _is.ParameterDescription(
              name: 'typedOver',
              type: _is.getType<int?>(),
              nullable: true,
            ),
            'write': _is.ParameterDescription(
              name: 'write',
              type: _is.getType<_iu6obcrp.DraftWrite?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['issues'] as _imtvp2gm.IssuesEndpoint).setDraft(
                    session,
                    params['projectId'],
                    params['number'],
                    params['text'],
                    note: params['note'],
                    repository: params['repository'],
                    images: params['images'],
                    chips: params['chips'],
                    extra: params['extra'],
                    typedAgo: params['typedAgo'],
                    typedOver: params['typedOver'],
                    write: params['write'],
                  ),
        ),
        'watch': _is.MethodStreamConnector(
          name: 'watch',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'number': _is.ParameterDescription(
              name: 'number',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'repository': _is.ParameterDescription(
              name: 'repository',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          streamParams: {},
          returnType: _is.MethodStreamReturnType.streamType,
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
                Map<String, Stream> streamParams,
              ) => (endpoints['issues'] as _imtvp2gm.IssuesEndpoint).watch(
                session,
                params['projectId'],
                params['number'],
                repository: params['repository'],
              ),
        ),
        'watchOpen': _is.MethodStreamConnector(
          name: 'watchOpen',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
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
              ) => (endpoints['issues'] as _imtvp2gm.IssuesEndpoint).watchOpen(
                session,
                params['projectId'],
              ),
        ),
      },
    );
    connectors['pullRequests'] = _is.EndpointConnector(
      name: 'pullRequests',
      endpoint: endpoints['pullRequests']!,
      methodConnectors: {
        'pin': _is.MethodConnector(
          name: 'pin',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'number': _is.ParameterDescription(
              name: 'number',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'pinned': _is.ParameterDescription(
              name: 'pinned',
              type: _is.getType<bool>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['pullRequests'] as _i9r9dxb6.PullRequestsEndpoint)
                      .pin(
                        session,
                        params['projectId'],
                        params['number'],
                        params['pinned'],
                      ),
        ),
        'ignore': _is.MethodConnector(
          name: 'ignore',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'number': _is.ParameterDescription(
              name: 'number',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'ignored': _is.ParameterDescription(
              name: 'ignored',
              type: _is.getType<bool>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['pullRequests'] as _i9r9dxb6.PullRequestsEndpoint)
                      .ignore(
                        session,
                        params['projectId'],
                        params['number'],
                        params['ignored'],
                      ),
        ),
        'act': _is.MethodConnector(
          name: 'act',
          params: {
            'on': _is.ParameterDescription(
              name: 'on',
              type: _is.getType<_ie9k74ep.PullRequestPlace>(),
              nullable: false,
            ),
            'act': _is.ParameterDescription(
              name: 'act',
              type: _is.getType<_idg5z4wg.PullRequestAct>(),
              nullable: false,
            ),
            'word': _is.ParameterDescription(
              name: 'word',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['pullRequests'] as _i9r9dxb6.PullRequestsEndpoint)
                      .act(
                        session,
                        params['on'],
                        params['act'],
                        word: params['word'],
                      ),
        ),
        'ask': _is.MethodConnector(
          name: 'ask',
          params: {
            'on': _is.ParameterDescription(
              name: 'on',
              type: _is.getType<_ie9k74ep.PullRequestPlace>(),
              nullable: false,
            ),
            'people': _is.ParameterDescription(
              name: 'people',
              type: _is.getType<List<String>>(),
              nullable: false,
            ),
            'teams': _is.ParameterDescription(
              name: 'teams',
              type: _is.getType<List<String>>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['pullRequests'] as _i9r9dxb6.PullRequestsEndpoint)
                      .ask(
                        session,
                        params['on'],
                        params['people'],
                        params['teams'],
                      ),
        ),
        'takeBack': _is.MethodConnector(
          name: 'takeBack',
          params: {
            'on': _is.ParameterDescription(
              name: 'on',
              type: _is.getType<_ie9k74ep.PullRequestPlace>(),
              nullable: false,
            ),
            'people': _is.ParameterDescription(
              name: 'people',
              type: _is.getType<List<String>>(),
              nullable: false,
            ),
            'teams': _is.ParameterDescription(
              name: 'teams',
              type: _is.getType<List<String>>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['pullRequests'] as _i9r9dxb6.PullRequestsEndpoint)
                      .takeBack(
                        session,
                        params['on'],
                        params['people'],
                        params['teams'],
                      ),
        ),
        'people': _is.MethodConnector(
          name: 'people',
          params: {
            'on': _is.ParameterDescription(
              name: 'on',
              type: _is.getType<_ie9k74ep.PullRequestPlace>(),
              nullable: false,
            ),
            'find': _is.ParameterDescription(
              name: 'find',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['pullRequests'] as _i9r9dxb6.PullRequestsEndpoint)
                      .people(
                        session,
                        params['on'],
                        params['find'],
                      ),
        ),
        'addCollaborator': _is.MethodConnector(
          name: 'addCollaborator',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'login': _is.ParameterDescription(
              name: 'login',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['pullRequests'] as _i9r9dxb6.PullRequestsEndpoint)
                      .addCollaborator(
                        session,
                        params['projectId'],
                        params['login'],
                      ),
        ),
        'removeCollaborator': _is.MethodConnector(
          name: 'removeCollaborator',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'login': _is.ParameterDescription(
              name: 'login',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['pullRequests'] as _i9r9dxb6.PullRequestsEndpoint)
                      .removeCollaborator(
                        session,
                        params['projectId'],
                        params['login'],
                      ),
        ),
        'watch': _is.MethodStreamConnector(
          name: 'watch',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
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
              ) => (endpoints['pullRequests'] as _i9r9dxb6.PullRequestsEndpoint)
                  .watch(
                    session,
                    params['projectId'],
                  ),
        ),
        'collaborators': _is.MethodStreamConnector(
          name: 'collaborators',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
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
              ) => (endpoints['pullRequests'] as _i9r9dxb6.PullRequestsEndpoint)
                  .collaborators(
                    session,
                    params['projectId'],
                  ),
        ),
      },
    );
    connectors['unposted'] = _is.EndpointConnector(
      name: 'unposted',
      endpoint: endpoints['unposted']!,
      methodConnectors: {
        'drop': _is.MethodConnector(
          name: 'drop',
          params: {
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
              ) async =>
                  (endpoints['unposted'] as _ikbjmeez.UnpostedEndpoint).drop(
                    session,
                    params['key'],
                  ),
        ),
        'dropDraft': _is.MethodConnector(
          name: 'dropDraft',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'note': _is.ParameterDescription(
              name: 'note',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['unposted'] as _ikbjmeez.UnpostedEndpoint)
                  .dropDraft(
                    session,
                    params['pageId'],
                    params['note'],
                  ),
        ),
        'dropReply': _is.MethodConnector(
          name: 'dropReply',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'number': _is.ParameterDescription(
              name: 'number',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'repository': _is.ParameterDescription(
              name: 'repository',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['unposted'] as _ikbjmeez.UnpostedEndpoint)
                  .dropReply(
                    session,
                    params['projectId'],
                    params['number'],
                    repository: params['repository'],
                  ),
        ),
        'restore': _is.MethodConnector(
          name: 'restore',
          params: {
            'dropped': _is.ParameterDescription(
              name: 'dropped',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['unposted'] as _ikbjmeez.UnpostedEndpoint).restore(
                    session,
                    params['dropped'],
                  ),
        ),
        'watch': _is.MethodStreamConnector(
          name: 'watch',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int?>(),
              nullable: true,
            ),
          },
          streamParams: {},
          returnType: _is.MethodStreamReturnType.streamType,
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
                Map<String, Stream> streamParams,
              ) => (endpoints['unposted'] as _ikbjmeez.UnpostedEndpoint).watch(
                session,
                params['projectId'],
              ),
        ),
      },
    );
    connectors['machine'] = _is.EndpointConnector(
      name: 'machine',
      endpoint: endpoints['machine']!,
      methodConnectors: {
        'startCore': _is.MethodConnector(
          name: 'startCore',
          params: {},
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['machine'] as _ir192hjv.MachineEndpoint)
                  .startCore(session),
        ),
        'add': _is.MethodConnector(
          name: 'add',
          params: {
            'what': _is.ParameterDescription(
              name: 'what',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['machine'] as _ir192hjv.MachineEndpoint).add(
                    session,
                    params['what'],
                  ),
        ),
        'signInAgent': _is.MethodConnector(
          name: 'signInAgent',
          params: {
            'agent': _is.ParameterDescription(
              name: 'agent',
              type: _is.getType<_iz9qp2ye.AgentKind>(),
              nullable: false,
            ),
            'way': _is.ParameterDescription(
              name: 'way',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['machine'] as _ir192hjv.MachineEndpoint)
                  .signInAgent(
                    session,
                    params['agent'],
                    way: params['way'],
                  ),
        ),
        'cancelAgentSignIn': _is.MethodConnector(
          name: 'cancelAgentSignIn',
          params: {},
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['machine'] as _ir192hjv.MachineEndpoint)
                  .cancelAgentSignIn(session),
        ),
        'lookForAgents': _is.MethodConnector(
          name: 'lookForAgents',
          params: {},
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['machine'] as _ir192hjv.MachineEndpoint)
                  .lookForAgents(session),
        ),
        'readAgentSignIn': _is.MethodConnector(
          name: 'readAgentSignIn',
          params: {
            'agent': _is.ParameterDescription(
              name: 'agent',
              type: _is.getType<_iz9qp2ye.AgentKind>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['machine'] as _ir192hjv.MachineEndpoint)
                  .readAgentSignIn(
                    session,
                    params['agent'],
                  ),
        ),
        'rename': _is.MethodConnector(
          name: 'rename',
          params: {
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['machine'] as _ir192hjv.MachineEndpoint).rename(
                    session,
                    params['name'],
                  ),
        ),
        'setAwakePick': _is.MethodConnector(
          name: 'setAwakePick',
          params: {
            'pick': _is.ParameterDescription(
              name: 'pick',
              type: _is.getType<_ibq8hf8r.AwakePick>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['machine'] as _ir192hjv.MachineEndpoint)
                  .setAwakePick(
                    session,
                    params['pick'],
                  ),
        ),
        'goesToSleep': _is.MethodConnector(
          name: 'goesToSleep',
          params: {},
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['machine'] as _ir192hjv.MachineEndpoint)
                  .goesToSleep(session),
        ),
        'wokeUp': _is.MethodConnector(
          name: 'wokeUp',
          params: {},
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['machine'] as _ir192hjv.MachineEndpoint)
                  .wokeUp(session),
        ),
        'restart': _is.MethodConnector(
          name: 'restart',
          params: {},
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['machine'] as _ir192hjv.MachineEndpoint)
                  .restart(session),
        ),
        'measureDisk': _is.MethodConnector(
          name: 'measureDisk',
          params: {},
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['machine'] as _ir192hjv.MachineEndpoint)
                  .measureDisk(session),
        ),
        'startLoop': _is.MethodConnector(
          name: 'startLoop',
          params: {},
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['machine'] as _ir192hjv.MachineEndpoint)
                  .startLoop(session),
        ),
        'readProviders': _is.MethodConnector(
          name: 'readProviders',
          params: {},
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['machine'] as _ir192hjv.MachineEndpoint)
                  .readProviders(session),
        ),
        'keepSubscription': _is.MethodConnector(
          name: 'keepSubscription',
          params: {
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'plan': _is.ParameterDescription(
              name: 'plan',
              type: _is.getType<_ifbwupbm.SubscriptionPlan?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['machine'] as _ir192hjv.MachineEndpoint)
                  .keepSubscription(
                    session,
                    params['name'],
                    params['token'],
                    plan: params['plan'],
                  ),
        ),
        'addSubscription': _is.MethodConnector(
          name: 'addSubscription',
          params: {
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'plan': _is.ParameterDescription(
              name: 'plan',
              type: _is.getType<_ifbwupbm.SubscriptionPlan?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['machine'] as _ir192hjv.MachineEndpoint)
                  .addSubscription(
                    session,
                    params['name'],
                    params['token'],
                    plan: params['plan'],
                  ),
        ),
        'setSubscriptionPlan': _is.MethodConnector(
          name: 'setSubscriptionPlan',
          params: {
            'id': _is.ParameterDescription(
              name: 'id',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'plan': _is.ParameterDescription(
              name: 'plan',
              type: _is.getType<_ifbwupbm.SubscriptionPlan>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['machine'] as _ir192hjv.MachineEndpoint)
                  .setSubscriptionPlan(
                    session,
                    params['id'],
                    params['plan'],
                  ),
        ),
        'removeSubscription': _is.MethodConnector(
          name: 'removeSubscription',
          params: {
            'id': _is.ParameterDescription(
              name: 'id',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['machine'] as _ir192hjv.MachineEndpoint)
                  .removeSubscription(
                    session,
                    params['id'],
                  ),
        ),
        'resetUsage': _is.MethodConnector(
          name: 'resetUsage',
          params: {
            'agent': _is.ParameterDescription(
              name: 'agent',
              type: _is.getType<_iz9qp2ye.AgentKind>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['machine'] as _ir192hjv.MachineEndpoint)
                  .resetUsage(
                    session,
                    params['agent'],
                  ),
        ),
        'watch': _is.MethodStreamConnector(
          name: 'watch',
          params: {},
          streamParams: {},
          returnType: _is.MethodStreamReturnType.streamType,
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
                Map<String, Stream> streamParams,
              ) => (endpoints['machine'] as _ir192hjv.MachineEndpoint).watch(
                session,
              ),
        ),
        'awakeHeld': _is.MethodStreamConnector(
          name: 'awakeHeld',
          params: {},
          streamParams: {
            'says': _is.StreamParameterDescription<_i552e70f.AwakeHeld>(
              name: 'says',
              nullable: false,
            ),
          },
          returnType: _is.MethodStreamReturnType.streamType,
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
                Map<String, Stream> streamParams,
              ) =>
                  (endpoints['machine'] as _ir192hjv.MachineEndpoint).awakeHeld(
                    session,
                    streamParams['says']!.cast<_i552e70f.AwakeHeld>(),
                  ),
        ),
        'watchDisk': _is.MethodStreamConnector(
          name: 'watchDisk',
          params: {},
          streamParams: {},
          returnType: _is.MethodStreamReturnType.streamType,
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
                Map<String, Stream> streamParams,
              ) => (endpoints['machine'] as _ir192hjv.MachineEndpoint)
                  .watchDisk(session),
        ),
        'signInSubscription': _is.MethodStreamConnector(
          name: 'signInSubscription',
          params: {
            'agent': _is.ParameterDescription(
              name: 'agent',
              type: _is.getType<_iz9qp2ye.AgentKind>(),
              nullable: false,
            ),
          },
          streamParams: {
            'view': _is.StreamParameterDescription<_ibwqvhse.TerminalView>(
              name: 'view',
              nullable: false,
            ),
          },
          returnType: _is.MethodStreamReturnType.streamType,
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
                Map<String, Stream> streamParams,
              ) => (endpoints['machine'] as _ir192hjv.MachineEndpoint)
                  .signInSubscription(
                    session,
                    params['agent'],
                    streamParams['view']!.cast<_ibwqvhse.TerminalView>(),
                  ),
        ),
      },
    );
    connectors['ruddr'] = _is.EndpointConnector(
      name: 'ruddr',
      endpoint: endpoints['ruddr']!,
      methodConnectors: {
        'identify': _is.MethodConnector(
          name: 'identify',
          params: {},
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['ruddr'] as _io2crpkn.RuddrEndpoint)
                  .identify(session),
        ),
        'savings': _is.MethodConnector(
          name: 'savings',
          params: {
            'days': _is.ParameterDescription(
              name: 'days',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['ruddr'] as _io2crpkn.RuddrEndpoint).savings(
                    session,
                    params['days'],
                  ),
        ),
      },
    );
    connectors['pages'] = _is.EndpointConnector(
      name: 'pages',
      endpoint: endpoints['pages']!,
      methodConnectors: {
        'open': _is.MethodConnector(
          name: 'open',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'file': _is.ParameterDescription(
              name: 'file',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'topic': _is.ParameterDescription(
              name: 'topic',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['pages'] as _i9w6z8f8.PagesEndpoint).open(
                session,
                params['token'],
                params['file'],
                params['topic'],
              ),
        ),
        'create': _is.MethodConnector(
          name: 'create',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'topic': _is.ParameterDescription(
              name: 'topic',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['pages'] as _i9w6z8f8.PagesEndpoint).create(
                session,
                params['token'],
                params['topic'],
              ),
        ),
        'shot': _is.MethodConnector(
          name: 'shot',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'address': _is.ParameterDescription(
              name: 'address',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'capture': _is.ParameterDescription(
              name: 'capture',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'topic': _is.ParameterDescription(
              name: 'topic',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'file': _is.ParameterDescription(
              name: 'file',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'on': _is.ParameterDescription(
              name: 'on',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'out': _is.ParameterDescription(
              name: 'out',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['pages'] as _i9w6z8f8.PagesEndpoint).shot(
                session,
                params['token'],
                params['address'],
                params['capture'],
                topic: params['topic'],
                file: params['file'],
                on: params['on'],
                out: params['out'],
              ),
        ),
        'kit': _is.MethodConnector(
          name: 'kit',
          params: {
            'hasLetters': _is.ParameterDescription(
              name: 'hasLetters',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['pages'] as _i9w6z8f8.PagesEndpoint).kit(
                session,
                hasLetters: params['hasLetters'],
              ),
        ),
        'publish': _is.MethodConnector(
          name: 'publish',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'topic': _is.ParameterDescription(
              name: 'topic',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'answers': _is.ParameterDescription(
              name: 'answers',
              type: _is.getType<List<String>>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['pages'] as _i9w6z8f8.PagesEndpoint).publish(
                    session,
                    params['token'],
                    params['topic'],
                    params['answers'],
                  ),
        ),
        'publishWithDecision': _is.MethodConnector(
          name: 'publishWithDecision',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'topic': _is.ParameterDescription(
              name: 'topic',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'answers': _is.ParameterDescription(
              name: 'answers',
              type: _is.getType<List<String>>(),
              nullable: false,
            ),
            'decision': _is.ParameterDescription(
              name: 'decision',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'several': _is.ParameterDescription(
              name: 'several',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
            'pageAt': _is.ParameterDescription(
              name: 'pageAt',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'pageOn': _is.ParameterDescription(
              name: 'pageOn',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'fromNote': _is.ParameterDescription(
              name: 'fromNote',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['pages'] as _i9w6z8f8.PagesEndpoint)
                  .publishWithDecision(
                    session,
                    params['token'],
                    params['topic'],
                    params['answers'],
                    params['decision'],
                    several: params['several'],
                    pageAt: params['pageAt'],
                    pageOn: params['pageOn'],
                    fromNote: params['fromNote'],
                  ),
        ),
        'drop': _is.MethodConnector(
          name: 'drop',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'topic': _is.ParameterDescription(
              name: 'topic',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['pages'] as _i9w6z8f8.PagesEndpoint).drop(
                session,
                params['token'],
                params['topic'],
              ),
        ),
        'reply': _is.MethodConnector(
          name: 'reply',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'note': _is.ParameterDescription(
              name: 'note',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'markdown': _is.ParameterDescription(
              name: 'markdown',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['pages'] as _i9w6z8f8.PagesEndpoint).reply(
                session,
                params['token'],
                params['note'],
                params['markdown'],
              ),
        ),
        'draft': _is.MethodConnector(
          name: 'draft',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'note': _is.ParameterDescription(
              name: 'note',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'markdown': _is.ParameterDescription(
              name: 'markdown',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['pages'] as _i9w6z8f8.PagesEndpoint).draft(
                session,
                params['token'],
                params['note'],
                params['markdown'],
              ),
        ),
        'openNote': _is.MethodConnector(
          name: 'openNote',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'topic': _is.ParameterDescription(
              name: 'topic',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'on': _is.ParameterDescription(
              name: 'on',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'markdown': _is.ParameterDescription(
              name: 'markdown',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'at': _is.ParameterDescription(
              name: 'at',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['pages'] as _i9w6z8f8.PagesEndpoint).openNote(
                    session,
                    params['token'],
                    params['topic'],
                    params['on'],
                    params['markdown'],
                    at: params['at'],
                  ),
        ),
        'showNote': _is.MethodConnector(
          name: 'showNote',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'note': _is.ParameterDescription(
              name: 'note',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['pages'] as _i9w6z8f8.PagesEndpoint).showNote(
                    session,
                    params['token'],
                    params['note'],
                  ),
        ),
        'listNotes': _is.MethodConnector(
          name: 'listNotes',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'topic': _is.ParameterDescription(
              name: 'topic',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['pages'] as _i9w6z8f8.PagesEndpoint).listNotes(
                    session,
                    params['token'],
                    params['topic'],
                  ),
        ),
        'resolve': _is.MethodConnector(
          name: 'resolve',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'note': _is.ParameterDescription(
              name: 'note',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['pages'] as _i9w6z8f8.PagesEndpoint).resolve(
                    session,
                    params['token'],
                    params['note'],
                  ),
        ),
        'resolveNote': _is.MethodConnector(
          name: 'resolveNote',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'note': _is.ParameterDescription(
              name: 'note',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'sendId': _is.ParameterDescription(
              name: 'sendId',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['pages'] as _i9w6z8f8.PagesEndpoint).resolveNote(
                    session,
                    params['pageId'],
                    params['note'],
                    sendId: params['sendId'],
                  ),
        ),
        'image': _is.MethodConnector(
          name: 'image',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'imageId': _is.ParameterDescription(
              name: 'imageId',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['pages'] as _i9w6z8f8.PagesEndpoint).image(
                session,
                params['pageId'],
                params['imageId'],
              ),
        ),
        'file': _is.MethodConnector(
          name: 'file',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'version': _is.ParameterDescription(
              name: 'version',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'path': _is.ParameterDescription(
              name: 'path',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'hasLetters': _is.ParameterDescription(
              name: 'hasLetters',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['pages'] as _i9w6z8f8.PagesEndpoint).file(
                session,
                params['pageId'],
                params['version'],
                params['path'],
                hasLetters: params['hasLetters'],
              ),
        ),
        'filePart': _is.MethodConnector(
          name: 'filePart',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'version': _is.ParameterDescription(
              name: 'version',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'path': _is.ParameterDescription(
              name: 'path',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'first': _is.ParameterDescription(
              name: 'first',
              type: _is.getType<int?>(),
              nullable: true,
            ),
            'last': _is.ParameterDescription(
              name: 'last',
              type: _is.getType<int?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['pages'] as _i9w6z8f8.PagesEndpoint).filePart(
                    session,
                    params['pageId'],
                    params['version'],
                    params['path'],
                    params['first'],
                    params['last'],
                  ),
        ),
        'picture': _is.MethodConnector(
          name: 'picture',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'version': _is.ParameterDescription(
              name: 'version',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'dark': _is.ParameterDescription(
              name: 'dark',
              type: _is.getType<bool>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['pages'] as _i9w6z8f8.PagesEndpoint).picture(
                    session,
                    params['pageId'],
                    params['version'],
                    params['dark'],
                  ),
        ),
        'style': _is.MethodConnector(
          name: 'style',
          params: {
            'phone': _is.ParameterDescription(
              name: 'phone',
              type: _is.getType<bool>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['pages'] as _i9w6z8f8.PagesEndpoint).style(
                session,
                params['phone'],
              ),
        ),
        'setStyle': _is.MethodConnector(
          name: 'setStyle',
          params: {
            'phone': _is.ParameterDescription(
              name: 'phone',
              type: _is.getType<bool>(),
              nullable: false,
            ),
            'style': _is.ParameterDescription(
              name: 'style',
              type: _is.getType<_izv4c110.PagesStyle>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['pages'] as _i9w6z8f8.PagesEndpoint).setStyle(
                    session,
                    params['phone'],
                    params['style'],
                  ),
        ),
        'block': _is.MethodConnector(
          name: 'block',
          params: {
            'markdown': _is.ParameterDescription(
              name: 'markdown',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'from': _is.ParameterDescription(
              name: 'from',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'to': _is.ParameterDescription(
              name: 'to',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'item': _is.ParameterDescription(
              name: 'item',
              type: _is.getType<bool>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['pages'] as _i9w6z8f8.PagesEndpoint).block(
                session,
                params['markdown'],
                params['from'],
                params['to'],
                params['item'],
              ),
        ),
        'save': _is.MethodConnector(
          name: 'save',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'version': _is.ParameterDescription(
              name: 'version',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'changes': _is.ParameterDescription(
              name: 'changes',
              type: _is.getType<List<_i5yo7ogr.MarkdownChange>>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['pages'] as _i9w6z8f8.PagesEndpoint).save(
                session,
                params['pageId'],
                params['version'],
                params['changes'],
              ),
        ),
        'note': _is.MethodConnector(
          name: 'note',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'version': _is.ParameterDescription(
              name: 'version',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'path': _is.ParameterDescription(
              name: 'path',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'element': _is.ParameterDescription(
              name: 'element',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'address': _is.ParameterDescription(
              name: 'address',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'text': _is.ParameterDescription(
              name: 'text',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'images': _is.ParameterDescription(
              name: 'images',
              type: _is.getType<List<_iq5rt0mt.ChatImage>?>(),
              nullable: true,
            ),
            'chips': _is.ParameterDescription(
              name: 'chips',
              type: _is.getType<List<_ihhibz0x.MessageChip>?>(),
              nullable: true,
            ),
            'words': _is.ParameterDescription(
              name: 'words',
              type: _is.getType<_i4vdkbz7.QuotedWords?>(),
              nullable: true,
            ),
            'sendId': _is.ParameterDescription(
              name: 'sendId',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'box': _is.ParameterDescription(
              name: 'box',
              type: _is.getType<_i7b1k3mo.DraftPlace?>(),
              nullable: true,
            ),
            'keepsDraft': _is.ParameterDescription(
              name: 'keepsDraft',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
            'takes': _is.ParameterDescription(
              name: 'takes',
              type: _is.getType<int?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['pages'] as _i9w6z8f8.PagesEndpoint).note(
                session,
                params['pageId'],
                params['version'],
                params['path'],
                params['element'],
                params['address'],
                params['text'],
                images: params['images'],
                chips: params['chips'],
                words: params['words'],
                sendId: params['sendId'],
                box: params['box'],
                keepsDraft: params['keepsDraft'],
                takes: params['takes'],
              ),
        ),
        'write': _is.MethodConnector(
          name: 'write',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'note': _is.ParameterDescription(
              name: 'note',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'text': _is.ParameterDescription(
              name: 'text',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'images': _is.ParameterDescription(
              name: 'images',
              type: _is.getType<List<_iq5rt0mt.ChatImage>?>(),
              nullable: true,
            ),
            'chips': _is.ParameterDescription(
              name: 'chips',
              type: _is.getType<List<_ihhibz0x.MessageChip>?>(),
              nullable: true,
            ),
            'sendId': _is.ParameterDescription(
              name: 'sendId',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'box': _is.ParameterDescription(
              name: 'box',
              type: _is.getType<_i7b1k3mo.DraftPlace?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['pages'] as _i9w6z8f8.PagesEndpoint).write(
                session,
                params['pageId'],
                params['note'],
                params['text'],
                images: params['images'],
                chips: params['chips'],
                sendId: params['sendId'],
                box: params['box'],
              ),
        ),
        'setNotes': _is.MethodConnector(
          name: 'setNotes',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'notes': _is.ParameterDescription(
              name: 'notes',
              type: _is.getType<_if0v2oxw.PageNotes>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['pages'] as _i9w6z8f8.PagesEndpoint).setNotes(
                    session,
                    params['pageId'],
                    params['notes'],
                  ),
        ),
        'setNotesLine': _is.MethodConnector(
          name: 'setNotesLine',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'line': _is.ParameterDescription(
              name: 'line',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['pages'] as _i9w6z8f8.PagesEndpoint).setNotesLine(
                    session,
                    params['pageId'],
                    params['line'],
                  ),
        ),
        'sendNotes': _is.MethodConnector(
          name: 'sendNotes',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['pages'] as _i9w6z8f8.PagesEndpoint).sendNotes(
                    session,
                    params['pageId'],
                  ),
        ),
        'delete': _is.MethodConnector(
          name: 'delete',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'note': _is.ParameterDescription(
              name: 'note',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['pages'] as _i9w6z8f8.PagesEndpoint).delete(
                session,
                params['pageId'],
                params['note'],
              ),
        ),
        'edit': _is.MethodConnector(
          name: 'edit',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'note': _is.ParameterDescription(
              name: 'note',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'text': _is.ParameterDescription(
              name: 'text',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'images': _is.ParameterDescription(
              name: 'images',
              type: _is.getType<List<_iq5rt0mt.ChatImage>?>(),
              nullable: true,
            ),
            'chips': _is.ParameterDescription(
              name: 'chips',
              type: _is.getType<List<_ihhibz0x.MessageChip>?>(),
              nullable: true,
            ),
            'sendId': _is.ParameterDescription(
              name: 'sendId',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'box': _is.ParameterDescription(
              name: 'box',
              type: _is.getType<_i7b1k3mo.DraftPlace?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['pages'] as _i9w6z8f8.PagesEndpoint).edit(
                session,
                params['pageId'],
                params['note'],
                params['text'],
                images: params['images'],
                chips: params['chips'],
                sendId: params['sendId'],
                box: params['box'],
              ),
        ),
        'seen': _is.MethodConnector(
          name: 'seen',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'version': _is.ParameterDescription(
              name: 'version',
              type: _is.getType<int?>(),
              nullable: true,
            ),
            'upTo': _is.ParameterDescription(
              name: 'upTo',
              type: _is.getType<int?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['pages'] as _i9w6z8f8.PagesEndpoint).seen(
                session,
                params['pageId'],
                version: params['version'],
                upTo: params['upTo'],
              ),
        ),
        'read': _is.MethodConnector(
          name: 'read',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'note': _is.ParameterDescription(
              name: 'note',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'upTo': _is.ParameterDescription(
              name: 'upTo',
              type: _is.getType<int?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['pages'] as _i9w6z8f8.PagesEndpoint).read(
                session,
                params['pageId'],
                params['note'],
                upTo: params['upTo'],
              ),
        ),
        'watch': _is.MethodStreamConnector(
          name: 'watch',
          params: {
            'holdsNone': _is.ParameterDescription(
              name: 'holdsNone',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
            'issues': _is.ParameterDescription(
              name: 'issues',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
          },
          streamParams: {},
          returnType: _is.MethodStreamReturnType.streamType,
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
                Map<String, Stream> streamParams,
              ) => (endpoints['pages'] as _i9w6z8f8.PagesEndpoint).watch(
                session,
                holdsNone: params['holdsNone'],
                issues: params['issues'],
              ),
        ),
        'get': _is.MethodStreamConnector(
          name: 'get',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'version': _is.ParameterDescription(
              name: 'version',
              type: _is.getType<int?>(),
              nullable: true,
            ),
          },
          streamParams: {},
          returnType: _is.MethodStreamReturnType.streamType,
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
                Map<String, Stream> streamParams,
              ) => (endpoints['pages'] as _i9w6z8f8.PagesEndpoint).get(
                session,
                params['pageId'],
                params['version'],
              ),
        ),
      },
    );
    connectors['pairing'] = _is.EndpointConnector(
      name: 'pairing',
      endpoint: endpoints['pairing']!,
      methodConnectors: {
        'claimWithKeys': _is.MethodConnector(
          name: 'claimWithKeys',
          params: {
            'platform': _is.ParameterDescription(
              name: 'platform',
              type: _is.getType<_i1330vsi.DevicePlatform>(),
              nullable: false,
            ),
            'code': _is.ParameterDescription(
              name: 'code',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'endpointId': _is.ParameterDescription(
              name: 'endpointId',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'model': _is.ParameterDescription(
              name: 'model',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'secret': _is.ParameterDescription(
              name: 'secret',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['pairing'] as _iku2870h.PairingEndpoint)
                  .claimWithKeys(
                    session,
                    params['platform'],
                    params['code'],
                    endpointId: params['endpointId'],
                    model: params['model'],
                    secret: params['secret'],
                  ),
        ),
        'claimInstead': _is.MethodConnector(
          name: 'claimInstead',
          params: {
            'platform': _is.ParameterDescription(
              name: 'platform',
              type: _is.getType<_i1330vsi.DevicePlatform>(),
              nullable: false,
            ),
            'secret': _is.ParameterDescription(
              name: 'secret',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['pairing'] as _iku2870h.PairingEndpoint)
                  .claimInstead(
                    session,
                    params['platform'],
                    secret: params['secret'],
                  ),
        ),
        'reset': _is.MethodConnector(
          name: 'reset',
          params: {},
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['pairing'] as _iku2870h.PairingEndpoint)
                  .reset(session),
        ),
        'unpair': _is.MethodConnector(
          name: 'unpair',
          params: {
            'phone': _is.ParameterDescription(
              name: 'phone',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['pairing'] as _iku2870h.PairingEndpoint).unpair(
                    session,
                    params['phone'],
                  ),
        ),
        'leave': _is.MethodConnector(
          name: 'leave',
          params: {},
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['pairing'] as _iku2870h.PairingEndpoint)
                  .leave(session),
        ),
        'pairPhone': _is.MethodStreamConnector(
          name: 'pairPhone',
          params: {},
          streamParams: {},
          returnType: _is.MethodStreamReturnType.streamType,
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
                Map<String, Stream> streamParams,
              ) => (endpoints['pairing'] as _iku2870h.PairingEndpoint)
                  .pairPhone(session),
        ),
        'phones': _is.MethodStreamConnector(
          name: 'phones',
          params: {},
          streamParams: {},
          returnType: _is.MethodStreamReturnType.streamType,
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
                Map<String, Stream> streamParams,
              ) => (endpoints['pairing'] as _iku2870h.PairingEndpoint).phones(
                session,
              ),
        ),
        'watch': _is.MethodStreamConnector(
          name: 'watch',
          params: {
            'pushTarget': _is.ParameterDescription(
              name: 'pushTarget',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'model': _is.ParameterDescription(
              name: 'model',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'byKey': _is.ParameterDescription(
              name: 'byKey',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
          },
          streamParams: {},
          returnType: _is.MethodStreamReturnType.streamType,
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
                Map<String, Stream> streamParams,
              ) => (endpoints['pairing'] as _iku2870h.PairingEndpoint).watch(
                session,
                params['pushTarget'],
                model: params['model'],
                byKey: params['byKey'],
              ),
        ),
      },
    );
    connectors['notes'] = _is.EndpointConnector(
      name: 'notes',
      endpoint: endpoints['notes']!,
      methodConnectors: {
        'list': _is.MethodConnector(
          name: 'list',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['notes'] as _ihmy47b3.NotesEndpoint).list(
                session,
                params['projectId'],
              ),
        ),
        'save': _is.MethodConnector(
          name: 'save',
          params: {
            'note': _is.ParameterDescription(
              name: 'note',
              type: _is.getType<_i0g739lz.NoteView>(),
              nullable: false,
            ),
            'images': _is.ParameterDescription(
              name: 'images',
              type: _is.getType<List<_iq5rt0mt.ChatImage>?>(),
              nullable: true,
            ),
            'box': _is.ParameterDescription(
              name: 'box',
              type: _is.getType<_i7b1k3mo.DraftPlace?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['notes'] as _ihmy47b3.NotesEndpoint).save(
                session,
                params['note'],
                images: params['images'],
                box: params['box'],
              ),
        ),
        'setTitle': _is.MethodConnector(
          name: 'setTitle',
          params: {
            'id': _is.ParameterDescription(
              name: 'id',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'title': _is.ParameterDescription(
              name: 'title',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'box': _is.ParameterDescription(
              name: 'box',
              type: _is.getType<_i7b1k3mo.DraftPlace?>(),
              nullable: true,
            ),
            'typedAgo': _is.ParameterDescription(
              name: 'typedAgo',
              type: _is.getType<Duration?>(),
              nullable: true,
            ),
            'typedOver': _is.ParameterDescription(
              name: 'typedOver',
              type: _is.getType<int?>(),
              nullable: true,
            ),
            'write': _is.ParameterDescription(
              name: 'write',
              type: _is.getType<_iu6obcrp.DraftWrite?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['notes'] as _ihmy47b3.NotesEndpoint).setTitle(
                    session,
                    params['id'],
                    params['projectId'],
                    params['title'],
                    box: params['box'],
                    typedAgo: params['typedAgo'],
                    typedOver: params['typedOver'],
                    write: params['write'],
                  ),
        ),
        'setWords': _is.MethodConnector(
          name: 'setWords',
          params: {
            'id': _is.ParameterDescription(
              name: 'id',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'words': _is.ParameterDescription(
              name: 'words',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'places': _is.ParameterDescription(
              name: 'places',
              type: _is.getType<List<_ivib2mdu.NotePlace>?>(),
              nullable: true,
            ),
            'chips': _is.ParameterDescription(
              name: 'chips',
              type: _is.getType<List<_ihhibz0x.MessageChip>?>(),
              nullable: true,
            ),
            'box': _is.ParameterDescription(
              name: 'box',
              type: _is.getType<_i7b1k3mo.DraftPlace?>(),
              nullable: true,
            ),
            'typedAgo': _is.ParameterDescription(
              name: 'typedAgo',
              type: _is.getType<Duration?>(),
              nullable: true,
            ),
            'typedOver': _is.ParameterDescription(
              name: 'typedOver',
              type: _is.getType<int?>(),
              nullable: true,
            ),
            'write': _is.ParameterDescription(
              name: 'write',
              type: _is.getType<_iu6obcrp.DraftWrite?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['notes'] as _ihmy47b3.NotesEndpoint).setWords(
                    session,
                    params['id'],
                    params['projectId'],
                    params['words'],
                    places: params['places'],
                    chips: params['chips'],
                    box: params['box'],
                    typedAgo: params['typedAgo'],
                    typedOver: params['typedOver'],
                    write: params['write'],
                  ),
        ),
        'addPicture': _is.MethodConnector(
          name: 'addPicture',
          params: {
            'id': _is.ParameterDescription(
              name: 'id',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'placement': _is.ParameterDescription(
              name: 'placement',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'image': _is.ParameterDescription(
              name: 'image',
              type: _is.getType<_iq5rt0mt.ChatImage>(),
              nullable: false,
            ),
            'after': _is.ParameterDescription(
              name: 'after',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'box': _is.ParameterDescription(
              name: 'box',
              type: _is.getType<_i7b1k3mo.DraftPlace?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['notes'] as _ihmy47b3.NotesEndpoint).addPicture(
                    session,
                    params['id'],
                    params['projectId'],
                    params['placement'],
                    params['image'],
                    after: params['after'],
                    box: params['box'],
                  ),
        ),
        'takePicture': _is.MethodConnector(
          name: 'takePicture',
          params: {
            'id': _is.ParameterDescription(
              name: 'id',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'placement': _is.ParameterDescription(
              name: 'placement',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['notes'] as _ihmy47b3.NotesEndpoint).takePicture(
                    session,
                    params['id'],
                    params['placement'],
                  ),
        ),
        'delete': _is.MethodConnector(
          name: 'delete',
          params: {
            'id': _is.ParameterDescription(
              name: 'id',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['notes'] as _ihmy47b3.NotesEndpoint).delete(
                session,
                params['id'],
              ),
        ),
        'move': _is.MethodConnector(
          name: 'move',
          params: {
            'id': _is.ParameterDescription(
              name: 'id',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['notes'] as _ihmy47b3.NotesEndpoint).move(
                session,
                params['id'],
                params['projectId'],
              ),
        ),
        'postIssue': _is.MethodConnector(
          name: 'postIssue',
          params: {
            'noteId': _is.ParameterDescription(
              name: 'noteId',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'title': _is.ParameterDescription(
              name: 'title',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'body': _is.ParameterDescription(
              name: 'body',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'sendId': _is.ParameterDescription(
              name: 'sendId',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'holdsPictures': _is.ParameterDescription(
              name: 'holdsPictures',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['notes'] as _ihmy47b3.NotesEndpoint).postIssue(
                    session,
                    params['noteId'],
                    params['title'],
                    params['body'],
                    sendId: params['sendId'],
                    holdsPictures: params['holdsPictures'],
                  ),
        ),
        'image': _is.MethodConnector(
          name: 'image',
          params: {
            'noteId': _is.ParameterDescription(
              name: 'noteId',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'imageId': _is.ParameterDescription(
              name: 'imageId',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['notes'] as _ihmy47b3.NotesEndpoint).image(
                session,
                params['noteId'],
                params['imageId'],
              ),
        ),
      },
    );
    connectors['projects'] = _is.EndpointConnector(
      name: 'projects',
      endpoint: endpoints['projects']!,
      methodConnectors: {
        'list': _is.MethodConnector(
          name: 'list',
          params: {},
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['projects'] as _ip2j6v1h.ProjectsEndpoint)
                  .list(session),
        ),
        'gitHubWords': _is.MethodConnector(
          name: 'gitHubWords',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'words': _is.ParameterDescription(
              name: 'words',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['projects'] as _ip2j6v1h.ProjectsEndpoint)
                  .gitHubWords(
                    session,
                    params['projectId'],
                    params['words'],
                  ),
        ),
        'homeFolders': _is.MethodConnector(
          name: 'homeFolders',
          params: {},
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['projects'] as _ip2j6v1h.ProjectsEndpoint)
                  .homeFolders(session),
        ),
        'make': _is.MethodConnector(
          name: 'make',
          params: {
            'folder': _is.ParameterDescription(
              name: 'folder',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'color': _is.ParameterDescription(
              name: 'color',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'makeFolder': _is.ParameterDescription(
              name: 'makeFolder',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['projects'] as _ip2j6v1h.ProjectsEndpoint).make(
                    session,
                    params['folder'],
                    params['name'],
                    color: params['color'],
                    makeFolder: params['makeFolder'],
                  ),
        ),
        'setColor': _is.MethodConnector(
          name: 'setColor',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'color': _is.ParameterDescription(
              name: 'color',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['projects'] as _ip2j6v1h.ProjectsEndpoint)
                  .setColor(
                    session,
                    params['projectId'],
                    params['color'],
                  ),
        ),
        'openPulls': _is.MethodConnector(
          name: 'openPulls',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['projects'] as _ip2j6v1h.ProjectsEndpoint)
                  .openPulls(
                    session,
                    params['projectId'],
                  ),
        ),
        'pickGitHub': _is.MethodConnector(
          name: 'pickGitHub',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'repository': _is.ParameterDescription(
              name: 'repository',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['projects'] as _ip2j6v1h.ProjectsEndpoint)
                  .pickGitHub(
                    session,
                    params['projectId'],
                    params['repository'],
                  ),
        ),
        'rename': _is.MethodConnector(
          name: 'rename',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['projects'] as _ip2j6v1h.ProjectsEndpoint).rename(
                    session,
                    params['projectId'],
                    params['name'],
                  ),
        ),
        'archive': _is.MethodConnector(
          name: 'archive',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['projects'] as _ip2j6v1h.ProjectsEndpoint).archive(
                    session,
                    params['projectId'],
                  ),
        ),
        'reopen': _is.MethodConnector(
          name: 'reopen',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['projects'] as _ip2j6v1h.ProjectsEndpoint).reopen(
                    session,
                    params['projectId'],
                  ),
        ),
        'deletion': _is.MethodConnector(
          name: 'deletion',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['projects'] as _ip2j6v1h.ProjectsEndpoint)
                  .deletion(
                    session,
                    params['projectId'],
                  ),
        ),
        'delete': _is.MethodConnector(
          name: 'delete',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['projects'] as _ip2j6v1h.ProjectsEndpoint).delete(
                    session,
                    params['projectId'],
                  ),
        ),
        'folderFits': _is.MethodConnector(
          name: 'folderFits',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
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
              ) async => (endpoints['projects'] as _ip2j6v1h.ProjectsEndpoint)
                  .folderFits(
                    session,
                    params['projectId'],
                    params['folder'],
                  ),
        ),
        'pointAt': _is.MethodConnector(
          name: 'pointAt',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'folder': _is.ParameterDescription(
              name: 'folder',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'yes': _is.ParameterDescription(
              name: 'yes',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['projects'] as _ip2j6v1h.ProjectsEndpoint).pointAt(
                    session,
                    params['projectId'],
                    params['folder'],
                    yes: params['yes'],
                  ),
        ),
        'archiveByAgent': _is.MethodConnector(
          name: 'archiveByAgent',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'project': _is.ParameterDescription(
              name: 'project',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['projects'] as _ip2j6v1h.ProjectsEndpoint)
                  .archiveByAgent(
                    session,
                    params['token'],
                    params['project'],
                  ),
        ),
        'reopenByAgent': _is.MethodConnector(
          name: 'reopenByAgent',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'project': _is.ParameterDescription(
              name: 'project',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['projects'] as _ip2j6v1h.ProjectsEndpoint)
                  .reopenByAgent(
                    session,
                    params['token'],
                    params['project'],
                  ),
        ),
        'deleteByAgent': _is.MethodConnector(
          name: 'deleteByAgent',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'project': _is.ParameterDescription(
              name: 'project',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['projects'] as _ip2j6v1h.ProjectsEndpoint)
                  .deleteByAgent(
                    session,
                    params['token'],
                    params['project'],
                  ),
        ),
        'folders': _is.MethodConnector(
          name: 'folders',
          params: {},
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['projects'] as _ip2j6v1h.ProjectsEndpoint)
                  .folders(session),
        ),
        'makeByAgent': _is.MethodConnector(
          name: 'makeByAgent',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'folder': _is.ParameterDescription(
              name: 'folder',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['projects'] as _ip2j6v1h.ProjectsEndpoint)
                  .makeByAgent(
                    session,
                    params['token'],
                    params['folder'],
                    params['name'],
                  ),
        ),
        'renameByAgent': _is.MethodConnector(
          name: 'renameByAgent',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'project': _is.ParameterDescription(
              name: 'project',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['projects'] as _ip2j6v1h.ProjectsEndpoint)
                  .renameByAgent(
                    session,
                    params['token'],
                    params['project'],
                    params['name'],
                  ),
        ),
        'colourByAgent': _is.MethodConnector(
          name: 'colourByAgent',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'project': _is.ParameterDescription(
              name: 'project',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'colour': _is.ParameterDescription(
              name: 'colour',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['projects'] as _ip2j6v1h.ProjectsEndpoint)
                  .colourByAgent(
                    session,
                    params['token'],
                    params['project'],
                    params['colour'],
                  ),
        ),
        'noteByAgent': _is.MethodConnector(
          name: 'noteByAgent',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'project': _is.ParameterDescription(
              name: 'project',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'markdown': _is.ParameterDescription(
              name: 'markdown',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['projects'] as _ip2j6v1h.ProjectsEndpoint)
                  .noteByAgent(
                    session,
                    params['token'],
                    params['project'],
                    params['markdown'],
                  ),
        ),
        'folderHere': _is.MethodConnector(
          name: 'folderHere',
          params: {
            'typed': _is.ParameterDescription(
              name: 'typed',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['projects'] as _ip2j6v1h.ProjectsEndpoint)
                  .folderHere(
                    session,
                    params['typed'],
                  ),
        ),
        'complete': _is.MethodConnector(
          name: 'complete',
          params: {
            'typed': _is.ParameterDescription(
              name: 'typed',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['projects'] as _ip2j6v1h.ProjectsEndpoint)
                  .complete(
                    session,
                    params['typed'],
                  ),
        ),
        'watchArtifacts': _is.MethodStreamConnector(
          name: 'watchArtifacts',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'cards': _is.ParameterDescription(
              name: 'cards',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
          },
          streamParams: {},
          returnType: _is.MethodStreamReturnType.streamType,
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
                Map<String, Stream> streamParams,
              ) => (endpoints['projects'] as _ip2j6v1h.ProjectsEndpoint)
                  .watchArtifacts(
                    session,
                    params['projectId'],
                    cards: params['cards'],
                  ),
        ),
        'watchNumbers': _is.MethodStreamConnector(
          name: 'watchNumbers',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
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
              ) => (endpoints['projects'] as _ip2j6v1h.ProjectsEndpoint)
                  .watchNumbers(
                    session,
                    params['projectId'],
                  ),
        ),
        'watch': _is.MethodStreamConnector(
          name: 'watch',
          params: {},
          streamParams: {},
          returnType: _is.MethodStreamReturnType.streamType,
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
                Map<String, Stream> streamParams,
              ) => (endpoints['projects'] as _ip2j6v1h.ProjectsEndpoint).watch(
                session,
              ),
        ),
      },
    );
    connectors['reviews'] = _is.EndpointConnector(
      name: 'reviews',
      endpoint: endpoints['reviews']!,
      methodConnectors: {
        'open': _is.MethodConnector(
          name: 'open',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint).open(
                    session,
                    params['chatId'],
                  ),
        ),
        'reopen': _is.MethodConnector(
          name: 'reopen',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint).reopen(
                    session,
                    params['pageId'],
                  ),
        ),
        'openPull': _is.MethodConnector(
          name: 'openPull',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'number': _is.ParameterDescription(
              name: 'number',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint).openPull(
                    session,
                    params['projectId'],
                    params['number'],
                  ),
        ),
        'setAsk': _is.MethodConnector(
          name: 'setAsk',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'ask': _is.ParameterDescription(
              name: 'ask',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint).setAsk(
                    session,
                    params['pageId'],
                    params['ask'],
                  ),
        ),
        'giveTo': _is.MethodConnector(
          name: 'giveTo',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'ask': _is.ParameterDescription(
              name: 'ask',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'keepAsk': _is.ParameterDescription(
              name: 'keepAsk',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
            'chips': _is.ParameterDescription(
              name: 'chips',
              type: _is.getType<List<_ihhibz0x.MessageChip>?>(),
              nullable: true,
            ),
            'sendId': _is.ParameterDescription(
              name: 'sendId',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'box': _is.ParameterDescription(
              name: 'box',
              type: _is.getType<_i7b1k3mo.DraftPlace?>(),
              nullable: true,
            ),
            'check': _is.ParameterDescription(
              name: 'check',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint).giveTo(
                    session,
                    params['pageId'],
                    params['chatId'],
                    params['ask'],
                    keepAsk: params['keepAsk'],
                    chips: params['chips'],
                    sendId: params['sendId'],
                    box: params['box'],
                    check: params['check'],
                  ),
        ),
        'startReviewer': _is.MethodConnector(
          name: 'startReviewer',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'request': _is.ParameterDescription(
              name: 'request',
              type: _is.getType<_iu2qilf2.LaunchRequest>(),
              nullable: false,
            ),
            'keepAsk': _is.ParameterDescription(
              name: 'keepAsk',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
            'sendId': _is.ParameterDescription(
              name: 'sendId',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'box': _is.ParameterDescription(
              name: 'box',
              type: _is.getType<_i7b1k3mo.DraftPlace?>(),
              nullable: true,
            ),
            'check': _is.ParameterDescription(
              name: 'check',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint)
                  .startReviewer(
                    session,
                    params['pageId'],
                    params['request'],
                    keepAsk: params['keepAsk'],
                    sendId: params['sendId'],
                    box: params['box'],
                    check: params['check'],
                  ),
        ),
        'takeBack': _is.MethodConnector(
          name: 'takeBack',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint).takeBack(
                    session,
                    params['pageId'],
                  ),
        ),
        'openFor': _is.MethodConnector(
          name: 'openFor',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'url': _is.ParameterDescription(
              name: 'url',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'cwd': _is.ParameterDescription(
              name: 'cwd',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'branch': _is.ParameterDescription(
              name: 'branch',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'repo': _is.ParameterDescription(
              name: 'repo',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'base': _is.ParameterDescription(
              name: 'base',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint).openFor(
                    session,
                    params['token'],
                    params['url'],
                    cwd: params['cwd'],
                    branch: params['branch'],
                    repo: params['repo'],
                    base: params['base'],
                  ),
        ),
        'closeFor': _is.MethodConnector(
          name: 'closeFor',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'topic': _is.ParameterDescription(
              name: 'topic',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint).closeFor(
                    session,
                    params['token'],
                    params['topic'],
                  ),
        ),
        'checkLines': _is.MethodConnector(
          name: 'checkLines',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'check': _is.ParameterDescription(
              name: 'check',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'from': _is.ParameterDescription(
              name: 'from',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'to': _is.ParameterDescription(
              name: 'to',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint)
                  .checkLines(
                    session,
                    params['pageId'],
                    params['check'],
                    params['from'],
                    params['to'],
                  ),
        ),
        'checkFind': _is.MethodConnector(
          name: 'checkFind',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'check': _is.ParameterDescription(
              name: 'check',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'words': _is.ParameterDescription(
              name: 'words',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint).checkFind(
                    session,
                    params['pageId'],
                    params['check'],
                    params['words'],
                  ),
        ),
        'checkFiles': _is.MethodConnector(
          name: 'checkFiles',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'check': _is.ParameterDescription(
              name: 'check',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'paths': _is.ParameterDescription(
              name: 'paths',
              type: _is.getType<List<String>>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint)
                  .checkFiles(
                    session,
                    params['pageId'],
                    params['check'],
                    params['paths'],
                  ),
        ),
        'opened': _is.MethodConnector(
          name: 'opened',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint).opened(
                    session,
                    params['pageId'],
                  ),
        ),
        'seenGitHub': _is.MethodConnector(
          name: 'seenGitHub',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'upTo': _is.ParameterDescription(
              name: 'upTo',
              type: _is.getType<DateTime>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint)
                  .seenGitHub(
                    session,
                    params['pageId'],
                    params['upTo'],
                  ),
        ),
        'mark': _is.MethodConnector(
          name: 'mark',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'changes': _is.ParameterDescription(
              name: 'changes',
              type: _is.getType<List<String>>(),
              nullable: false,
            ),
            'marked': _is.ParameterDescription(
              name: 'marked',
              type: _is.getType<bool>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint).mark(
                    session,
                    params['pageId'],
                    params['changes'],
                    params['marked'],
                  ),
        ),
        'markFile': _is.MethodConnector(
          name: 'markFile',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'path': _is.ParameterDescription(
              name: 'path',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'marked': _is.ParameterDescription(
              name: 'marked',
              type: _is.getType<bool>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint).markFile(
                    session,
                    params['pageId'],
                    params['path'],
                    params['marked'],
                  ),
        ),
        'markCommit': _is.MethodConnector(
          name: 'markCommit',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'sha': _is.ParameterDescription(
              name: 'sha',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'marked': _is.ParameterDescription(
              name: 'marked',
              type: _is.getType<bool>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint)
                  .markCommit(
                    session,
                    params['pageId'],
                    params['sha'],
                    params['marked'],
                  ),
        ),
        'markTests': _is.MethodConnector(
          name: 'markTests',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'path': _is.ParameterDescription(
              name: 'path',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'calls': _is.ParameterDescription(
              name: 'calls',
              type: _is.getType<List<String>>(),
              nullable: false,
            ),
            'marked': _is.ParameterDescription(
              name: 'marked',
              type: _is.getType<bool>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint).markTests(
                    session,
                    params['pageId'],
                    params['path'],
                    params['calls'],
                    params['marked'],
                  ),
        ),
        'prepareAgain': _is.MethodConnector(
          name: 'prepareAgain',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint)
                  .prepareAgain(
                    session,
                    params['pageId'],
                  ),
        ),
        'prepare': _is.MethodConnector(
          name: 'prepare',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint).prepare(
                    session,
                    params['pageId'],
                  ),
        ),
        'tests': _is.MethodConnector(
          name: 'tests',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint).tests(
                    session,
                    params['pageId'],
                  ),
        ),
        'commitDiff': _is.MethodConnector(
          name: 'commitDiff',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'commit': _is.ParameterDescription(
              name: 'commit',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'path': _is.ParameterDescription(
              name: 'path',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint)
                  .commitDiff(
                    session,
                    params['pageId'],
                    params['commit'],
                    path: params['path'],
                  ),
        ),
        'seen': _is.MethodConnector(
          name: 'seen',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'folder': _is.ParameterDescription(
              name: 'folder',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'heads': _is.ParameterDescription(
              name: 'heads',
              type: _is.getType<Map<String, String>?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint).seen(
                    session,
                    params['pageId'],
                    folder: params['folder'],
                    heads: params['heads'],
                  ),
        ),
        'definition': _is.MethodConnector(
          name: 'definition',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'path': _is.ParameterDescription(
              name: 'path',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'side': _is.ParameterDescription(
              name: 'side',
              type: _is.getType<_ikbun945.ReviewSide>(),
              nullable: false,
            ),
            'line': _is.ParameterDescription(
              name: 'line',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'start': _is.ParameterDescription(
              name: 'start',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'ahead': _is.ParameterDescription(
              name: 'ahead',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint)
                  .definition(
                    session,
                    params['pageId'],
                    params['path'],
                    params['side'],
                    params['line'],
                    params['start'],
                    ahead: params['ahead'],
                  ),
        ),
        'usages': _is.MethodConnector(
          name: 'usages',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'path': _is.ParameterDescription(
              name: 'path',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'side': _is.ParameterDescription(
              name: 'side',
              type: _is.getType<_ikbun945.ReviewSide>(),
              nullable: false,
            ),
            'line': _is.ParameterDescription(
              name: 'line',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'start': _is.ParameterDescription(
              name: 'start',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint).usages(
                    session,
                    params['pageId'],
                    params['path'],
                    params['side'],
                    params['line'],
                    params['start'],
                  ),
        ),
        'implementations': _is.MethodConnector(
          name: 'implementations',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'path': _is.ParameterDescription(
              name: 'path',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'side': _is.ParameterDescription(
              name: 'side',
              type: _is.getType<_ikbun945.ReviewSide>(),
              nullable: false,
            ),
            'line': _is.ParameterDescription(
              name: 'line',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'start': _is.ParameterDescription(
              name: 'start',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint)
                  .implementations(
                    session,
                    params['pageId'],
                    params['path'],
                    params['side'],
                    params['line'],
                    params['start'],
                  ),
        ),
        'places': _is.MethodConnector(
          name: 'places',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'path': _is.ParameterDescription(
              name: 'path',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'side': _is.ParameterDescription(
              name: 'side',
              type: _is.getType<_ikbun945.ReviewSide>(),
              nullable: false,
            ),
            'line': _is.ParameterDescription(
              name: 'line',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'start': _is.ParameterDescription(
              name: 'start',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'ahead': _is.ParameterDescription(
              name: 'ahead',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint).places(
                    session,
                    params['pageId'],
                    params['path'],
                    params['side'],
                    params['line'],
                    params['start'],
                    ahead: params['ahead'],
                  ),
        ),
        'symbolsNamed': _is.MethodConnector(
          name: 'symbolsNamed',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'words': _is.ParameterDescription(
              name: 'words',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'ahead': _is.ParameterDescription(
              name: 'ahead',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'folder': _is.ParameterDescription(
              name: 'folder',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint)
                  .symbolsNamed(
                    session,
                    params['pageId'],
                    params['words'],
                    ahead: params['ahead'],
                    folder: params['folder'],
                  ),
        ),
        'hover': _is.MethodConnector(
          name: 'hover',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'path': _is.ParameterDescription(
              name: 'path',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'side': _is.ParameterDescription(
              name: 'side',
              type: _is.getType<_ikbun945.ReviewSide>(),
              nullable: false,
            ),
            'line': _is.ParameterDescription(
              name: 'line',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'start': _is.ParameterDescription(
              name: 'start',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'ahead': _is.ParameterDescription(
              name: 'ahead',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
            'commit': _is.ParameterDescription(
              name: 'commit',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint).hover(
                    session,
                    params['pageId'],
                    params['path'],
                    params['side'],
                    params['line'],
                    params['start'],
                    ahead: params['ahead'],
                    commit: params['commit'],
                  ),
        ),
        'changes': _is.MethodConnector(
          name: 'changes',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'path': _is.ParameterDescription(
              name: 'path',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'bare': _is.ParameterDescription(
              name: 'bare',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint).changes(
                    session,
                    params['pageId'],
                    params['path'],
                    bare: params['bare'],
                  ),
        ),
        'changeCommits': _is.MethodConnector(
          name: 'changeCommits',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'path': _is.ParameterDescription(
              name: 'path',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint)
                  .changeCommits(
                    session,
                    params['pageId'],
                    params['path'],
                  ),
        ),
        'commitChanges': _is.MethodConnector(
          name: 'commitChanges',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'commits': _is.ParameterDescription(
              name: 'commits',
              type: _is.getType<List<String>>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint)
                  .commitChanges(
                    session,
                    params['pageId'],
                    params['commits'],
                  ),
        ),
        'lines': _is.MethodConnector(
          name: 'lines',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'path': _is.ParameterDescription(
              name: 'path',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'side': _is.ParameterDescription(
              name: 'side',
              type: _is.getType<_ikbun945.ReviewSide>(),
              nullable: false,
            ),
            'from': _is.ParameterDescription(
              name: 'from',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'to': _is.ParameterDescription(
              name: 'to',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint).lines(
                    session,
                    params['pageId'],
                    params['path'],
                    params['side'],
                    params['from'],
                    params['to'],
                  ),
        ),
        'texts': _is.MethodConnector(
          name: 'texts',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'blobs': _is.ParameterDescription(
              name: 'blobs',
              type: _is.getType<List<String>>(),
              nullable: false,
            ),
            'commit': _is.ParameterDescription(
              name: 'commit',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint).texts(
                    session,
                    params['pageId'],
                    params['blobs'],
                    commit: params['commit'],
                  ),
        ),
        'linked': _is.MethodConnector(
          name: 'linked',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'from': _is.ParameterDescription(
              name: 'from',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'at': _is.ParameterDescription(
              name: 'at',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'address': _is.ParameterDescription(
              name: 'address',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint).linked(
                    session,
                    params['pageId'],
                    params['from'],
                    params['at'],
                    params['address'],
                  ),
        ),
        'picture': _is.MethodConnector(
          name: 'picture',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'from': _is.ParameterDescription(
              name: 'from',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'at': _is.ParameterDescription(
              name: 'at',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'address': _is.ParameterDescription(
              name: 'address',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'has': _is.ParameterDescription(
              name: 'has',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint).picture(
                    session,
                    params['pageId'],
                    params['from'],
                    params['at'],
                    params['address'],
                    has: params['has'],
                  ),
        ),
        'code': _is.MethodConnector(
          name: 'code',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'path': _is.ParameterDescription(
              name: 'path',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'commit': _is.ParameterDescription(
              name: 'commit',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint).code(
                    session,
                    params['pageId'],
                    params['path'],
                    commit: params['commit'],
                  ),
        ),
        'blame': _is.MethodConnector(
          name: 'blame',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'path': _is.ParameterDescription(
              name: 'path',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'commit': _is.ParameterDescription(
              name: 'commit',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint).blame(
                    session,
                    params['pageId'],
                    params['path'],
                    commit: params['commit'],
                  ),
        ),
        'noteOnGitHub': _is.MethodConnector(
          name: 'noteOnGitHub',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'thread': _is.ParameterDescription(
              name: 'thread',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'text': _is.ParameterDescription(
              name: 'text',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'draft': _is.ParameterDescription(
              name: 'draft',
              type: _is.getType<bool>(),
              nullable: false,
            ),
            'images': _is.ParameterDescription(
              name: 'images',
              type: _is.getType<List<_iq5rt0mt.ChatImage>?>(),
              nullable: true,
            ),
            'chips': _is.ParameterDescription(
              name: 'chips',
              type: _is.getType<List<_ihhibz0x.MessageChip>?>(),
              nullable: true,
            ),
            'sendId': _is.ParameterDescription(
              name: 'sendId',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'box': _is.ParameterDescription(
              name: 'box',
              type: _is.getType<_i7b1k3mo.DraftPlace?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint)
                  .noteOnGitHub(
                    session,
                    params['pageId'],
                    params['thread'],
                    params['text'],
                    params['draft'],
                    images: params['images'],
                    chips: params['chips'],
                    sendId: params['sendId'],
                    box: params['box'],
                  ),
        ),
        'askDraft': _is.MethodConnector(
          name: 'askDraft',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'note': _is.ParameterDescription(
              name: 'note',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'text': _is.ParameterDescription(
              name: 'text',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'chips': _is.ParameterDescription(
              name: 'chips',
              type: _is.getType<List<_ihhibz0x.MessageChip>?>(),
              nullable: true,
            ),
            'sendId': _is.ParameterDescription(
              name: 'sendId',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'box': _is.ParameterDescription(
              name: 'box',
              type: _is.getType<_i7b1k3mo.DraftPlace?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint).askDraft(
                    session,
                    params['pageId'],
                    params['note'],
                    params['text'],
                    chips: params['chips'],
                    sendId: params['sendId'],
                    box: params['box'],
                  ),
        ),
        'askSummary': _is.MethodConnector(
          name: 'askSummary',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'text': _is.ParameterDescription(
              name: 'text',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'chips': _is.ParameterDescription(
              name: 'chips',
              type: _is.getType<List<_ihhibz0x.MessageChip>?>(),
              nullable: true,
            ),
            'sendId': _is.ParameterDescription(
              name: 'sendId',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'box': _is.ParameterDescription(
              name: 'box',
              type: _is.getType<_i7b1k3mo.DraftPlace?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint)
                  .askSummary(
                    session,
                    params['pageId'],
                    params['text'],
                    chips: params['chips'],
                    sendId: params['sendId'],
                    box: params['box'],
                  ),
        ),
        'editDraft': _is.MethodConnector(
          name: 'editDraft',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'note': _is.ParameterDescription(
              name: 'note',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'text': _is.ParameterDescription(
              name: 'text',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'sendId': _is.ParameterDescription(
              name: 'sendId',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'box': _is.ParameterDescription(
              name: 'box',
              type: _is.getType<_i7b1k3mo.DraftPlace?>(),
              nullable: true,
            ),
            'adds': _is.ParameterDescription(
              name: 'adds',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint).editDraft(
                    session,
                    params['pageId'],
                    params['note'],
                    params['text'],
                    sendId: params['sendId'],
                    box: params['box'],
                    adds: params['adds'],
                  ),
        ),
        'commentOnGitHub': _is.MethodConnector(
          name: 'commentOnGitHub',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'thread': _is.ParameterDescription(
              name: 'thread',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'text': _is.ParameterDescription(
              name: 'text',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'sendId': _is.ParameterDescription(
              name: 'sendId',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'box': _is.ParameterDescription(
              name: 'box',
              type: _is.getType<_i7b1k3mo.DraftPlace?>(),
              nullable: true,
            ),
            'joins': _is.ParameterDescription(
              name: 'joins',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint)
                  .commentOnGitHub(
                    session,
                    params['pageId'],
                    params['thread'],
                    params['text'],
                    sendId: params['sendId'],
                    box: params['box'],
                    joins: params['joins'],
                  ),
        ),
        'commentOnLines': _is.MethodConnector(
          name: 'commentOnLines',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'path': _is.ParameterDescription(
              name: 'path',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'address': _is.ParameterDescription(
              name: 'address',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'text': _is.ParameterDescription(
              name: 'text',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'sendId': _is.ParameterDescription(
              name: 'sendId',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'box': _is.ParameterDescription(
              name: 'box',
              type: _is.getType<_i7b1k3mo.DraftPlace?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint)
                  .commentOnLines(
                    session,
                    params['pageId'],
                    params['path'],
                    params['address'],
                    params['text'],
                    sendId: params['sendId'],
                    box: params['box'],
                  ),
        ),
        'commentOnLinesNow': _is.MethodConnector(
          name: 'commentOnLinesNow',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'path': _is.ParameterDescription(
              name: 'path',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'address': _is.ParameterDescription(
              name: 'address',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'text': _is.ParameterDescription(
              name: 'text',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'sendId': _is.ParameterDescription(
              name: 'sendId',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'box': _is.ParameterDescription(
              name: 'box',
              type: _is.getType<_i7b1k3mo.DraftPlace?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint)
                  .commentOnLinesNow(
                    session,
                    params['pageId'],
                    params['path'],
                    params['address'],
                    params['text'],
                    sendId: params['sendId'],
                    box: params['box'],
                  ),
        ),
        'draftOnLines': _is.MethodConnector(
          name: 'draftOnLines',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'path': _is.ParameterDescription(
              name: 'path',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'address': _is.ParameterDescription(
              name: 'address',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'text': _is.ParameterDescription(
              name: 'text',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'images': _is.ParameterDescription(
              name: 'images',
              type: _is.getType<List<_iq5rt0mt.ChatImage>?>(),
              nullable: true,
            ),
            'chips': _is.ParameterDescription(
              name: 'chips',
              type: _is.getType<List<_ihhibz0x.MessageChip>?>(),
              nullable: true,
            ),
            'sendId': _is.ParameterDescription(
              name: 'sendId',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'box': _is.ParameterDescription(
              name: 'box',
              type: _is.getType<_i7b1k3mo.DraftPlace?>(),
              nullable: true,
            ),
            'takes': _is.ParameterDescription(
              name: 'takes',
              type: _is.getType<int?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint)
                  .draftOnLines(
                    session,
                    params['pageId'],
                    params['path'],
                    params['address'],
                    params['text'],
                    images: params['images'],
                    chips: params['chips'],
                    sendId: params['sendId'],
                    box: params['box'],
                    takes: params['takes'],
                  ),
        ),
        'setBox': _is.MethodConnector(
          name: 'setBox',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'box': _is.ParameterDescription(
              name: 'box',
              type: _is.getType<_irs2zuic.ReviewBox>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint).setBox(
                    session,
                    params['pageId'],
                    params['box'],
                  ),
        ),
        'makeDraft': _is.MethodConnector(
          name: 'makeDraft',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'answer': _is.ParameterDescription(
              name: 'answer',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint).makeDraft(
                    session,
                    params['pageId'],
                    params['answer'],
                  ),
        ),
        'resolveHere': _is.MethodConnector(
          name: 'resolveHere',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'thread': _is.ParameterDescription(
              name: 'thread',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'sendId': _is.ParameterDescription(
              name: 'sendId',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint)
                  .resolveHere(
                    session,
                    params['pageId'],
                    params['thread'],
                    sendId: params['sendId'],
                  ),
        ),
        'resolveThread': _is.MethodConnector(
          name: 'resolveThread',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'thread': _is.ParameterDescription(
              name: 'thread',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'resolved': _is.ParameterDescription(
              name: 'resolved',
              type: _is.getType<bool>(),
              nullable: false,
            ),
            'onGitHubAlone': _is.ParameterDescription(
              name: 'onGitHubAlone',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint)
                  .resolveThread(
                    session,
                    params['pageId'],
                    params['thread'],
                    params['resolved'],
                    onGitHubAlone: params['onGitHubAlone'],
                  ),
        ),
        'discardDraft': _is.MethodConnector(
          name: 'discardDraft',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'note': _is.ParameterDescription(
              name: 'note',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint)
                  .discardDraft(
                    session,
                    params['pageId'],
                    params['note'],
                  ),
        ),
        'postSheet': _is.MethodConnector(
          name: 'postSheet',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint).postSheet(
                    session,
                    params['pageId'],
                  ),
        ),
        'post': _is.MethodConnector(
          name: 'post',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'verdict': _is.ParameterDescription(
              name: 'verdict',
              type: _is.getType<_i2j9tn10.ReviewVerdict>(),
              nullable: false,
            ),
            'summary': _is.ParameterDescription(
              name: 'summary',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'stamp': _is.ParameterDescription(
              name: 'stamp',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'box': _is.ParameterDescription(
              name: 'box',
              type: _is.getType<_i7b1k3mo.DraftPlace?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint).post(
                    session,
                    params['pageId'],
                    params['verdict'],
                    params['summary'],
                    params['stamp'],
                    box: params['box'],
                  ),
        ),
        'work': _is.MethodStreamConnector(
          name: 'work',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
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
              ) => (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint).work(
                session,
                params['projectId'],
              ),
        ),
        'get': _is.MethodStreamConnector(
          name: 'get',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'tellsOpened': _is.ParameterDescription(
              name: 'tellsOpened',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
            'readsMoves': _is.ParameterDescription(
              name: 'readsMoves',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
            'readsViewMoves': _is.ParameterDescription(
              name: 'readsViewMoves',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
            'readsSteps': _is.ParameterDescription(
              name: 'readsSteps',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
          },
          streamParams: {},
          returnType: _is.MethodStreamReturnType.streamType,
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
                Map<String, Stream> streamParams,
              ) => (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint).get(
                session,
                params['pageId'],
                params['tellsOpened'],
                readsMoves: params['readsMoves'],
                readsViewMoves: params['readsViewMoves'],
                readsSteps: params['readsSteps'],
              ),
        ),
        'watchCheck': _is.MethodStreamConnector(
          name: 'watchCheck',
          params: {
            'pageId': _is.ParameterDescription(
              name: 'pageId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'check': _is.ParameterDescription(
              name: 'check',
              type: _is.getType<String>(),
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
              ) => (endpoints['reviews'] as _iiv23w4j.ReviewsEndpoint)
                  .watchCheck(
                    session,
                    params['pageId'],
                    params['check'],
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
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['roles'] as _inhwd6cx.RolesEndpoint).list(
                session,
                projectId: params['projectId'],
              ),
        ),
        'role': _is.MethodConnector(
          name: 'role',
          params: {
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'place': _is.ParameterDescription(
              name: 'place',
              type: _is.getType<_ivikbtwv.TemplatePlace>(),
              nullable: false,
            ),
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['roles'] as _inhwd6cx.RolesEndpoint).role(
                session,
                params['name'],
                params['place'],
                projectId: params['projectId'],
              ),
        ),
        'save': _is.MethodConnector(
          name: 'save',
          params: {
            'template': _is.ParameterDescription(
              name: 'template',
              type: _is.getType<_ihfn8etx.RoleTemplate>(),
              nullable: false,
            ),
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['roles'] as _inhwd6cx.RolesEndpoint).save(
                session,
                params['template'],
                projectId: params['projectId'],
              ),
        ),
        'move': _is.MethodConnector(
          name: 'move',
          params: {
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'from': _is.ParameterDescription(
              name: 'from',
              type: _is.getType<_ivikbtwv.TemplatePlace>(),
              nullable: false,
            ),
            'to': _is.ParameterDescription(
              name: 'to',
              type: _is.getType<_ivikbtwv.TemplatePlace>(),
              nullable: false,
            ),
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['roles'] as _inhwd6cx.RolesEndpoint).move(
                session,
                params['name'],
                params['from'],
                params['to'],
                params['projectId'],
              ),
        ),
        'teams': _is.MethodConnector(
          name: 'teams',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['roles'] as _inhwd6cx.RolesEndpoint).teams(
                session,
                projectId: params['projectId'],
              ),
        ),
        'saveTeam': _is.MethodConnector(
          name: 'saveTeam',
          params: {
            'template': _is.ParameterDescription(
              name: 'template',
              type: _is.getType<_izi3j5yl.TeamTemplate>(),
              nullable: false,
            ),
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['roles'] as _inhwd6cx.RolesEndpoint).saveTeam(
                    session,
                    params['template'],
                    projectId: params['projectId'],
                  ),
        ),
        'moveTeam': _is.MethodConnector(
          name: 'moveTeam',
          params: {
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'from': _is.ParameterDescription(
              name: 'from',
              type: _is.getType<_ivikbtwv.TemplatePlace>(),
              nullable: false,
            ),
            'to': _is.ParameterDescription(
              name: 'to',
              type: _is.getType<_ivikbtwv.TemplatePlace>(),
              nullable: false,
            ),
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['roles'] as _inhwd6cx.RolesEndpoint).moveTeam(
                    session,
                    params['name'],
                    params['from'],
                    params['to'],
                    params['projectId'],
                  ),
        ),
        'saveTeamFrom': _is.MethodConnector(
          name: 'saveTeamFrom',
          params: {
            'coordinatorChatId': _is.ParameterDescription(
              name: 'coordinatorChatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'place': _is.ParameterDescription(
              name: 'place',
              type: _is.getType<_ivikbtwv.TemplatePlace>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['roles'] as _inhwd6cx.RolesEndpoint).saveTeamFrom(
                    session,
                    params['coordinatorChatId'],
                    params['name'],
                    params['place'],
                  ),
        ),
        'watch': _is.MethodStreamConnector(
          name: 'watch',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int?>(),
              nullable: true,
            ),
          },
          streamParams: {},
          returnType: _is.MethodStreamReturnType.streamType,
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
                Map<String, Stream> streamParams,
              ) => (endpoints['roles'] as _inhwd6cx.RolesEndpoint).watch(
                session,
                projectId: params['projectId'],
              ),
        ),
      },
    );
    connectors['routines'] = _is.EndpointConnector(
      name: 'routines',
      endpoint: endpoints['routines']!,
      methodConnectors: {
        'setActive': _is.MethodConnector(
          name: 'setActive',
          params: {
            'id': _is.ParameterDescription(
              name: 'id',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'active': _is.ParameterDescription(
              name: 'active',
              type: _is.getType<bool>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['routines'] as _ityg3r93.RoutinesEndpoint)
                  .setActive(
                    session,
                    params['id'],
                    params['active'],
                  ),
        ),
        'delete': _is.MethodConnector(
          name: 'delete',
          params: {
            'id': _is.ParameterDescription(
              name: 'id',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['routines'] as _ityg3r93.RoutinesEndpoint).delete(
                    session,
                    params['id'],
                  ),
        ),
        'undelete': _is.MethodConnector(
          name: 'undelete',
          params: {
            'id': _is.ParameterDescription(
              name: 'id',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['routines'] as _ityg3r93.RoutinesEndpoint)
                  .undelete(
                    session,
                    params['id'],
                  ),
        ),
        'set': _is.MethodConnector(
          name: 'set',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'cron': _is.ParameterDescription(
              name: 'cron',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'instructions': _is.ParameterDescription(
              name: 'instructions',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'startsFresh': _is.ParameterDescription(
              name: 'startsFresh',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['routines'] as _ityg3r93.RoutinesEndpoint).set(
                    session,
                    params['token'],
                    params['name'],
                    params['cron'],
                    params['instructions'],
                    startsFresh: params['startsFresh'],
                  ),
        ),
        'list': _is.MethodConnector(
          name: 'list',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['routines'] as _ityg3r93.RoutinesEndpoint).list(
                    session,
                    params['token'],
                  ),
        ),
        'turn': _is.MethodConnector(
          name: 'turn',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'on': _is.ParameterDescription(
              name: 'on',
              type: _is.getType<bool>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['routines'] as _ityg3r93.RoutinesEndpoint).turn(
                    session,
                    params['token'],
                    params['name'],
                    params['on'],
                  ),
        ),
        'drop': _is.MethodConnector(
          name: 'drop',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['routines'] as _ityg3r93.RoutinesEndpoint).drop(
                    session,
                    params['token'],
                    params['name'],
                  ),
        ),
        'watch': _is.MethodStreamConnector(
          name: 'watch',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
              type: _is.getType<int?>(),
              nullable: true,
            ),
          },
          streamParams: {},
          returnType: _is.MethodStreamReturnType.streamType,
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
                Map<String, Stream> streamParams,
              ) => (endpoints['routines'] as _ityg3r93.RoutinesEndpoint).watch(
                session,
                params['projectId'],
              ),
        ),
        'watchWith': _is.MethodStreamConnector(
          name: 'watchWith',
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
              ) => (endpoints['routines'] as _ityg3r93.RoutinesEndpoint)
                  .watchWith(
                    session,
                    params['chatId'],
                  ),
        ),
      },
    );
    connectors['rows'] = _is.EndpointConnector(
      name: 'rows',
      endpoint: endpoints['rows']!,
      methodConnectors: {
        'add': _is.MethodConnector(
          name: 'add',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'doc': _is.ParameterDescription(
              name: 'doc',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'table': _is.ParameterDescription(
              name: 'table',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['rows'] as _ir9tvt00.RowsEndpoint).add(
                session,
                params['token'],
                params['doc'],
                params['table'],
              ),
        ),
        'mark': _is.MethodConnector(
          name: 'mark',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'row': _is.ParameterDescription(
              name: 'row',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'status': _is.ParameterDescription(
              name: 'status',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'evidence': _is.ParameterDescription(
              name: 'evidence',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['rows'] as _ir9tvt00.RowsEndpoint).mark(
                session,
                params['token'],
                params['row'],
                params['status'],
                params['evidence'],
              ),
        ),
        'list': _is.MethodConnector(
          name: 'list',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'doc': _is.ParameterDescription(
              name: 'doc',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['rows'] as _ir9tvt00.RowsEndpoint).list(
                session,
                params['token'],
                params['doc'],
              ),
        ),
      },
    );
    connectors['star'] = _is.EndpointConnector(
      name: 'star',
      endpoint: endpoints['star']!,
      methodConnectors: {
        'give': _is.MethodConnector(
          name: 'give',
          params: {},
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['star'] as _ixi9ht1r.StarEndpoint).give(session),
        ),
        'close': _is.MethodConnector(
          name: 'close',
          params: {},
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['star'] as _ixi9ht1r.StarEndpoint).close(session),
        ),
        'watch': _is.MethodStreamConnector(
          name: 'watch',
          params: {},
          streamParams: {},
          returnType: _is.MethodStreamReturnType.streamType,
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
                Map<String, Stream> streamParams,
              ) => (endpoints['star'] as _ixi9ht1r.StarEndpoint).watch(session),
        ),
      },
    );
    connectors['state'] = _is.EndpointConnector(
      name: 'state',
      endpoint: endpoints['state']!,
      methodConnectors: {
        'setBlock': _is.MethodConnector(
          name: 'setBlock',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'block': _is.ParameterDescription(
              name: 'block',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'title': _is.ParameterDescription(
              name: 'title',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'who': _is.ParameterDescription(
              name: 'who',
              type: _is.getType<List<String>?>(),
              nullable: true,
            ),
            'markdown': _is.ParameterDescription(
              name: 'markdown',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['state'] as _i13fkwog.StateEndpoint).setBlock(
                    session,
                    params['token'],
                    params['block'],
                    params['title'],
                    params['who'],
                    params['markdown'],
                  ),
        ),
        'item': _is.MethodConnector(
          name: 'item',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'block': _is.ParameterDescription(
              name: 'block',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'kind': _is.ParameterDescription(
              name: 'kind',
              type: _is.getType<_imc3iblo.StateItemKind?>(),
              nullable: true,
            ),
            'title': _is.ParameterDescription(
              name: 'title',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'who': _is.ParameterDescription(
              name: 'who',
              type: _is.getType<List<String>?>(),
              nullable: true,
            ),
            'waits': _is.ParameterDescription(
              name: 'waits',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'markdown': _is.ParameterDescription(
              name: 'markdown',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['state'] as _i13fkwog.StateEndpoint).item(
                session,
                params['token'],
                params['block'],
                params['kind'],
                params['title'],
                params['who'],
                params['waits'],
                params['markdown'],
              ),
        ),
        'done': _is.MethodConnector(
          name: 'done',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'block': _is.ParameterDescription(
              name: 'block',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'line': _is.ParameterDescription(
              name: 'line',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['state'] as _i13fkwog.StateEndpoint).done(
                session,
                params['token'],
                params['block'],
                params['line'],
              ),
        ),
        'next': _is.MethodConnector(
          name: 'next',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'block': _is.ParameterDescription(
              name: 'block',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'kind': _is.ParameterDescription(
              name: 'kind',
              type: _is.getType<_imc3iblo.StateItemKind>(),
              nullable: false,
            ),
            'title': _is.ParameterDescription(
              name: 'title',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'line': _is.ParameterDescription(
              name: 'line',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['state'] as _i13fkwog.StateEndpoint).next(
                session,
                params['token'],
                params['block'],
                params['kind'],
                params['title'],
                params['line'],
              ),
        ),
        'fact': _is.MethodConnector(
          name: 'fact',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'block': _is.ParameterDescription(
              name: 'block',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'label': _is.ParameterDescription(
              name: 'label',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'value': _is.ParameterDescription(
              name: 'value',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['state'] as _i13fkwog.StateEndpoint).fact(
                session,
                params['token'],
                params['block'],
                params['label'],
                params['value'],
              ),
        ),
        'flag': _is.MethodConnector(
          name: 'flag',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'block': _is.ParameterDescription(
              name: 'block',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'title': _is.ParameterDescription(
              name: 'title',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'line': _is.ParameterDescription(
              name: 'line',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['state'] as _i13fkwog.StateEndpoint).flag(
                session,
                params['token'],
                params['block'],
                params['title'],
                params['line'],
              ),
        ),
        'drop': _is.MethodConnector(
          name: 'drop',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'block': _is.ParameterDescription(
              name: 'block',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'line': _is.ParameterDescription(
              name: 'line',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['state'] as _i13fkwog.StateEndpoint).drop(
                session,
                params['token'],
                params['block'],
                params['line'],
              ),
        ),
        'show': _is.MethodConnector(
          name: 'show',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['state'] as _i13fkwog.StateEndpoint).show(
                session,
                params['token'],
              ),
        ),
        'reply': _is.MethodConnector(
          name: 'reply',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'block': _is.ParameterDescription(
              name: 'block',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'question': _is.ParameterDescription(
              name: 'question',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'markdown': _is.ParameterDescription(
              name: 'markdown',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['state'] as _i13fkwog.StateEndpoint).reply(
                session,
                params['token'],
                params['block'],
                params['question'],
                params['markdown'],
              ),
        ),
        'ask': _is.MethodConnector(
          name: 'ask',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'block': _is.ParameterDescription(
              name: 'block',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'text': _is.ParameterDescription(
              name: 'text',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'images': _is.ParameterDescription(
              name: 'images',
              type: _is.getType<List<_iq5rt0mt.ChatImage>?>(),
              nullable: true,
            ),
            'chips': _is.ParameterDescription(
              name: 'chips',
              type: _is.getType<List<_ihhibz0x.MessageChip>?>(),
              nullable: true,
            ),
            'sendId': _is.ParameterDescription(
              name: 'sendId',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'box': _is.ParameterDescription(
              name: 'box',
              type: _is.getType<_i7b1k3mo.DraftPlace?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['state'] as _i13fkwog.StateEndpoint).ask(
                session,
                params['chatId'],
                params['block'],
                params['text'],
                images: params['images'],
                chips: params['chips'],
                sendId: params['sendId'],
                box: params['box'],
              ),
        ),
        'block': _is.MethodConnector(
          name: 'block',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'block': _is.ParameterDescription(
              name: 'block',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['state'] as _i13fkwog.StateEndpoint).block(
                session,
                params['chatId'],
                params['block'],
              ),
        ),
        'earlierUnits': _is.MethodConnector(
          name: 'earlierUnits',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['state'] as _i13fkwog.StateEndpoint).earlierUnits(
                    session,
                    params['chatId'],
                  ),
        ),
        'seen': _is.MethodConnector(
          name: 'seen',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'at': _is.ParameterDescription(
              name: 'at',
              type: _is.getType<DateTime>(),
              nullable: false,
            ),
            'opened': _is.ParameterDescription(
              name: 'opened',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['state'] as _i13fkwog.StateEndpoint).seen(
                session,
                params['chatId'],
                params['at'],
                opened: params['opened'],
              ),
        ),
        'opened': _is.MethodConnector(
          name: 'opened',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['state'] as _i13fkwog.StateEndpoint).opened(
                session,
                params['chatId'],
              ),
        ),
        'read': _is.MethodConnector(
          name: 'read',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'block': _is.ParameterDescription(
              name: 'block',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'version': _is.ParameterDescription(
              name: 'version',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['state'] as _i13fkwog.StateEndpoint).read(
                session,
                params['chatId'],
                params['block'],
                params['version'],
              ),
        ),
        'closed': _is.MethodConnector(
          name: 'closed',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'at': _is.ParameterDescription(
              name: 'at',
              type: _is.getType<DateTime>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['state'] as _i13fkwog.StateEndpoint).closed(
                session,
                params['chatId'],
                params['at'],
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
              ) => (endpoints['state'] as _i13fkwog.StateEndpoint).watch(
                session,
                params['chatId'],
              ),
        ),
      },
    );
    connectors['team'] = _is.EndpointConnector(
      name: 'team',
      endpoint: endpoints['team']!,
      methodConnectors: {
        'start': _is.MethodConnector(
          name: 'start',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'role': _is.ParameterDescription(
              name: 'role',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'worktree': _is.ParameterDescription(
              name: 'worktree',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'task': _is.ParameterDescription(
              name: 'task',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'model': _is.ParameterDescription(
              name: 'model',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'effort': _is.ParameterDescription(
              name: 'effort',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['team'] as _i0haph79.TeamEndpoint).start(
                session,
                params['token'],
                params['role'],
                params['name'],
                params['worktree'],
                params['task'],
                model: params['model'],
                effort: params['effort'],
              ),
        ),
        'bringIn': _is.MethodConnector(
          name: 'bringIn',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'role': _is.ParameterDescription(
              name: 'role',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'sessionId': _is.ParameterDescription(
              name: 'sessionId',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'kind': _is.ParameterDescription(
              name: 'kind',
              type: _is.getType<_iz9qp2ye.AgentKind>(),
              nullable: false,
            ),
            'stop': _is.ParameterDescription(
              name: 'stop',
              type: _is.getType<bool>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['team'] as _i0haph79.TeamEndpoint).bringIn(
                session,
                params['token'],
                params['role'],
                params['name'],
                params['sessionId'],
                params['kind'],
                params['stop'],
              ),
        ),
        'found': _is.MethodConnector(
          name: 'found',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['team'] as _i0haph79.TeamEndpoint).found(
                session,
                params['token'],
              ),
        ),
        'bring': _is.MethodConnector(
          name: 'bring',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'sessionId': _is.ParameterDescription(
              name: 'sessionId',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['team'] as _i0haph79.TeamEndpoint).bring(
                session,
                params['token'],
                params['sessionId'],
                params['name'],
              ),
        ),
        'send': _is.MethodConnector(
          name: 'send',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'text': _is.ParameterDescription(
              name: 'text',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['team'] as _i0haph79.TeamEndpoint).send(
                session,
                params['token'],
                params['name'],
                params['text'],
              ),
        ),
        'deny': _is.MethodConnector(
          name: 'deny',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'approvalId': _is.ParameterDescription(
              name: 'approvalId',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'reason': _is.ParameterDescription(
              name: 'reason',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['team'] as _i0haph79.TeamEndpoint).deny(
                session,
                params['token'],
                params['name'],
                params['approvalId'],
                params['reason'],
              ),
        ),
        'forward': _is.MethodConnector(
          name: 'forward',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'item': _is.ParameterDescription(
              name: 'item',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'note': _is.ParameterDescription(
              name: 'note',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['team'] as _i0haph79.TeamEndpoint).forward(
                session,
                params['token'],
                params['name'],
                params['item'],
                params['note'],
              ),
        ),
        'list': _is.MethodConnector(
          name: 'list',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['team'] as _i0haph79.TeamEndpoint).list(
                session,
                params['token'],
              ),
        ),
        'check': _is.MethodConnector(
          name: 'check',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['team'] as _i0haph79.TeamEndpoint).check(
                session,
                params['token'],
              ),
        ),
        'peek': _is.MethodConnector(
          name: 'peek',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['team'] as _i0haph79.TeamEndpoint).peek(
                session,
                params['token'],
                params['name'],
              ),
        ),
        'stop': _is.MethodConnector(
          name: 'stop',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['team'] as _i0haph79.TeamEndpoint).stop(
                session,
                params['token'],
                params['name'],
              ),
        ),
        'detach': _is.MethodConnector(
          name: 'detach',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['team'] as _i0haph79.TeamEndpoint).detach(
                session,
                params['token'],
                params['name'],
              ),
        ),
        'fresh': _is.MethodConnector(
          name: 'fresh',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['team'] as _i0haph79.TeamEndpoint).fresh(
                session,
                params['token'],
                params['name'],
              ),
        ),
        'compact': _is.MethodConnector(
          name: 'compact',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'focus': _is.ParameterDescription(
              name: 'focus',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['team'] as _i0haph79.TeamEndpoint).compact(
                session,
                params['token'],
                params['name'],
                params['focus'],
              ),
        ),
        'role': _is.MethodConnector(
          name: 'role',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'role': _is.ParameterDescription(
              name: 'role',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['team'] as _i0haph79.TeamEndpoint).role(
                session,
                params['token'],
                params['name'],
                params['role'],
              ),
        ),
        'pick': _is.MethodConnector(
          name: 'pick',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'model': _is.ParameterDescription(
              name: 'model',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'effort': _is.ParameterDescription(
              name: 'effort',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['team'] as _i0haph79.TeamEndpoint).pick(
                session,
                params['token'],
                params['name'],
                params['model'],
                params['effort'],
              ),
        ),
        'pickSubscription': _is.MethodConnector(
          name: 'pickSubscription',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'subscription': _is.ParameterDescription(
              name: 'subscription',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['team'] as _i0haph79.TeamEndpoint)
                  .pickSubscription(
                    session,
                    params['token'],
                    params['name'],
                    params['subscription'],
                  ),
        ),
        'pinSubscription': _is.MethodConnector(
          name: 'pinSubscription',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'subscription': _is.ParameterDescription(
              name: 'subscription',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['team'] as _i0haph79.TeamEndpoint).pinSubscription(
                    session,
                    params['token'],
                    params['name'],
                    params['subscription'],
                  ),
        ),
        'unpinSubscription': _is.MethodConnector(
          name: 'unpinSubscription',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['team'] as _i0haph79.TeamEndpoint)
                  .unpinSubscription(
                    session,
                    params['token'],
                    params['name'],
                  ),
        ),
        'pickAgent': _is.MethodConnector(
          name: 'pickAgent',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'agent': _is.ParameterDescription(
              name: 'agent',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'model': _is.ParameterDescription(
              name: 'model',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'effort': _is.ParameterDescription(
              name: 'effort',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['team'] as _i0haph79.TeamEndpoint).pickAgent(
                    session,
                    params['token'],
                    params['name'],
                    params['agent'],
                    params['model'],
                    params['effort'],
                  ),
        ),
        'addWorktree': _is.MethodConnector(
          name: 'addWorktree',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'branch': _is.ParameterDescription(
              name: 'branch',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['team'] as _i0haph79.TeamEndpoint).addWorktree(
                    session,
                    params['token'],
                    params['branch'],
                  ),
        ),
      },
    );
    connectors['terminals'] = _is.EndpointConnector(
      name: 'terminals',
      endpoint: endpoints['terminals']!,
      methodConnectors: {
        'open': _is.MethodConnector(
          name: 'open',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['terminals'] as _i3zsjxqv.TerminalsEndpoint).open(
                    session,
                    params['chatId'],
                  ),
        ),
        'end': _is.MethodConnector(
          name: 'end',
          params: {
            'address': _is.ParameterDescription(
              name: 'address',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['terminals'] as _i3zsjxqv.TerminalsEndpoint).end(
                    session,
                    params['address'],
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
              ) =>
                  (endpoints['terminals'] as _i3zsjxqv.TerminalsEndpoint).watch(
                    session,
                    params['chatId'],
                  ),
        ),
        'watchProject': _is.MethodStreamConnector(
          name: 'watchProject',
          params: {
            'projectId': _is.ParameterDescription(
              name: 'projectId',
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
              ) => (endpoints['terminals'] as _i3zsjxqv.TerminalsEndpoint)
                  .watchProject(
                    session,
                    params['projectId'],
                  ),
        ),
        'view': _is.MethodStreamConnector(
          name: 'view',
          params: {
            'address': _is.ParameterDescription(
              name: 'address',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          streamParams: {
            'view': _is.StreamParameterDescription<_ibwqvhse.TerminalView>(
              name: 'view',
              nullable: false,
            ),
          },
          returnType: _is.MethodStreamReturnType.streamType,
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
                Map<String, Stream> streamParams,
              ) => (endpoints['terminals'] as _i3zsjxqv.TerminalsEndpoint).view(
                session,
                params['address'],
                streamParams['view']!.cast<_ibwqvhse.TerminalView>(),
              ),
        ),
      },
    );
    connectors['threads'] = _is.EndpointConnector(
      name: 'threads',
      endpoint: endpoints['threads']!,
      methodConnectors: {
        'page': _is.MethodConnector(
          name: 'page',
          params: {
            'threadId': _is.ParameterDescription(
              name: 'threadId',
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
              ) async =>
                  (endpoints['threads'] as _ic7a5ntr.ThreadsEndpoint).page(
                    session,
                    params['threadId'],
                    params['before'],
                  ),
        ),
        'start': _is.MethodConnector(
          name: 'start',
          params: {
            'chatId': _is.ParameterDescription(
              name: 'chatId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'text': _is.ParameterDescription(
              name: 'text',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'topic': _is.ParameterDescription(
              name: 'topic',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'fromItem': _is.ParameterDescription(
              name: 'fromItem',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'images': _is.ParameterDescription(
              name: 'images',
              type: _is.getType<List<_iq5rt0mt.ChatImage>?>(),
              nullable: true,
            ),
            'chips': _is.ParameterDescription(
              name: 'chips',
              type: _is.getType<List<_ihhibz0x.MessageChip>?>(),
              nullable: true,
            ),
            'words': _is.ParameterDescription(
              name: 'words',
              type: _is.getType<_i4vdkbz7.QuotedWords?>(),
              nullable: true,
            ),
            'sendId': _is.ParameterDescription(
              name: 'sendId',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'box': _is.ParameterDescription(
              name: 'box',
              type: _is.getType<_i7b1k3mo.DraftPlace?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['threads'] as _ic7a5ntr.ThreadsEndpoint).start(
                    session,
                    params['chatId'],
                    params['text'],
                    topic: params['topic'],
                    fromItem: params['fromItem'],
                    images: params['images'],
                    chips: params['chips'],
                    words: params['words'],
                    sendId: params['sendId'],
                    box: params['box'],
                  ),
        ),
        'write': _is.MethodConnector(
          name: 'write',
          params: {
            'threadId': _is.ParameterDescription(
              name: 'threadId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'text': _is.ParameterDescription(
              name: 'text',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'images': _is.ParameterDescription(
              name: 'images',
              type: _is.getType<List<_iq5rt0mt.ChatImage>?>(),
              nullable: true,
            ),
            'chips': _is.ParameterDescription(
              name: 'chips',
              type: _is.getType<List<_ihhibz0x.MessageChip>?>(),
              nullable: true,
            ),
            'sendId': _is.ParameterDescription(
              name: 'sendId',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'box': _is.ParameterDescription(
              name: 'box',
              type: _is.getType<_i7b1k3mo.DraftPlace?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['threads'] as _ic7a5ntr.ThreadsEndpoint).write(
                    session,
                    params['threadId'],
                    params['text'],
                    images: params['images'],
                    chips: params['chips'],
                    sendId: params['sendId'],
                    box: params['box'],
                  ),
        ),
        'resolve': _is.MethodConnector(
          name: 'resolve',
          params: {
            'threadId': _is.ParameterDescription(
              name: 'threadId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'sendId': _is.ParameterDescription(
              name: 'sendId',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['threads'] as _ic7a5ntr.ThreadsEndpoint).resolve(
                    session,
                    params['threadId'],
                    sendId: params['sendId'],
                  ),
        ),
        'read': _is.MethodConnector(
          name: 'read',
          params: {
            'threadId': _is.ParameterDescription(
              name: 'threadId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'upTo': _is.ParameterDescription(
              name: 'upTo',
              type: _is.getType<DateTime?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['threads'] as _ic7a5ntr.ThreadsEndpoint).read(
                    session,
                    params['threadId'],
                    upTo: params['upTo'],
                  ),
        ),
        'retitle': _is.MethodConnector(
          name: 'retitle',
          params: {
            'threadId': _is.ParameterDescription(
              name: 'threadId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'title': _is.ParameterDescription(
              name: 'title',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['threads'] as _ic7a5ntr.ThreadsEndpoint).retitle(
                    session,
                    params['threadId'],
                    params['title'],
                  ),
        ),
        'open': _is.MethodConnector(
          name: 'open',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'topic': _is.ParameterDescription(
              name: 'topic',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'markdown': _is.ParameterDescription(
              name: 'markdown',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['threads'] as _ic7a5ntr.ThreadsEndpoint).open(
                    session,
                    params['token'],
                    params['topic'],
                    params['markdown'],
                  ),
        ),
        'reply': _is.MethodConnector(
          name: 'reply',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'thread': _is.ParameterDescription(
              name: 'thread',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'markdown': _is.ParameterDescription(
              name: 'markdown',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['threads'] as _ic7a5ntr.ThreadsEndpoint).reply(
                    session,
                    params['token'],
                    params['thread'],
                    params['markdown'],
                  ),
        ),
        'resolveByAgent': _is.MethodConnector(
          name: 'resolveByAgent',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'thread': _is.ParameterDescription(
              name: 'thread',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['threads'] as _ic7a5ntr.ThreadsEndpoint)
                  .resolveByAgent(
                    session,
                    params['token'],
                    params['thread'],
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
              ) => (endpoints['threads'] as _ic7a5ntr.ThreadsEndpoint).watch(
                session,
                params['chatId'],
              ),
        ),
      },
    );
    connectors['units'] = _is.EndpointConnector(
      name: 'units',
      endpoint: endpoints['units']!,
      methodConnectors: {
        'add': _is.MethodConnector(
          name: 'add',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'member': _is.ParameterDescription(
              name: 'member',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'review': _is.ParameterDescription(
              name: 'review',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'after': _is.ParameterDescription(
              name: 'after',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'over': _is.ParameterDescription(
              name: 'over',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'afterLand': _is.ParameterDescription(
              name: 'afterLand',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'hold': _is.ParameterDescription(
              name: 'hold',
              type: _is.getType<bool>(),
              nullable: false,
            ),
            'item': _is.ParameterDescription(
              name: 'item',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'brief': _is.ParameterDescription(
              name: 'brief',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'fix': _is.ParameterDescription(
              name: 'fix',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['units'] as _idwbktqj.UnitsEndpoint).add(
                session,
                params['token'],
                params['member'],
                params['review'],
                params['after'],
                params['over'],
                params['afterLand'],
                params['hold'],
                params['item'],
                params['brief'],
                fix: params['fix'],
              ),
        ),
        'move': _is.MethodConnector(
          name: 'move',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'unit': _is.ParameterDescription(
              name: 'unit',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'after': _is.ParameterDescription(
              name: 'after',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'first': _is.ParameterDescription(
              name: 'first',
              type: _is.getType<bool>(),
              nullable: false,
            ),
            'to': _is.ParameterDescription(
              name: 'to',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'out': _is.ParameterDescription(
              name: 'out',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
            'review': _is.ParameterDescription(
              name: 'review',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'over': _is.ParameterDescription(
              name: 'over',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['units'] as _idwbktqj.UnitsEndpoint).move(
                session,
                params['token'],
                params['unit'],
                params['after'],
                params['first'],
                params['to'],
                out: params['out'],
                review: params['review'],
                over: params['over'],
              ),
        ),
        'drop': _is.MethodConnector(
          name: 'drop',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'unit': _is.ParameterDescription(
              name: 'unit',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'to': _is.ParameterDescription(
              name: 'to',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'unbuilt': _is.ParameterDescription(
              name: 'unbuilt',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['units'] as _idwbktqj.UnitsEndpoint).drop(
                session,
                params['token'],
                params['unit'],
                to: params['to'],
                unbuilt: params['unbuilt'],
              ),
        ),
        'hold': _is.MethodConnector(
          name: 'hold',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'units': _is.ParameterDescription(
              name: 'units',
              type: _is.getType<List<String>>(),
              nullable: false,
            ),
            'untilLand': _is.ParameterDescription(
              name: 'untilLand',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['units'] as _idwbktqj.UnitsEndpoint).hold(
                session,
                params['token'],
                params['units'],
                untilLand: params['untilLand'],
              ),
        ),
        'release': _is.MethodConnector(
          name: 'release',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'units': _is.ParameterDescription(
              name: 'units',
              type: _is.getType<List<String>>(),
              nullable: false,
            ),
            'flag': _is.ParameterDescription(
              name: 'flag',
              type: _is.getType<bool>(),
              nullable: false,
            ),
            'ruling': _is.ParameterDescription(
              name: 'ruling',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'decision': _is.ParameterDescription(
              name: 'decision',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['units'] as _idwbktqj.UnitsEndpoint).release(
                    session,
                    params['token'],
                    params['units'],
                    params['flag'],
                    ruling: params['ruling'],
                    decision: params['decision'],
                  ),
        ),
        'answer': _is.MethodConnector(
          name: 'answer',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'unit': _is.ParameterDescription(
              name: 'unit',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'text': _is.ParameterDescription(
              name: 'text',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['units'] as _idwbktqj.UnitsEndpoint).answer(
                session,
                params['token'],
                params['unit'],
                params['text'],
              ),
        ),
        'show': _is.MethodConnector(
          name: 'show',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'unit': _is.ParameterDescription(
              name: 'unit',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'notes': _is.ParameterDescription(
              name: 'notes',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['units'] as _idwbktqj.UnitsEndpoint).show(
                session,
                params['token'],
                params['unit'],
                notes: params['notes'],
              ),
        ),
        'report': _is.MethodConnector(
          name: 'report',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'since': _is.ParameterDescription(
              name: 'since',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['units'] as _idwbktqj.UnitsEndpoint).report(
                session,
                params['token'],
                params['since'],
              ),
        ),
        'next': _is.MethodConnector(
          name: 'next',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['units'] as _idwbktqj.UnitsEndpoint).next(
                session,
                params['token'],
              ),
        ),
        'done': _is.MethodConnector(
          name: 'done',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'unit': _is.ParameterDescription(
              name: 'unit',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'patch': _is.ParameterDescription(
              name: 'patch',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'note': _is.ParameterDescription(
              name: 'note',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'report': _is.ParameterDescription(
              name: 'report',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['units'] as _idwbktqj.UnitsEndpoint).done(
                session,
                params['token'],
                params['unit'],
                params['patch'],
                params['note'],
                report: params['report'],
              ),
        ),
        'tryTests': _is.MethodConnector(
          name: 'tryTests',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'folder': _is.ParameterDescription(
              name: 'folder',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'paths': _is.ParameterDescription(
              name: 'paths',
              type: _is.getType<List<String>>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['units'] as _idwbktqj.UnitsEndpoint).tryTests(
                    session,
                    params['token'],
                    params['folder'],
                    params['paths'],
                  ),
        ),
        'dropTry': _is.MethodConnector(
          name: 'dropTry',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'number': _is.ParameterDescription(
              name: 'number',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['units'] as _idwbktqj.UnitsEndpoint).dropTry(
                    session,
                    params['token'],
                    params['number'],
                  ),
        ),
        'listTries': _is.MethodConnector(
          name: 'listTries',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['units'] as _idwbktqj.UnitsEndpoint).listTries(
                    session,
                    params['token'],
                  ),
        ),
        'moveTry': _is.MethodConnector(
          name: 'moveTry',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'number': _is.ParameterDescription(
              name: 'number',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['units'] as _idwbktqj.UnitsEndpoint).moveTry(
                    session,
                    params['token'],
                    params['number'],
                  ),
        ),
        'ask': _is.MethodConnector(
          name: 'ask',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'unit': _is.ParameterDescription(
              name: 'unit',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'block': _is.ParameterDescription(
              name: 'block',
              type: _is.getType<bool>(),
              nullable: false,
            ),
            'text': _is.ParameterDescription(
              name: 'text',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['units'] as _idwbktqj.UnitsEndpoint).ask(
                session,
                params['token'],
                params['unit'],
                params['block'],
                params['text'],
              ),
        ),
        'findings': _is.MethodConnector(
          name: 'findings',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'unit': _is.ParameterDescription(
              name: 'unit',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'repeats': _is.ParameterDescription(
              name: 'repeats',
              type: _is.getType<bool>(),
              nullable: false,
            ),
            'text': _is.ParameterDescription(
              name: 'text',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['units'] as _idwbktqj.UnitsEndpoint).findings(
                    session,
                    params['token'],
                    params['unit'],
                    params['repeats'],
                    params['text'],
                  ),
        ),
        'pass': _is.MethodConnector(
          name: 'pass',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'unit': _is.ParameterDescription(
              name: 'unit',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'note': _is.ParameterDescription(
              name: 'note',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'tests': _is.ParameterDescription(
              name: 'tests',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['units'] as _idwbktqj.UnitsEndpoint).pass(
                session,
                params['token'],
                params['unit'],
                note: params['note'],
                tests: params['tests'],
              ),
        ),
        'passIn': _is.MethodConnector(
          name: 'passIn',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'units': _is.ParameterDescription(
              name: 'units',
              type: _is.getType<List<String>>(),
              nullable: false,
            ),
            'goesInWith': _is.ParameterDescription(
              name: 'goesInWith',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'reader': _is.ParameterDescription(
              name: 'reader',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'note': _is.ParameterDescription(
              name: 'note',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['units'] as _idwbktqj.UnitsEndpoint).passIn(
                session,
                params['token'],
                params['units'],
                params['goesInWith'],
                params['reader'],
                note: params['note'],
              ),
        ),
        'land': _is.MethodConnector(
          name: 'land',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'units': _is.ParameterDescription(
              name: 'units',
              type: _is.getType<List<String>>(),
              nullable: false,
            ),
            'message': _is.ParameterDescription(
              name: 'message',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'first': _is.ParameterDescription(
              name: 'first',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
            'alone': _is.ParameterDescription(
              name: 'alone',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
            'pr': _is.ParameterDescription(
              name: 'pr',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['units'] as _idwbktqj.UnitsEndpoint).land(
                session,
                params['token'],
                params['units'],
                params['message'],
                first: params['first'],
                alone: params['alone'],
                pr: params['pr'],
              ),
        ),
        'stopLand': _is.MethodConnector(
          name: 'stopLand',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'named': _is.ParameterDescription(
              name: 'named',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['units'] as _idwbktqj.UnitsEndpoint).stopLand(
                    session,
                    params['token'],
                    params['named'],
                  ),
        ),
        'landLine': _is.MethodConnector(
          name: 'landLine',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'folder': _is.ParameterDescription(
              name: 'folder',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'commit': _is.ParameterDescription(
              name: 'commit',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'message': _is.ParameterDescription(
              name: 'message',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'reads': _is.ParameterDescription(
              name: 'reads',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'dry': _is.ParameterDescription(
              name: 'dry',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['units'] as _idwbktqj.UnitsEndpoint).landLine(
                    session,
                    params['token'],
                    params['folder'],
                    params['commit'],
                    params['message'],
                    reads: params['reads'],
                    dry: params['dry'],
                  ),
        ),
        'commit': _is.MethodConnector(
          name: 'commit',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'message': _is.ParameterDescription(
              name: 'message',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'pr': _is.ParameterDescription(
              name: 'pr',
              type: _is.getType<bool?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['units'] as _idwbktqj.UnitsEndpoint).commit(
                session,
                params['token'],
                params['message'],
                pr: params['pr'],
              ),
        ),
      },
    );
    connectors['wakes'] = _is.EndpointConnector(
      name: 'wakes',
      endpoint: endpoints['wakes']!,
      methodConnectors: {
        'land': _is.MethodConnector(
          name: 'land',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'unit': _is.ParameterDescription(
              name: 'unit',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['wakes'] as _idkdk07p.WakesEndpoint).land(
                session,
                params['token'],
                params['unit'],
              ),
        ),
        'rest': _is.MethodConnector(
          name: 'rest',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['wakes'] as _idkdk07p.WakesEndpoint).rest(
                session,
                params['token'],
                params['name'],
              ),
        ),
        'at': _is.MethodConnector(
          name: 'at',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'time': _is.ParameterDescription(
              name: 'time',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['wakes'] as _idkdk07p.WakesEndpoint).at(
                session,
                params['token'],
                params['time'],
              ),
        ),
        'list': _is.MethodConnector(
          name: 'list',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['wakes'] as _idkdk07p.WakesEndpoint).list(
                session,
                params['token'],
              ),
        ),
        'drop': _is.MethodConnector(
          name: 'drop',
          params: {
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'wake': _is.ParameterDescription(
              name: 'wake',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['wakes'] as _idkdk07p.WakesEndpoint).drop(
                session,
                params['token'],
                params['wake'],
              ),
        ),
      },
    );
  }

  @override
  _is.FutureCallDispatch? get futureCalls {
    return _islq0jtz.FutureCalls();
  }
}
