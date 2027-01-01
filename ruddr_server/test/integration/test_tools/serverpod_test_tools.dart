/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member
// ignore_for_file: no_leading_underscores_for_local_identifiers

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'dart:async' as _ida;
import 'dart:convert' as _idc;
import 'dart:io' as _idi;
import 'dart:typed_data' as _idt;
import 'package:ruddr_cloud_client/src/protocol/machines/site_link_page.dart'
    as _ijnyggib;
import 'package:ruddr_cloud_client/src/protocol/plans/machine_plan_cycle.dart'
    as _iywzmq32;
import 'package:ruddr_cloud_client/src/protocol/plans/machine_plan_name.dart'
    as _isb09lma;
import 'package:ruddr_server/src/generated/account/ruddr_account.dart'
    as _igz9nmnx;
import 'package:ruddr_server/src/generated/account/ruddr_price.dart'
    as _i5poo88b;
import 'package:ruddr_server/src/generated/agents/agent_descriptor.dart'
    as _is60tpj7;
import 'package:ruddr_server/src/generated/agents/agent_kind.dart' as _iz9qp2ye;
import 'package:ruddr_server/src/generated/agents/agent_models.dart'
    as _ic7lec9i;
import 'package:ruddr_server/src/generated/agents/agent_view.dart' as _ilf6m0r6;
import 'package:ruddr_server/src/generated/agents/bring_in_start.dart'
    as _izing8zq;
import 'package:ruddr_server/src/generated/agents/found_event.dart'
    as _ig295a7w;
import 'package:ruddr_server/src/generated/agents/launch_request.dart'
    as _iu2qilf2;
import 'package:ruddr_server/src/generated/agents/message_chip.dart'
    as _ihhibz0x;
import 'package:ruddr_server/src/generated/agents/next_agent.dart' as _inzw1516;
import 'package:ruddr_server/src/generated/agents/pulled_message.dart'
    as _ibh8wwow;
import 'package:ruddr_server/src/generated/agents/pulled_messages.dart'
    as _i6kp6txl;
import 'package:ruddr_server/src/generated/agents/send_fate.dart' as _iz5xf61r;
import 'package:ruddr_server/src/generated/agents/shortcuts_event.dart'
    as _ibe4v3fk;
import 'package:ruddr_server/src/generated/agents/terminal_event.dart'
    as _i2j4fsz9;
import 'package:ruddr_server/src/generated/agents/terminal_view.dart'
    as _ibwqvhse;
import 'package:ruddr_server/src/generated/approvals/approval_answer.dart'
    as _ia09ldd1;
import 'package:ruddr_server/src/generated/calls/app_place.dart' as _it3ac9iu;
import 'package:ruddr_server/src/generated/calls/call_event.dart' as _ire1tavd;
import 'package:ruddr_server/src/generated/calls/call_type.dart' as _i88kr0rk;
import 'package:ruddr_server/src/generated/calls/call_view.dart' as _ittba2hv;
import 'package:ruddr_server/src/generated/calls/device_platform.dart'
    as _i1330vsi;
import 'package:ruddr_server/src/generated/changes/server_changes.dart'
    as _i1w410uf;
import 'package:ruddr_server/src/generated/chats/chat_draft.dart' as _izce5nij;
import 'package:ruddr_server/src/generated/chats/chat_event.dart' as _ifz8elbn;
import 'package:ruddr_server/src/generated/chats/chat_found.dart' as _i9eptmlk;
import 'package:ruddr_server/src/generated/chats/chat_image.dart' as _iq5rt0mt;
import 'package:ruddr_server/src/generated/chats/chat_list_event.dart'
    as _ib6n52i5;
import 'package:ruddr_server/src/generated/chats/chat_on.dart' as _ifl0yf05;
import 'package:ruddr_server/src/generated/chats/chats_found.dart' as _i6j31xwh;
import 'package:ruddr_server/src/generated/chats/command_printed.dart'
    as _inruuzzu;
import 'package:ruddr_server/src/generated/chats/draft_image.dart' as _iqihcwyl;
import 'package:ruddr_server/src/generated/chats/draft_place.dart' as _i7b1k3mo;
import 'package:ruddr_server/src/generated/chats/draft_write.dart' as _iu6obcrp;
import 'package:ruddr_server/src/generated/chats/drafts_event.dart'
    as _if3ozpup;
import 'package:ruddr_server/src/generated/chats/model/chat_history.dart'
    as _ihm8owap;
import 'package:ruddr_server/src/generated/chats/model/chat_model.dart'
    as _i9stdk1s;
import 'package:ruddr_server/src/generated/chats/model/chat_model_event.dart'
    as _ir54syxz;
import 'package:ruddr_server/src/generated/chats/model/chat_view.dart'
    as _i1qw39bd;
import 'package:ruddr_server/src/generated/chats/model/held_chat.dart'
    as _iodsdy6r;
import 'package:ruddr_server/src/generated/chats/new_chat_draft.dart'
    as _i6b8v68g;
import 'package:ruddr_server/src/generated/chats/pause_all_told.dart'
    as _ieyp9ysf;
import 'package:ruddr_server/src/generated/chats/picture_up.dart' as _ig5vblb4;
import 'package:ruddr_server/src/generated/chats/subagent_event.dart'
    as _it9r20dp;
import 'package:ruddr_server/src/generated/chats/subagents_now.dart'
    as _ijlgamhq;
import 'package:ruddr_server/src/generated/decisions/decision_entry.dart'
    as _iclffcjt;
import 'package:ruddr_server/src/generated/decisions/decision_event.dart'
    as _idp4q7fc;
import 'package:ruddr_server/src/generated/decisions/decision_kind.dart'
    as _ig9qb99z;
import 'package:ruddr_server/src/generated/decisions/decision_match.dart'
    as _i5ci4m4n;
import 'package:ruddr_server/src/generated/decisions/decision_view_event.dart'
    as _iab9k7nl;
import 'package:ruddr_server/src/generated/feedback/answer_report_outcome.dart'
    as _isc1gcrz;
import 'package:ruddr_server/src/generated/feedback/answered_wrong.dart'
    as _ig2bro0f;
import 'package:ruddr_server/src/generated/files/files_code.dart' as _ilb0mq6m;
import 'package:ruddr_server/src/generated/files/files_entry.dart' as _i56rni1b;
import 'package:ruddr_server/src/generated/files/files_file.dart' as _ilz0yt1h;
import 'package:ruddr_server/src/generated/files/files_file_event.dart'
    as _irdnhdi6;
import 'package:ruddr_server/src/generated/files/files_linked.dart'
    as _iq1k10v9;
import 'package:ruddr_server/src/generated/files/files_matches.dart'
    as _iuu1zl65;
import 'package:ruddr_server/src/generated/files/files_names.dart' as _iiyy9j30;
import 'package:ruddr_server/src/generated/files/files_noted.dart' as _i0x9932r;
import 'package:ruddr_server/src/generated/files/files_tree_event.dart'
    as _i8oll2mf;
import 'package:ruddr_server/src/generated/files/files_worktree.dart'
    as _ibbbyx05;
import 'package:ruddr_server/src/generated/files/named_file.dart' as _if52gtsk;
import 'package:ruddr_server/src/generated/files/named_text.dart' as _i48h6zuz;
import 'package:ruddr_server/src/generated/future_calls.dart' as _islq0jtz;
import 'package:ruddr_server/src/generated/future_calls_generated_models/routine_calls_time_came_model.dart'
    as _i1l742z0;
import 'package:ruddr_server/src/generated/github/collaborators_event.dart'
    as _ib3n35im;
import 'package:ruddr_server/src/generated/github/issue_found.dart'
    as _it08che0;
import 'package:ruddr_server/src/generated/github/issue_glance.dart'
    as _iiyi3bfd;
import 'package:ruddr_server/src/generated/github/issue_post_sheet.dart'
    as _iw1j5u4w;
import 'package:ruddr_server/src/generated/github/issue_tab.dart' as _isciew2a;
import 'package:ruddr_server/src/generated/github/issues_event.dart'
    as _i5d0hnlu;
import 'package:ruddr_server/src/generated/github/issues_found.dart'
    as _i459caje;
import 'package:ruddr_server/src/generated/github/pull_request_act.dart'
    as _idg5z4wg;
import 'package:ruddr_server/src/generated/github/pull_request_event.dart'
    as _i5nn0gfy;
import 'package:ruddr_server/src/generated/github/pull_request_person.dart'
    as _ix9n3bvk;
import 'package:ruddr_server/src/generated/github/pull_request_place.dart'
    as _ie9k74ep;
import 'package:ruddr_server/src/generated/github/pull_request_standing.dart'
    as _i55w1w55;
import 'package:ruddr_server/src/generated/github/unposted_event.dart'
    as _i3ktkw3i;
import 'package:ruddr_server/src/generated/machine/awake_held.dart'
    as _i552e70f;
import 'package:ruddr_server/src/generated/machine/awake_pick.dart'
    as _ibq8hf8r;
import 'package:ruddr_server/src/generated/machine/disk_event.dart'
    as _iw4m6igo;
import 'package:ruddr_server/src/generated/machine/machine_event.dart'
    as _i5943jan;
import 'package:ruddr_server/src/generated/machine/provider_subscription.dart'
    as _ilt2k78t;
import 'package:ruddr_server/src/generated/machine/subscription_plan.dart'
    as _ifbwupbm;
import 'package:ruddr_server/src/generated/pages/markdown_change.dart'
    as _i5yo7ogr;
import 'package:ruddr_server/src/generated/pages/markdown_saved.dart'
    as _i6pploc9;
import 'package:ruddr_server/src/generated/pages/page.dart' as _i6jhwx2h;
import 'package:ruddr_server/src/generated/pages/page_entry.dart' as _imjfxj41;
import 'package:ruddr_server/src/generated/pages/page_event.dart' as _iln3vrjj;
import 'package:ruddr_server/src/generated/pages/page_file_part.dart'
    as _id683qcd;
import 'package:ruddr_server/src/generated/pages/page_notes.dart' as _if0v2oxw;
import 'package:ruddr_server/src/generated/pages/page_view_event.dart'
    as _im05syic;
import 'package:ruddr_server/src/generated/pages/pages_style.dart' as _izv4c110;
import 'package:ruddr_server/src/generated/pairing/paired_phones_event.dart'
    as _imxpmupt;
import 'package:ruddr_server/src/generated/pairing/pairing_state.dart'
    as _ispte4hx;
import 'package:ruddr_server/src/generated/pairing/pairing_token.dart'
    as _i4e4o6kx;
import 'package:ruddr_server/src/generated/pairing/phone_pairing_event.dart'
    as _ilmc9sj0;
import 'package:ruddr_server/src/generated/projects/artifacts_event.dart'
    as _i45toe5o;
import 'package:ruddr_server/src/generated/projects/note_place.dart'
    as _ivib2mdu;
import 'package:ruddr_server/src/generated/projects/note_view.dart'
    as _i0g739lz;
import 'package:ruddr_server/src/generated/projects/posted_issue.dart'
    as _ii3u2jdn;
import 'package:ruddr_server/src/generated/projects/project_deletion.dart'
    as _if0js9gi;
import 'package:ruddr_server/src/generated/projects/project_event.dart'
    as _i7kvaj6h;
import 'package:ruddr_server/src/generated/projects/project_fit.dart'
    as _ipttmirh;
import 'package:ruddr_server/src/generated/projects/project_folder.dart'
    as _ig2k17o8;
import 'package:ruddr_server/src/generated/projects/project_numbers_event.dart'
    as _i0rrdthp;
import 'package:ruddr_server/src/generated/projects/project_view.dart'
    as _i5opgst2;
import 'package:ruddr_server/src/generated/projects/repository_pulls.dart'
    as _iy62xirw;
import 'package:ruddr_server/src/generated/reviews/review_blame.dart'
    as _i2a16p86;
import 'package:ruddr_server/src/generated/reviews/review_box.dart'
    as _irs2zuic;
import 'package:ruddr_server/src/generated/reviews/review_change_commits.dart'
    as _iagbrq52;
import 'package:ruddr_server/src/generated/reviews/review_changes.dart'
    as _ik9880b3;
import 'package:ruddr_server/src/generated/reviews/review_check_event.dart'
    as _iq20m6bo;
import 'package:ruddr_server/src/generated/reviews/review_check_found.dart'
    as _i6z0yb9d;
import 'package:ruddr_server/src/generated/reviews/review_check_lines.dart'
    as _igi07yo3;
import 'package:ruddr_server/src/generated/reviews/review_code.dart'
    as _i2y0rml6;
import 'package:ruddr_server/src/generated/reviews/review_commit_changes.dart'
    as _ivci8ckf;
import 'package:ruddr_server/src/generated/reviews/review_commit_diff.dart'
    as _ipu49u86;
import 'package:ruddr_server/src/generated/reviews/review_event.dart'
    as _ivwqees2;
import 'package:ruddr_server/src/generated/reviews/review_found_symbol.dart'
    as _i10q24wr;
import 'package:ruddr_server/src/generated/reviews/review_github_thread.dart'
    as _i5jb9qie;
import 'package:ruddr_server/src/generated/reviews/review_lines.dart'
    as _inhllwl4;
import 'package:ruddr_server/src/generated/reviews/review_linked.dart'
    as _i530pi3m;
import 'package:ruddr_server/src/generated/reviews/review_picture.dart'
    as _i7cz12z7;
import 'package:ruddr_server/src/generated/reviews/review_place.dart'
    as _ii08vbso;
import 'package:ruddr_server/src/generated/reviews/review_post_sheet.dart'
    as _ikew8ind;
import 'package:ruddr_server/src/generated/reviews/review_posted.dart'
    as _it1q06u8;
import 'package:ruddr_server/src/generated/reviews/review_side.dart'
    as _ikbun945;
import 'package:ruddr_server/src/generated/reviews/review_symbol_place.dart'
    as _inetmwt8;
import 'package:ruddr_server/src/generated/reviews/review_tests.dart'
    as _ily9wlw9;
import 'package:ruddr_server/src/generated/reviews/review_text.dart'
    as _ibmyhy2k;
import 'package:ruddr_server/src/generated/reviews/review_verdict.dart'
    as _i2j9tn10;
import 'package:ruddr_server/src/generated/reviews/work_event.dart'
    as _i3i4obnl;
import 'package:ruddr_server/src/generated/roles/agent_role.dart' as _inchexlm;
import 'package:ruddr_server/src/generated/roles/role_template.dart'
    as _ihfn8etx;
import 'package:ruddr_server/src/generated/roles/roles_event.dart' as _i2t9a9mb;
import 'package:ruddr_server/src/generated/roles/team_template.dart'
    as _izi3j5yl;
import 'package:ruddr_server/src/generated/roles/template_place.dart'
    as _ivikbtwv;
import 'package:ruddr_server/src/generated/routines/routines_event.dart'
    as _i3xorash;
import 'package:ruddr_server/src/generated/star/star_ask.dart' as _i67h3qj4;
import 'package:ruddr_server/src/generated/star/star_outcome.dart' as _ihahwbag;
import 'package:ruddr_server/src/generated/state/state_block_view.dart'
    as _io0kzfp8;
import 'package:ruddr_server/src/generated/state/state_entry.dart' as _icpaqc6w;
import 'package:ruddr_server/src/generated/state/state_event.dart' as _isimbvdh;
import 'package:ruddr_server/src/generated/state/state_item_kind.dart'
    as _imc3iblo;
import 'package:ruddr_server/src/generated/state/state_unit.dart' as _ijv1o7nt;
import 'package:ruddr_server/src/generated/team/team_member_view.dart'
    as _iraysovv;
import 'package:ruddr_server/src/generated/terminals/chat_terminal.dart'
    as _iggl4a6w;
import 'package:ruddr_server/src/generated/terminals/terminals_event.dart'
    as _iupxkjga;
import 'package:ruddr_server/src/generated/threads/chat_thread.dart'
    as _ism7id8u;
import 'package:ruddr_server/src/generated/threads/quoted_words.dart'
    as _i4vdkbz7;
import 'package:ruddr_server/src/generated/threads/thread_event.dart'
    as _ict4g0a8;
import 'package:ruddr_server/src/generated/timing/scroll_stretch.dart'
    as _it5512g9;
import 'package:ruddr_server/src/generated/transcripts/chat_item.dart'
    as _iykobcz9;
import 'package:ruddr_server/src/generated/transcripts/chat_links.dart'
    as _i0euv3o4;
import 'package:ruddr_server/src/generated/transcripts/chat_map.dart'
    as _ilos77b8;
import 'package:ruddr_server/src/generated/transcripts/chat_page.dart'
    as _in4z0o0f;
import 'package:serverpod/serverpod.dart' as _is;
import 'package:serverpod_test/serverpod_test.dart' as _ist;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/generated/endpoints.dart';
export 'package:serverpod_test/serverpod_test_public_exports.dart';

/// Creates a new test group that takes a callback that can be used to write tests.
/// The callback has two parameters: `sessionBuilder` and `endpoints`.
/// `sessionBuilder` is used to build a `Session` object that represents the server state during an endpoint call and is used to set up scenarios.
/// `endpoints` contains all your Serverpod endpoints and lets you call them:
/// ```dart
/// withServerpod('Given Example endpoint', (sessionBuilder, endpoints) {
///   test('when calling `hello` then should return greeting', () async {
///     final greeting = await endpoints.example.hello(sessionBuilder, 'Michael');
///     expect(greeting, 'Hello Michael');
///   });
/// });
/// ```
///
/// **Configuration options**
///
/// [applyMigrations] Whether pending migrations should be applied when starting Serverpod. Defaults to `true`
///
/// [enableSessionLogging] Whether session logging should be enabled. Defaults to `false`
///
/// [ephemeralDatabase] Whether this group gets its own empty database, created when the group starts and dropped when it finishes. Defaults to `true`.
/// Set this to `false` to use the database configured for [runMode], including a previously seeded database. [configOverride] can still replace that database. The configured database is not created or dropped, so groups that share it cannot run in parallel. [rollbackDatabase] still controls whether writes inside the group are rolled back.
///
/// [rollbackDatabase] Options for when to rollback the database during the test lifecycle.
/// By default `withServerpod` does all database operations inside a transaction that is rolled back after each `test` case.
/// Just like the following enum describes, the behavior of the automatic rollbacks can be configured:
/// ```dart
/// /// Options for when to rollback the database during the test lifecycle.
/// enum RollbackDatabase {
///   /// After each test. This is the default.
///   afterEach,
///
///   /// After all tests.
///   afterAll,
///
///   /// Disable rolling back the database.
///   disabled,
/// }
/// ```
///
/// [runMode] The run mode that Serverpod should be running in. Defaults to `test`.
///
/// [serverpodLoggingMode] The logging mode used when creating Serverpod. Defaults to `ServerpodLoggingMode.normal`
///
/// [serverpodStartTimeout] The timeout to use when starting Serverpod, which connects to the database among other things. Defaults to `Duration(seconds: 120)`.
///
/// [testServerOutputMode] Options for controlling test server output during test execution. Defaults to `TestServerOutputMode.normal`.
/// ```dart
/// /// Options for controlling test server output during test execution.
/// enum TestServerOutputMode {
///   /// Default mode - only stderr is printed (stdout suppressed).
///   /// This hides normal startup/shutdown logs while preserving error messages.
///   normal,
///
///   /// All logging - both stdout and stderr are printed.
///   /// Useful for debugging when you need to see all server output.
///   verbose,
///
///   /// No logging - both stdout and stderr are suppressed.
///   /// Completely silent mode, useful when you don't want any server output.
///   silent,
/// }
/// ```
///
/// [configOverride] A function to override the server configuration. This function is called with
/// the default server configuration after it is loaded from the config/ directory
/// and before it is used to start the server. Use this to override particular
/// settings in the server configuration.
///
/// [databaseInterceptor] Optional interceptor that replaces the default database for each session.
/// See [Serverpod.databaseInterceptor] for more information.
///
/// [testGroupTagsOverride] By default Serverpod test tools tags the `withServerpod` test group with `"integration"`.
/// This is to provide a simple way to only run unit or integration tests.
/// This property allows this tag to be overridden to something else. Defaults to `['integration']`.
///
/// [experimentalFeatures] Optionally specify experimental features. See [Serverpod] for more information.
///
/// [serverDirectory] The server package directory `config/<runMode>.yaml`, `config/passwords.yaml`,
/// and `migrations/<module>/...` are resolved against. Defaults to
/// [Directory.current] at the time the test boots. Pass this when the test
/// isolate's cwd is not the server package root (e.g. running tests from a
/// workspace parent directory) so config and migrations are still loaded
/// from the right place.
@_ist.isTestGroup
void withServerpod(
  String testGroupName,
  _ist.TestClosure<TestEndpoints> testClosure, {
  bool? applyMigrations,
  _is.ServerpodConfig Function(_is.ServerpodConfig)? configOverride,
  _is.DatabaseInterceptor? databaseInterceptor,
  bool? enableSessionLogging,
  bool? ephemeralDatabase,
  _is.ExperimentalFeatures? experimentalFeatures,
  _ist.RollbackDatabase? rollbackDatabase,
  String? runMode,
  _is.RuntimeParametersListBuilder? runtimeParametersBuilder,
  _idi.Directory? serverDirectory,
  _is.ServerpodLoggingMode? serverpodLoggingMode,
  Duration? serverpodStartTimeout,
  List<String>? testGroupTagsOverride,
  _ist.TestServerOutputMode? testServerOutputMode,
}) {
  _ist.buildWithServerpod<_InternalTestEndpoints>(
    testGroupName,
    _ist.TestServerpod(
      testEndpoints: _InternalTestEndpoints(),
      endpoints: Endpoints(),
      serializationManager: Protocol(),
      runMode: runMode,
      applyMigrations: applyMigrations,
      ephemeralDatabase: ephemeralDatabase,
      isDatabaseEnabled: true,
      serverpodLoggingMode: serverpodLoggingMode,
      testServerOutputMode: testServerOutputMode,
      serverDirectory: serverDirectory,
      experimentalFeatures: experimentalFeatures,
      configOverride: configOverride,
      runtimeParametersBuilder: runtimeParametersBuilder,
      databaseInterceptor: databaseInterceptor,
    ),
    maybeRollbackDatabase: rollbackDatabase,
    maybeEnableSessionLogging: enableSessionLogging,
    maybeTestGroupTagsOverride: testGroupTagsOverride,
    maybeServerpodStartTimeout: serverpodStartTimeout,
    maybeTestServerOutputMode: testServerOutputMode,
  )(testClosure);
}

class TestEndpoints {
  late final futureCalls = _FutureCalls();

  late final _AccountEndpoint account;

  late final _AgentsEndpoint agents;

  late final _HooksEndpoint hooks;

  late final _ApprovalsEndpoint approvals;

  late final _CallsEndpoint calls;

  late final _DevicesEndpoint devices;

  late final _ChangesEndpoint changes;

  late final _ChatEndpoint chat;

  late final _ChatsEndpoint chats;

  late final _DraftsEndpoint drafts;

  late final _PicturesEndpoint pictures;

  late final _DecisionsEndpoint decisions;

  late final _FeedbackEndpoint feedback;

  late final _ReportedAnswersEndpoint reportedAnswers;

  late final _FilesEndpoint files;

  late final _IssuesEndpoint issues;

  late final _PullRequestsEndpoint pullRequests;

  late final _UnpostedEndpoint unposted;

  late final _MachineEndpoint machine;

  late final _RuddrEndpoint ruddr;

  late final _PagesEndpoint pages;

  late final _PairingEndpoint pairing;

  late final _NotesEndpoint notes;

  late final _ProjectsEndpoint projects;

  late final _ReviewsEndpoint reviews;

  late final _RolesEndpoint roles;

  late final _RoutinesEndpoint routines;

  late final _RowsEndpoint rows;

  late final _StarEndpoint star;

  late final _StateEndpoint state;

  late final _TeamEndpoint team;

  late final _TerminalsEndpoint terminals;

  late final _ThreadsEndpoint threads;

  late final _UnitsEndpoint units;

  late final _WakesEndpoint wakes;
}

class _InternalTestEndpoints extends TestEndpoints
    implements _ist.InternalTestEndpoints {
  @override
  void initialize(
    _is.SerializationManager serializationManager,
    _is.EndpointDispatch endpoints,
  ) {
    account = _AccountEndpoint(
      endpoints,
      serializationManager,
    );
    agents = _AgentsEndpoint(
      endpoints,
      serializationManager,
    );
    hooks = _HooksEndpoint(
      endpoints,
      serializationManager,
    );
    approvals = _ApprovalsEndpoint(
      endpoints,
      serializationManager,
    );
    calls = _CallsEndpoint(
      endpoints,
      serializationManager,
    );
    devices = _DevicesEndpoint(
      endpoints,
      serializationManager,
    );
    changes = _ChangesEndpoint(
      endpoints,
      serializationManager,
    );
    chat = _ChatEndpoint(
      endpoints,
      serializationManager,
    );
    chats = _ChatsEndpoint(
      endpoints,
      serializationManager,
    );
    drafts = _DraftsEndpoint(
      endpoints,
      serializationManager,
    );
    pictures = _PicturesEndpoint(
      endpoints,
      serializationManager,
    );
    decisions = _DecisionsEndpoint(
      endpoints,
      serializationManager,
    );
    feedback = _FeedbackEndpoint(
      endpoints,
      serializationManager,
    );
    reportedAnswers = _ReportedAnswersEndpoint(
      endpoints,
      serializationManager,
    );
    files = _FilesEndpoint(
      endpoints,
      serializationManager,
    );
    issues = _IssuesEndpoint(
      endpoints,
      serializationManager,
    );
    pullRequests = _PullRequestsEndpoint(
      endpoints,
      serializationManager,
    );
    unposted = _UnpostedEndpoint(
      endpoints,
      serializationManager,
    );
    machine = _MachineEndpoint(
      endpoints,
      serializationManager,
    );
    ruddr = _RuddrEndpoint(
      endpoints,
      serializationManager,
    );
    pages = _PagesEndpoint(
      endpoints,
      serializationManager,
    );
    pairing = _PairingEndpoint(
      endpoints,
      serializationManager,
    );
    notes = _NotesEndpoint(
      endpoints,
      serializationManager,
    );
    projects = _ProjectsEndpoint(
      endpoints,
      serializationManager,
    );
    reviews = _ReviewsEndpoint(
      endpoints,
      serializationManager,
    );
    roles = _RolesEndpoint(
      endpoints,
      serializationManager,
    );
    routines = _RoutinesEndpoint(
      endpoints,
      serializationManager,
    );
    rows = _RowsEndpoint(
      endpoints,
      serializationManager,
    );
    star = _StarEndpoint(
      endpoints,
      serializationManager,
    );
    state = _StateEndpoint(
      endpoints,
      serializationManager,
    );
    team = _TeamEndpoint(
      endpoints,
      serializationManager,
    );
    terminals = _TerminalsEndpoint(
      endpoints,
      serializationManager,
    );
    threads = _ThreadsEndpoint(
      endpoints,
      serializationManager,
    );
    units = _UnitsEndpoint(
      endpoints,
      serializationManager,
    );
    wakes = _WakesEndpoint(
      endpoints,
      serializationManager,
    );
  }
}

class _FutureCalls {
  late final routineCalls = _RoutineCallsFutureCall();
}

class _AccountEndpoint {
  _AccountEndpoint(
    this._endpointDispatch,
    this._serializationManager,
  );

  final _is.EndpointDispatch _endpointDispatch;

  final _is.SerializationManager _serializationManager;

  _ida.Stream<_igz9nmnx.RuddrAccount> watch(
    _ist.TestSessionBuilder sessionBuilder,
  ) {
    var _localTestStreamManager =
        _ist.TestStreamManager<_igz9nmnx.RuddrAccount>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'account',
              method: 'watch',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'account',
              methodName: 'watch',
              arguments: {},
              requestedInputStreams: [],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Future<String> signIn(
    _ist.TestSessionBuilder sessionBuilder, {
    _isb09lma.MachinePlanName? plan,
    _iywzmq32.MachinePlanCycle? cycle,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'account',
            method: 'signIn',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'account',
          methodName: 'signIn',
          parameters: _ist.testObjectToJson({
            'plan': plan,
            'cycle': cycle,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> cancelSignIn(_ist.TestSessionBuilder sessionBuilder) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'account',
            method: 'cancelSignIn',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'account',
          methodName: 'cancelSignIn',
          parameters: _ist.testObjectToJson({}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> signOut(_ist.TestSessionBuilder sessionBuilder) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'account',
            method: 'signOut',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'account',
          methodName: 'signOut',
          parameters: _ist.testObjectToJson({}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> readPlan(
    _ist.TestSessionBuilder sessionBuilder, {
    bool? atFront,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'account',
            method: 'readPlan',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'account',
          methodName: 'readPlan',
          parameters: _ist.testObjectToJson({'atFront': atFront}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_i5poo88b.RuddrPrice?> price(
    _ist.TestSessionBuilder sessionBuilder,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'account',
            method: 'price',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'account',
          methodName: 'price',
          parameters: _ist.testObjectToJson({}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_i5poo88b.RuddrPrice?>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> siteLink(
    _ist.TestSessionBuilder sessionBuilder,
    _ijnyggib.SiteLinkPage page, {
    _isb09lma.MachinePlanName? plan,
    _iywzmq32.MachinePlanCycle? cycle,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'account',
            method: 'siteLink',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'account',
          methodName: 'siteLink',
          parameters: _ist.testObjectToJson({
            'page': page,
            'plan': plan,
            'cycle': cycle,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }
}

class _AgentsEndpoint {
  _AgentsEndpoint(
    this._endpointDispatch,
    this._serializationManager,
  );

  final _is.EndpointDispatch _endpointDispatch;

  final _is.SerializationManager _serializationManager;

  _ida.Future<_ilf6m0r6.AgentView> launch(
    _ist.TestSessionBuilder sessionBuilder,
    _iu2qilf2.LaunchRequest request, {
    String? sendId,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'agents',
            method: 'launch',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'agents',
          methodName: 'launch',
          parameters: _ist.testObjectToJson({
            'request': request,
            'sendId': sendId,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_ilf6m0r6.AgentView>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<List<_is60tpj7.AgentDescriptor>> descriptors(
    _ist.TestSessionBuilder sessionBuilder,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'agents',
            method: 'descriptors',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'agents',
          methodName: 'descriptors',
          parameters: _ist.testObjectToJson({}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<List<_is60tpj7.AgentDescriptor>>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Stream<_ig295a7w.FoundEvent> watchFound(
    _ist.TestSessionBuilder sessionBuilder,
  ) {
    var _localTestStreamManager =
        _ist.TestStreamManager<_ig295a7w.FoundEvent>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'agents',
              method: 'watchFound',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'agents',
              methodName: 'watchFound',
              arguments: {},
              requestedInputStreams: [],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Future<_izing8zq.BringInStart> bringInFound(
    _ist.TestSessionBuilder sessionBuilder,
    _iu2qilf2.LaunchRequest request,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'agents',
            method: 'bringInFound',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'agents',
          methodName: 'bringInFound',
          parameters: _ist.testObjectToJson({'request': request}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_izing8zq.BringInStart>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Stream<_ibe4v3fk.ShortcutsEvent> watchShortcuts(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
  ) {
    var _localTestStreamManager =
        _ist.TestStreamManager<_ibe4v3fk.ShortcutsEvent>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'agents',
              method: 'watchShortcuts',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'agents',
              methodName: 'watchShortcuts',
              arguments: {'chatId': chatId},
              requestedInputStreams: [],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Stream<_ibe4v3fk.ShortcutsEvent> watchShortcutsFor(
    _ist.TestSessionBuilder sessionBuilder,
    _iz9qp2ye.AgentKind kind,
    String folder, {
    String? role,
    int? projectId,
  }) {
    var _localTestStreamManager =
        _ist.TestStreamManager<_ibe4v3fk.ShortcutsEvent>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'agents',
              method: 'watchShortcutsFor',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'agents',
              methodName: 'watchShortcutsFor',
              arguments: {
                'kind': _idc.jsonDecode(_is.SerializationManager.encode(kind)),
                'folder': folder,
                'role': role,
                'projectId': projectId,
              },
              requestedInputStreams: [],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Future<void> interrupt(
    _ist.TestSessionBuilder sessionBuilder,
    String agentId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'agents',
            method: 'interrupt',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'agents',
          methodName: 'interrupt',
          parameters: _ist.testObjectToJson({'agentId': agentId}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_i6kp6txl.PulledMessages?> pullQueue(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'agents',
            method: 'pullQueue',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'agents',
          methodName: 'pullQueue',
          parameters: _ist.testObjectToJson({'chatId': chatId}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_i6kp6txl.PulledMessages?>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<List<_ibh8wwow.PulledMessage>> pullQueueOf(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId, {
    int? threadId,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'agents',
            method: 'pullQueueOf',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'agents',
          methodName: 'pullQueueOf',
          parameters: _ist.testObjectToJson({
            'chatId': chatId,
            'threadId': threadId,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<List<_ibh8wwow.PulledMessage>>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Stream<_i2j4fsz9.TerminalEvent> sizedTerminal(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
    _ida.Stream<_ibwqvhse.TerminalView> view,
  ) {
    var _localTestStreamManager =
        _ist.TestStreamManager<_i2j4fsz9.TerminalEvent>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'agents',
              method: 'sizedTerminal',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'agents',
              methodName: 'sizedTerminal',
              arguments: {'chatId': chatId},
              requestedInputStreams: ['view'],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {'view': view},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Future<void> pause(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId, {
    bool? now,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'agents',
            method: 'pause',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'agents',
          methodName: 'pause',
          parameters: _ist.testObjectToJson({
            'chatId': chatId,
            'now': now,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_ilf6m0r6.AgentView> resume(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'agents',
            method: 'resume',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'agents',
          methodName: 'resume',
          parameters: _ist.testObjectToJson({'chatId': chatId}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_ilf6m0r6.AgentView>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_ilf6m0r6.AgentView> startFresh(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'agents',
            method: 'startFresh',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'agents',
          methodName: 'startFresh',
          parameters: _ist.testObjectToJson({'chatId': chatId}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_ilf6m0r6.AgentView>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_ilf6m0r6.AgentView> undoFresh(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'agents',
            method: 'undoFresh',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'agents',
          methodName: 'undoFresh',
          parameters: _ist.testObjectToJson({'chatId': chatId}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_ilf6m0r6.AgentView>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> archive(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'agents',
            method: 'archive',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'agents',
          methodName: 'archive',
          parameters: _ist.testObjectToJson({'chatId': chatId}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> reopen(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'agents',
            method: 'reopen',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'agents',
          methodName: 'reopen',
          parameters: _ist.testObjectToJson({'chatId': chatId}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_ilf6m0r6.AgentView> startTeam(
    _ist.TestSessionBuilder sessionBuilder,
    String cwd,
    _izi3j5yl.TeamTemplate template, {
    String? name,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'agents',
            method: 'startTeam',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'agents',
          methodName: 'startTeam',
          parameters: _ist.testObjectToJson({
            'cwd': cwd,
            'template': template,
            'name': name,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_ilf6m0r6.AgentView>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> pauseAll(
    _ist.TestSessionBuilder sessionBuilder, {
    bool? now,
    bool? compactFirst,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'agents',
            method: 'pauseAll',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'agents',
          methodName: 'pauseAll',
          parameters: _ist.testObjectToJson({
            'now': now,
            'compactFirst': compactFirst,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Stream<_ieyp9ysf.PauseAllTold> watchPauseAll(
    _ist.TestSessionBuilder sessionBuilder,
  ) {
    var _localTestStreamManager =
        _ist.TestStreamManager<_ieyp9ysf.PauseAllTold>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'agents',
              method: 'watchPauseAll',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'agents',
              methodName: 'watchPauseAll',
              arguments: {},
              requestedInputStreams: [],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Future<void> setResumesAfterRestart(
    _ist.TestSessionBuilder sessionBuilder,
    bool on,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'agents',
            method: 'setResumesAfterRestart',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'agents',
          methodName: 'setResumesAfterRestart',
          parameters: _ist.testObjectToJson({'on': on}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<List<int>> resumeAll(
    _ist.TestSessionBuilder sessionBuilder,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'agents',
            method: 'resumeAll',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'agents',
          methodName: 'resumeAll',
          parameters: _ist.testObjectToJson({}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<List<int>>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> resumeInterrupted(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'agents',
            method: 'resumeInterrupted',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'agents',
          methodName: 'resumeInterrupted',
          parameters: _ist.testObjectToJson({'chatId': chatId}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<List<int>> resumeAllInterrupted(
    _ist.TestSessionBuilder sessionBuilder,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'agents',
            method: 'resumeAllInterrupted',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'agents',
          methodName: 'resumeAllInterrupted',
          parameters: _ist.testObjectToJson({}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<List<int>>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<List<int>> updateAll(
    _ist.TestSessionBuilder sessionBuilder,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'agents',
            method: 'updateAll',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'agents',
          methodName: 'updateAll',
          parameters: _ist.testObjectToJson({}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<List<int>>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<List<_ic7lec9i.AgentModels>> models(
    _ist.TestSessionBuilder sessionBuilder,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'agents',
            method: 'models',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'agents',
          methodName: 'models',
          parameters: _ist.testObjectToJson({}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<List<_ic7lec9i.AgentModels>>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> pick(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
    String model,
    String effort,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'agents',
            method: 'pick',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'agents',
          methodName: 'pick',
          parameters: _ist.testObjectToJson({
            'chatId': chatId,
            'model': model,
            'effort': effort,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> pickAgent(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
    _inzw1516.NextAgent next,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'agents',
            method: 'pickAgent',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'agents',
          methodName: 'pickAgent',
          parameters: _ist.testObjectToJson({
            'chatId': chatId,
            'next': next,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> pickSubscription(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
    int? subscriptionId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'agents',
            method: 'pickSubscription',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'agents',
          methodName: 'pickSubscription',
          parameters: _ist.testObjectToJson({
            'chatId': chatId,
            'subscriptionId': subscriptionId,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> pinSubscription(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
    bool pinned,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'agents',
            method: 'pinSubscription',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'agents',
          methodName: 'pinSubscription',
          parameters: _ist.testObjectToJson({
            'chatId': chatId,
            'pinned': pinned,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<bool> sendToChat(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
    String text, {
    List<_iq5rt0mt.ChatImage>? images,
    bool? keepsDraft,
    List<_ihhibz0x.MessageChip>? chips,
    String? sendId,
    bool? stopsLoop,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'agents',
            method: 'sendToChat',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'agents',
          methodName: 'sendToChat',
          parameters: _ist.testObjectToJson({
            'chatId': chatId,
            'text': text,
            'images': images,
            'keepsDraft': keepsDraft,
            'chips': chips,
            'sendId': sendId,
            'stopsLoop': stopsLoop,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<bool>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_iz5xf61r.SendFate> sendFate(
    _ist.TestSessionBuilder sessionBuilder,
    String sendId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'agents',
            method: 'sendFate',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'agents',
          methodName: 'sendFate',
          parameters: _ist.testObjectToJson({'sendId': sendId}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_iz5xf61r.SendFate>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> cancel(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
    String messageId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'agents',
            method: 'cancel',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'agents',
          methodName: 'cancel',
          parameters: _ist.testObjectToJson({
            'chatId': chatId,
            'messageId': messageId,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<bool> sendAgain(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
    String messageId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'agents',
            method: 'sendAgain',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'agents',
          methodName: 'sendAgain',
          parameters: _ist.testObjectToJson({
            'chatId': chatId,
            'messageId': messageId,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<bool>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }
}

class _HooksEndpoint {
  _HooksEndpoint(
    this._endpointDispatch,
    this._serializationManager,
  );

  final _is.EndpointDispatch _endpointDispatch;

  final _is.SerializationManager _serializationManager;

  _ida.Future<void> statusLine(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String terminal,
    String input,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'hooks',
            method: 'statusLine',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'hooks',
          methodName: 'statusLine',
          parameters: _ist.testObjectToJson({
            'token': token,
            'terminal': terminal,
            'input': input,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> stop(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String input,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'hooks',
            method: 'stop',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'hooks',
          methodName: 'stop',
          parameters: _ist.testObjectToJson({
            'token': token,
            'input': input,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }
}

class _ApprovalsEndpoint {
  _ApprovalsEndpoint(
    this._endpointDispatch,
    this._serializationManager,
  );

  final _is.EndpointDispatch _endpointDispatch;

  final _is.SerializationManager _serializationManager;

  _ida.Future<_ia09ldd1.ApprovalAnswer> answer(
    _ist.TestSessionBuilder sessionBuilder,
    String approvalId,
    bool allow, {
    String? message,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'approvals',
            method: 'answer',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'approvals',
          methodName: 'answer',
          parameters: _ist.testObjectToJson({
            'approvalId': approvalId,
            'allow': allow,
            'message': message,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_ia09ldd1.ApprovalAnswer>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }
}

class _CallsEndpoint {
  _CallsEndpoint(
    this._endpointDispatch,
    this._serializationManager,
  );

  final _is.EndpointDispatch _endpointDispatch;

  final _is.SerializationManager _serializationManager;

  _ida.Stream<_ire1tavd.CallEvent> watch(
    _ist.TestSessionBuilder sessionBuilder,
    _ida.Stream<_it3ac9iu.AppPlace> place,
  ) {
    var _localTestStreamManager = _ist.TestStreamManager<_ire1tavd.CallEvent>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'calls',
              method: 'watch',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'calls',
              methodName: 'watch',
              arguments: {},
              requestedInputStreams: ['place'],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {'place': place},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Future<_ittba2hv.CallView?> read(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
    _i88kr0rk.CallType type,
    int? decisionId,
    String? approvalId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'calls',
            method: 'read',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'calls',
          methodName: 'read',
          parameters: _ist.testObjectToJson({
            'chatId': chatId,
            'type': type,
            'decisionId': decisionId,
            'approvalId': approvalId,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_ittba2hv.CallView?>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }
}

class _DevicesEndpoint {
  _DevicesEndpoint(
    this._endpointDispatch,
    this._serializationManager,
  );

  final _is.EndpointDispatch _endpointDispatch;

  final _is.SerializationManager _serializationManager;

  _ida.Future<void> register(
    _ist.TestSessionBuilder sessionBuilder,
    _i1330vsi.DevicePlatform platform,
    String fcmToken, {
    String? noteKey,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'devices',
            method: 'register',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'devices',
          methodName: 'register',
          parameters: _ist.testObjectToJson({
            'platform': platform,
            'fcmToken': fcmToken,
            'noteKey': noteKey,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> scrolled(
    _ist.TestSessionBuilder sessionBuilder,
    List<_it5512g9.ScrollStretch> stretches, {
    String? version,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'devices',
            method: 'scrolled',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'devices',
          methodName: 'scrolled',
          parameters: _ist.testObjectToJson({
            'stretches': stretches,
            'version': version,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }
}

class _ChangesEndpoint {
  _ChangesEndpoint(
    this._endpointDispatch,
    this._serializationManager,
  );

  final _is.EndpointDispatch _endpointDispatch;

  final _is.SerializationManager _serializationManager;

  _ida.Future<_i1w410uf.ServerChanges> list(
    _ist.TestSessionBuilder sessionBuilder, {
    String? held,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'changes',
            method: 'list',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'changes',
          methodName: 'list',
          parameters: _ist.testObjectToJson({'held': held}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_i1w410uf.ServerChanges>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }
}

class _ChatEndpoint {
  _ChatEndpoint(
    this._endpointDispatch,
    this._serializationManager,
  );

  final _is.EndpointDispatch _endpointDispatch;

  final _is.SerializationManager _serializationManager;

  _ida.Future<_in4z0o0f.ChatPage> page(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId, {
    String? before,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'chat',
            method: 'page',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'chat',
          methodName: 'page',
          parameters: _ist.testObjectToJson({
            'chatId': chatId,
            'before': before,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_in4z0o0f.ChatPage>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_i9stdk1s.ChatModel> model(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId, {
    bool? cards,
    bool? holdsNone,
    bool? messagesFirst,
    bool? recentUnits,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'chat',
            method: 'model',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'chat',
          methodName: 'model',
          parameters: _ist.testObjectToJson({
            'chatId': chatId,
            'cards': cards,
            'holdsNone': holdsNone,
            'messagesFirst': messagesFirst,
            'recentUnits': recentUnits,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_i9stdk1s.ChatModel>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_ihm8owap.ChatHistory> history(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
    String before, {
    bool? pieces,
    bool? holdsNone,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'chat',
            method: 'history',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'chat',
          methodName: 'history',
          parameters: _ist.testObjectToJson({
            'chatId': chatId,
            'before': before,
            'pieces': pieces,
            'holdsNone': holdsNone,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_ihm8owap.ChatHistory>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_ihm8owap.ChatHistory> fill(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
    String key, {
    bool? holdsNone,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'chat',
            method: 'fill',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'chat',
          methodName: 'fill',
          parameters: _ist.testObjectToJson({
            'chatId': chatId,
            'key': key,
            'holdsNone': holdsNone,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_ihm8owap.ChatHistory>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_iykobcz9.ChatItem> item(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
    String wholeAt,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'chat',
            method: 'item',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'chat',
          methodName: 'item',
          parameters: _ist.testObjectToJson({
            'chatId': chatId,
            'wholeAt': wholeAt,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_iykobcz9.ChatItem>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_iykobcz9.ChatItem> message(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
    String itemId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'chat',
            method: 'message',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'chat',
          methodName: 'message',
          parameters: _ist.testObjectToJson({
            'chatId': chatId,
            'itemId': itemId,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_iykobcz9.ChatItem>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_ilos77b8.ChatMap> map(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'chat',
            method: 'map',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'chat',
          methodName: 'map',
          parameters: _ist.testObjectToJson({'chatId': chatId}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_ilos77b8.ChatMap>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_i0euv3o4.ChatLinks> links(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'chat',
            method: 'links',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'chat',
          methodName: 'links',
          parameters: _ist.testObjectToJson({'chatId': chatId}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_i0euv3o4.ChatLinks>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_idt.ByteData?> artifactPicture(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
    String url,
    bool dark,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'chat',
            method: 'artifactPicture',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'chat',
          methodName: 'artifactPicture',
          parameters: _ist.testObjectToJson({
            'chatId': chatId,
            'url': url,
            'dark': dark,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_idt.ByteData?>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> removeLink(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
    String url,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'chat',
            method: 'removeLink',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'chat',
          methodName: 'removeLink',
          parameters: _ist.testObjectToJson({
            'chatId': chatId,
            'url': url,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Stream<_ifl0yf05.ChatOn> watchOn(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
  ) {
    var _localTestStreamManager = _ist.TestStreamManager<_ifl0yf05.ChatOn>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'chat',
              method: 'watchOn',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'chat',
              methodName: 'watchOn',
              arguments: {'chatId': chatId},
              requestedInputStreams: [],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Future<void> unlink(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
    String repository,
    int number,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'chat',
            method: 'unlink',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'chat',
          methodName: 'unlink',
          parameters: _ist.testObjectToJson({
            'chatId': chatId,
            'repository': repository,
            'number': number,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Stream<_ifz8elbn.ChatEvent> watch(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
  ) {
    var _localTestStreamManager = _ist.TestStreamManager<_ifz8elbn.ChatEvent>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'chat',
              method: 'watch',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'chat',
              methodName: 'watch',
              arguments: {'chatId': chatId},
              requestedInputStreams: [],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Stream<_ijlgamhq.SubagentsNow> watchSubagents(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
  ) {
    var _localTestStreamManager =
        _ist.TestStreamManager<_ijlgamhq.SubagentsNow>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'chat',
              method: 'watchSubagents',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'chat',
              methodName: 'watchSubagents',
              arguments: {'chatId': chatId},
              requestedInputStreams: [],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Stream<_it9r20dp.SubagentEvent> watchSubagent(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
    String id,
  ) {
    var _localTestStreamManager =
        _ist.TestStreamManager<_it9r20dp.SubagentEvent>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'chat',
              method: 'watchSubagent',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'chat',
              methodName: 'watchSubagent',
              arguments: {
                'chatId': chatId,
                'id': id,
              },
              requestedInputStreams: [],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Future<_in4z0o0f.ChatPage> subagentPage(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
    String id, {
    String? before,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'chat',
            method: 'subagentPage',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'chat',
          methodName: 'subagentPage',
          parameters: _ist.testObjectToJson({
            'chatId': chatId,
            'id': id,
            'before': before,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_in4z0o0f.ChatPage>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Stream<_i9eptmlk.ChatFound> findSubagent(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
    String id,
    String words,
  ) {
    var _localTestStreamManager = _ist.TestStreamManager<_i9eptmlk.ChatFound>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'chat',
              method: 'findSubagent',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'chat',
              methodName: 'findSubagent',
              arguments: {
                'chatId': chatId,
                'id': id,
                'words': words,
              },
              requestedInputStreams: [],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Stream<_inruuzzu.CommandPrinted> watchCommand(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
    String id,
  ) {
    var _localTestStreamManager =
        _ist.TestStreamManager<_inruuzzu.CommandPrinted>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'chat',
              method: 'watchCommand',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'chat',
              methodName: 'watchCommand',
              arguments: {
                'chatId': chatId,
                'id': id,
              },
              requestedInputStreams: [],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Stream<_i9eptmlk.ChatFound> find(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
    String words,
  ) {
    var _localTestStreamManager = _ist.TestStreamManager<_i9eptmlk.ChatFound>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'chat',
              method: 'find',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'chat',
              methodName: 'find',
              arguments: {
                'chatId': chatId,
                'words': words,
              },
              requestedInputStreams: [],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Future<_izce5nij.ChatDraft> setDraft(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
    String text, {
    List<_iqihcwyl.DraftImage>? images,
    List<_ihhibz0x.MessageChip>? chips,
    String? extra,
    Duration? typedAgo,
    int? typedOver,
    _iu6obcrp.DraftWrite? write,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'chat',
            method: 'setDraft',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'chat',
          methodName: 'setDraft',
          parameters: _ist.testObjectToJson({
            'chatId': chatId,
            'text': text,
            'images': images,
            'chips': chips,
            'extra': extra,
            'typedAgo': typedAgo,
            'typedOver': typedOver,
            'write': write,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_izce5nij.ChatDraft>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_izce5nij.ChatDraft> stage(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
    String text, {
    List<_iqihcwyl.DraftImage>? images,
    List<_ihhibz0x.MessageChip>? chips,
    String? extra,
    String? sendId,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'chat',
            method: 'stage',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'chat',
          methodName: 'stage',
          parameters: _ist.testObjectToJson({
            'chatId': chatId,
            'text': text,
            'images': images,
            'chips': chips,
            'extra': extra,
            'sendId': sendId,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_izce5nij.ChatDraft>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_izce5nij.ChatDraft> bringBack(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
    int stagedId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'chat',
            method: 'bringBack',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'chat',
          methodName: 'bringBack',
          parameters: _ist.testObjectToJson({
            'chatId': chatId,
            'stagedId': stagedId,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_izce5nij.ChatDraft>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_izce5nij.ChatDraft> discardStaged(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
    int stagedId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'chat',
            method: 'discardStaged',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'chat',
          methodName: 'discardStaged',
          parameters: _ist.testObjectToJson({
            'chatId': chatId,
            'stagedId': stagedId,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_izce5nij.ChatDraft>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_idt.ByteData> image(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
    String imageId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'chat',
            method: 'image',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'chat',
          methodName: 'image',
          parameters: _ist.testObjectToJson({
            'chatId': chatId,
            'imageId': imageId,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_idt.ByteData>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }
}

class _ChatsEndpoint {
  _ChatsEndpoint(
    this._endpointDispatch,
    this._serializationManager,
  );

  final _is.EndpointDispatch _endpointDispatch;

  final _is.SerializationManager _serializationManager;

  _ida.Stream<_ib6n52i5.ChatListEvent> watchList(
    _ist.TestSessionBuilder sessionBuilder, {
    bool? agents,
  }) {
    var _localTestStreamManager =
        _ist.TestStreamManager<_ib6n52i5.ChatListEvent>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'chats',
              method: 'watchList',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'chats',
              methodName: 'watchList',
              arguments: {'agents': agents},
              requestedInputStreams: [],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Stream<_ir54syxz.ChatModelEvent> watchModels(
    _ist.TestSessionBuilder sessionBuilder,
    _i1qw39bd.ChatView? view, {
    bool? cards,
    bool? holdsNone,
    List<_iodsdy6r.HeldChat>? holds,
    bool? recentUnits,
    int? shows,
  }) {
    var _localTestStreamManager =
        _ist.TestStreamManager<_ir54syxz.ChatModelEvent>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'chats',
              method: 'watchModels',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'chats',
              methodName: 'watchModels',
              arguments: {
                'view': _idc.jsonDecode(_is.SerializationManager.encode(view)),
                'cards': cards,
                'holdsNone': holdsNone,
                'holds': holds,
                'recentUnits': recentUnits,
                'shows': shows,
              },
              requestedInputStreams: [],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Stream<_i6j31xwh.ChatsFound> findSaid(
    _ist.TestSessionBuilder sessionBuilder,
    String words,
  ) {
    var _localTestStreamManager =
        _ist.TestStreamManager<_i6j31xwh.ChatsFound>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'chats',
              method: 'findSaid',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'chats',
              methodName: 'findSaid',
              arguments: {'words': words},
              requestedInputStreams: [],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Future<void> rename(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
    String? name,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'chats',
            method: 'rename',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'chats',
          methodName: 'rename',
          parameters: _ist.testObjectToJson({
            'chatId': chatId,
            'name': name,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> setRole(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
    String? role,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'chats',
            method: 'setRole',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'chats',
          methodName: 'setRole',
          parameters: _ist.testObjectToJson({
            'chatId': chatId,
            'role': role,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> delete(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'chats',
            method: 'delete',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'chats',
          methodName: 'delete',
          parameters: _ist.testObjectToJson({'chatId': chatId}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> seen(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId, {
    bool? shows,
    DateTime? upTo,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'chats',
            method: 'seen',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'chats',
          methodName: 'seen',
          parameters: _ist.testObjectToJson({
            'chatId': chatId,
            'shows': shows,
            'upTo': upTo,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> compact(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'chats',
            method: 'compact',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'chats',
          methodName: 'compact',
          parameters: _ist.testObjectToJson({'chatId': chatId}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> setAutoCompact(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
    bool on,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'chats',
            method: 'setAutoCompact',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'chats',
          methodName: 'setAutoCompact',
          parameters: _ist.testObjectToJson({
            'chatId': chatId,
            'on': on,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> renameByAgent(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String? chat,
    String name,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'chats',
            method: 'renameByAgent',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'chats',
          methodName: 'renameByAgent',
          parameters: _ist.testObjectToJson({
            'token': token,
            'chat': chat,
            'name': name,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> archiveByAgent(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String? chat,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'chats',
            method: 'archiveByAgent',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'chats',
          methodName: 'archiveByAgent',
          parameters: _ist.testObjectToJson({
            'token': token,
            'chat': chat,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> deleteByAgent(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String? chat,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'chats',
            method: 'deleteByAgent',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'chats',
          methodName: 'deleteByAgent',
          parameters: _ist.testObjectToJson({
            'token': token,
            'chat': chat,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> listByAgent(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'chats',
            method: 'listByAgent',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'chats',
          methodName: 'listByAgent',
          parameters: _ist.testObjectToJson({'token': token}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }
}

class _DraftsEndpoint {
  _DraftsEndpoint(
    this._endpointDispatch,
    this._serializationManager,
  );

  final _is.EndpointDispatch _endpointDispatch;

  final _is.SerializationManager _serializationManager;

  _ida.Stream<_if3ozpup.DraftsEvent> watch(
    _ist.TestSessionBuilder sessionBuilder,
  ) {
    var _localTestStreamManager =
        _ist.TestStreamManager<_if3ozpup.DraftsEvent>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'drafts',
              method: 'watch',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'drafts',
              methodName: 'watch',
              arguments: {},
              requestedInputStreams: [],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Future<_izce5nij.ChatDraft> set(
    _ist.TestSessionBuilder sessionBuilder,
    _i7b1k3mo.DraftPlace place,
    String text, {
    List<_iqihcwyl.DraftImage>? images,
    List<_ihhibz0x.MessageChip>? chips,
    String? title,
    _i6b8v68g.NewChatDraft? newChat,
    String? extra,
    Duration? typedAgo,
    int? typedOver,
    _iu6obcrp.DraftWrite? write,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'drafts',
            method: 'set',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'drafts',
          methodName: 'set',
          parameters: _ist.testObjectToJson({
            'place': place,
            'text': text,
            'images': images,
            'chips': chips,
            'title': title,
            'newChat': newChat,
            'extra': extra,
            'typedAgo': typedAgo,
            'typedOver': typedOver,
            'write': write,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_izce5nij.ChatDraft>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> putUp(
    _ist.TestSessionBuilder sessionBuilder,
    _iq5rt0mt.ChatImage image,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'drafts',
            method: 'putUp',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'drafts',
          methodName: 'putUp',
          parameters: _ist.testObjectToJson({'image': image}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_idt.ByteData> image(
    _ist.TestSessionBuilder sessionBuilder,
    String id,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'drafts',
            method: 'image',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'drafts',
          methodName: 'image',
          parameters: _ist.testObjectToJson({'id': id}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_idt.ByteData>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }
}

class _PicturesEndpoint {
  _PicturesEndpoint(
    this._endpointDispatch,
    this._serializationManager,
  );

  final _is.EndpointDispatch _endpointDispatch;

  final _is.SerializationManager _serializationManager;

  _ida.Future<_ig5vblb4.PictureUp> begin(
    _ist.TestSessionBuilder sessionBuilder,
    String name,
    String key,
    int size,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'pictures',
            method: 'begin',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'pictures',
          methodName: 'begin',
          parameters: _ist.testObjectToJson({
            'name': name,
            'key': key,
            'size': size,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_ig5vblb4.PictureUp>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }
}

class _DecisionsEndpoint {
  _DecisionsEndpoint(
    this._endpointDispatch,
    this._serializationManager,
  );

  final _is.EndpointDispatch _endpointDispatch;

  final _is.SerializationManager _serializationManager;

  _ida.Future<String> open(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String topic,
    _ig9qb99z.DecisionKind kind,
    bool waits,
    String? goesOnWith,
    String markdown, {
    String? pageAt,
    String? pageOn,
    String? fromNote,
    String? checkAnswer,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'decisions',
            method: 'open',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'decisions',
          methodName: 'open',
          parameters: _ist.testObjectToJson({
            'token': token,
            'topic': topic,
            'kind': kind,
            'waits': waits,
            'goesOnWith': goesOnWith,
            'markdown': markdown,
            'pageAt': pageAt,
            'pageOn': pageOn,
            'fromNote': fromNote,
            'checkAnswer': checkAnswer,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> ask(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String input,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'decisions',
            method: 'ask',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'decisions',
          methodName: 'ask',
          parameters: _ist.testObjectToJson({
            'token': token,
            'input': input,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> show(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String id,
    int? version,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'decisions',
            method: 'show',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'decisions',
          methodName: 'show',
          parameters: _ist.testObjectToJson({
            'token': token,
            'id': id,
            'version': version,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> patch(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String id,
    String block,
    String markdown,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'decisions',
            method: 'patch',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'decisions',
          methodName: 'patch',
          parameters: _ist.testObjectToJson({
            'token': token,
            'id': id,
            'block': block,
            'markdown': markdown,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> addCaptures(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String id,
    List<String> paths,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'decisions',
            method: 'addCaptures',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'decisions',
          methodName: 'addCaptures',
          parameters: _ist.testObjectToJson({
            'token': token,
            'id': id,
            'paths': paths,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> wait(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String id,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'decisions',
            method: 'wait',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'decisions',
          methodName: 'wait',
          parameters: _ist.testObjectToJson({
            'token': token,
            'id': id,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> settle(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String id,
    List<String> options,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'decisions',
            method: 'settle',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'decisions',
          methodName: 'settle',
          parameters: _ist.testObjectToJson({
            'token': token,
            'id': id,
            'options': options,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> withdraw(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String id,
    String reason,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'decisions',
            method: 'withdraw',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'decisions',
          methodName: 'withdraw',
          parameters: _ist.testObjectToJson({
            'token': token,
            'id': id,
            'reason': reason,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> link(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String id,
    List<String> commits, {
    String? folder,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'decisions',
            method: 'link',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'decisions',
          methodName: 'link',
          parameters: _ist.testObjectToJson({
            'token': token,
            'id': id,
            'commits': commits,
            'folder': folder,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> listOpen(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'decisions',
            method: 'listOpen',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'decisions',
          methodName: 'listOpen',
          parameters: _ist.testObjectToJson({'token': token}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> find(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String text,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'decisions',
            method: 'find',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'decisions',
          methodName: 'find',
          parameters: _ist.testObjectToJson({
            'token': token,
            'text': text,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> reply(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String id,
    String note,
    String markdown,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'decisions',
            method: 'reply',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'decisions',
          methodName: 'reply',
          parameters: _ist.testObjectToJson({
            'token': token,
            'id': id,
            'note': note,
            'markdown': markdown,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Stream<_idp4q7fc.DecisionEvent> watch(
    _ist.TestSessionBuilder sessionBuilder,
  ) {
    var _localTestStreamManager =
        _ist.TestStreamManager<_idp4q7fc.DecisionEvent>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'decisions',
              method: 'watch',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'decisions',
              methodName: 'watch',
              arguments: {},
              requestedInputStreams: [],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Stream<_iab9k7nl.DecisionViewEvent> get(
    _ist.TestSessionBuilder sessionBuilder,
    int decisionId,
    int? version,
  ) {
    var _localTestStreamManager =
        _ist.TestStreamManager<_iab9k7nl.DecisionViewEvent>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'decisions',
              method: 'get',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'decisions',
              methodName: 'get',
              arguments: {
                'decisionId': decisionId,
                'version': version,
              },
              requestedInputStreams: [],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Future<List<_i5ci4m4n.DecisionMatch>> search(
    _ist.TestSessionBuilder sessionBuilder,
    String text, {
    int? projectId,
    int? chatId,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'decisions',
            method: 'search',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'decisions',
          methodName: 'search',
          parameters: _ist.testObjectToJson({
            'text': text,
            'projectId': projectId,
            'chatId': chatId,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<List<_i5ci4m4n.DecisionMatch>>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_idt.ByteData> capture(
    _ist.TestSessionBuilder sessionBuilder,
    int decisionId,
    String name,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'decisions',
            method: 'capture',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'decisions',
          methodName: 'capture',
          parameters: _ist.testObjectToJson({
            'decisionId': decisionId,
            'name': name,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_idt.ByteData>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_iclffcjt.DecisionEntry> note(
    _ist.TestSessionBuilder sessionBuilder,
    int decisionId,
    int version,
    String pin,
    String text, {
    String? path,
    String? element,
    String? address,
    int? pageVersion,
    List<_iq5rt0mt.ChatImage>? images,
    List<_ihhibz0x.MessageChip>? chips,
    _i4vdkbz7.QuotedWords? words,
    String? sendId,
    _i7b1k3mo.DraftPlace? box,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'decisions',
            method: 'note',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'decisions',
          methodName: 'note',
          parameters: _ist.testObjectToJson({
            'decisionId': decisionId,
            'version': version,
            'pin': pin,
            'text': text,
            'path': path,
            'element': element,
            'address': address,
            'pageVersion': pageVersion,
            'images': images,
            'chips': chips,
            'words': words,
            'sendId': sendId,
            'box': box,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_iclffcjt.DecisionEntry>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_iclffcjt.DecisionEntry> answer(
    _ist.TestSessionBuilder sessionBuilder,
    int decisionId,
    int version,
    List<String> options,
    String? note, {
    List<_iq5rt0mt.ChatImage>? images,
    List<_ihhibz0x.MessageChip>? chips,
    bool? withNotes,
    String? sendId,
    _i7b1k3mo.DraftPlace? box,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'decisions',
            method: 'answer',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'decisions',
          methodName: 'answer',
          parameters: _ist.testObjectToJson({
            'decisionId': decisionId,
            'version': version,
            'options': options,
            'note': note,
            'images': images,
            'chips': chips,
            'withNotes': withNotes,
            'sendId': sendId,
            'box': box,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_iclffcjt.DecisionEntry>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> delete(
    _ist.TestSessionBuilder sessionBuilder,
    int decisionId,
    String note,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'decisions',
            method: 'delete',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'decisions',
          methodName: 'delete',
          parameters: _ist.testObjectToJson({
            'decisionId': decisionId,
            'note': note,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_iclffcjt.DecisionEntry> edit(
    _ist.TestSessionBuilder sessionBuilder,
    int decisionId,
    String note,
    String text, {
    List<_iq5rt0mt.ChatImage>? images,
    List<_ihhibz0x.MessageChip>? chips,
    String? sendId,
    _i7b1k3mo.DraftPlace? box,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'decisions',
            method: 'edit',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'decisions',
          methodName: 'edit',
          parameters: _ist.testObjectToJson({
            'decisionId': decisionId,
            'note': note,
            'text': text,
            'images': images,
            'chips': chips,
            'sendId': sendId,
            'box': box,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_iclffcjt.DecisionEntry>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> seen(
    _ist.TestSessionBuilder sessionBuilder,
    int decisionId, {
    int? version,
    int? upTo,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'decisions',
            method: 'seen',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'decisions',
          methodName: 'seen',
          parameters: _ist.testObjectToJson({
            'decisionId': decisionId,
            'version': version,
            'upTo': upTo,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }
}

class _FeedbackEndpoint {
  _FeedbackEndpoint(
    this._endpointDispatch,
    this._serializationManager,
  );

  final _is.EndpointDispatch _endpointDispatch;

  final _is.SerializationManager _serializationManager;

  _ida.Future<_isc1gcrz.AnswerReportOutcome> answer(
    _ist.TestSessionBuilder sessionBuilder,
    _ig2bro0f.AnsweredWrong answer, {
    String? sendId,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'feedback',
            method: 'answer',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'feedback',
          methodName: 'answer',
          parameters: _ist.testObjectToJson({
            'answer': answer,
            'sendId': sendId,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_isc1gcrz.AnswerReportOutcome>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }
}

class _ReportedAnswersEndpoint {
  _ReportedAnswersEndpoint(
    this._endpointDispatch,
    this._serializationManager,
  );

  final _is.EndpointDispatch _endpointDispatch;

  final _is.SerializationManager _serializationManager;

  _ida.Future<String> list(
    _ist.TestSessionBuilder sessionBuilder, {
    required bool onlyNew,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reportedAnswers',
            method: 'list',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reportedAnswers',
          methodName: 'list',
          parameters: _ist.testObjectToJson({'onlyNew': onlyNew}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> show(
    _ist.TestSessionBuilder sessionBuilder,
    String id,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reportedAnswers',
            method: 'show',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reportedAnswers',
          methodName: 'show',
          parameters: _ist.testObjectToJson({'id': id}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> remove(
    _ist.TestSessionBuilder sessionBuilder,
    String id,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reportedAnswers',
            method: 'remove',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reportedAnswers',
          methodName: 'remove',
          parameters: _ist.testObjectToJson({'id': id}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }
}

class _FilesEndpoint {
  _FilesEndpoint(
    this._endpointDispatch,
    this._serializationManager,
  );

  final _is.EndpointDispatch _endpointDispatch;

  final _is.SerializationManager _serializationManager;

  _ida.Future<List<_ibbbyx05.FilesWorktree>> worktrees(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'files',
            method: 'worktrees',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'files',
          methodName: 'worktrees',
          parameters: _ist.testObjectToJson({'projectId': projectId}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<List<_ibbbyx05.FilesWorktree>>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Stream<_i8oll2mf.FilesTreeEvent> watchFilesTree(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    String worktree,
  ) {
    var _localTestStreamManager =
        _ist.TestStreamManager<_i8oll2mf.FilesTreeEvent>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'files',
              method: 'watchFilesTree',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'files',
              methodName: 'watchFilesTree',
              arguments: {
                'projectId': projectId,
                'worktree': worktree,
              },
              requestedInputStreams: [],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Stream<_irdnhdi6.FilesFileEvent> watchFile(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    String worktree,
    String path,
  ) {
    var _localTestStreamManager =
        _ist.TestStreamManager<_irdnhdi6.FilesFileEvent>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'files',
              method: 'watchFile',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'files',
              methodName: 'watchFile',
              arguments: {
                'projectId': projectId,
                'worktree': worktree,
                'path': path,
              },
              requestedInputStreams: [],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Future<List<_i56rni1b.FilesEntry>> tree(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    String worktree,
    String folder,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'files',
            method: 'tree',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'files',
          methodName: 'tree',
          parameters: _ist.testObjectToJson({
            'projectId': projectId,
            'worktree': worktree,
            'folder': folder,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<List<_i56rni1b.FilesEntry>>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<List<_i56rni1b.FilesEntry>> machineFolder(
    _ist.TestSessionBuilder sessionBuilder,
    String path,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'files',
            method: 'machineFolder',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'files',
          methodName: 'machineFolder',
          parameters: _ist.testObjectToJson({'path': path}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<List<_i56rni1b.FilesEntry>>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_ilz0yt1h.FilesFile> file(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    String worktree,
    String path,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'files',
            method: 'file',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'files',
          methodName: 'file',
          parameters: _ist.testObjectToJson({
            'projectId': projectId,
            'worktree': worktree,
            'path': path,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_ilz0yt1h.FilesFile>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_ilb0mq6m.FilesCode?> code(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    String worktree,
    String path,
    String hash,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'files',
            method: 'code',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'files',
          methodName: 'code',
          parameters: _ist.testObjectToJson({
            'projectId': projectId,
            'worktree': worktree,
            'path': path,
            'hash': hash,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_ilb0mq6m.FilesCode?>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<List<_inetmwt8.ReviewSymbolPlace>> places(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    String worktree,
    String path,
    int line,
    int start,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'files',
            method: 'places',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'files',
          methodName: 'places',
          parameters: _ist.testObjectToJson({
            'projectId': projectId,
            'worktree': worktree,
            'path': path,
            'line': line,
            'start': start,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<List<_inetmwt8.ReviewSymbolPlace>>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_i2a16p86.ReviewBlame?> blame(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    String worktree,
    String path,
    String hash,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'files',
            method: 'blame',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'files',
          methodName: 'blame',
          parameters: _ist.testObjectToJson({
            'projectId': projectId,
            'worktree': worktree,
            'path': path,
            'hash': hash,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_i2a16p86.ReviewBlame?>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String?> hover(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    String worktree,
    String path,
    int line,
    int start,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'files',
            method: 'hover',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'files',
          methodName: 'hover',
          parameters: _ist.testObjectToJson({
            'projectId': projectId,
            'worktree': worktree,
            'path': path,
            'line': line,
            'start': start,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String?>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<List<_ii08vbso.ReviewPlace>> definition(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    String worktree,
    String path,
    int line,
    int start,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'files',
            method: 'definition',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'files',
          methodName: 'definition',
          parameters: _ist.testObjectToJson({
            'projectId': projectId,
            'worktree': worktree,
            'path': path,
            'line': line,
            'start': start,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<List<_ii08vbso.ReviewPlace>>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<List<_ii08vbso.ReviewPlace>> usages(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    String worktree,
    String path,
    int line,
    int start,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'files',
            method: 'usages',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'files',
          methodName: 'usages',
          parameters: _ist.testObjectToJson({
            'projectId': projectId,
            'worktree': worktree,
            'path': path,
            'line': line,
            'start': start,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<List<_ii08vbso.ReviewPlace>>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<List<_ii08vbso.ReviewPlace>> implementations(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    String worktree,
    String path,
    int line,
    int start,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'files',
            method: 'implementations',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'files',
          methodName: 'implementations',
          parameters: _ist.testObjectToJson({
            'projectId': projectId,
            'worktree': worktree,
            'path': path,
            'line': line,
            'start': start,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<List<_ii08vbso.ReviewPlace>>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<List<_if52gtsk.NamedFile>> named(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
    List<_i48h6zuz.NamedText> texts,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'files',
            method: 'named',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'files',
          methodName: 'named',
          parameters: _ist.testObjectToJson({
            'chatId': chatId,
            'texts': texts,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<List<_if52gtsk.NamedFile>>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_iiyy9j30.FilesNames> findByName(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    String worktree,
    String words,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'files',
            method: 'findByName',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'files',
          methodName: 'findByName',
          parameters: _ist.testObjectToJson({
            'projectId': projectId,
            'worktree': worktree,
            'words': words,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_iiyy9j30.FilesNames>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_iuu1zl65.FilesMatches> findWords(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    String worktree,
    String words,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'files',
            method: 'findWords',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'files',
          methodName: 'findWords',
          parameters: _ist.testObjectToJson({
            'projectId': projectId,
            'worktree': worktree,
            'words': words,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_iuu1zl65.FilesMatches>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_iiyy9j30.FilesNames> findByNameInReview(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    String folder,
    String words,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'files',
            method: 'findByNameInReview',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'files',
          methodName: 'findByNameInReview',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'folder': folder,
            'words': words,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_iiyy9j30.FilesNames>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_iuu1zl65.FilesMatches> findWordsInReview(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    String folder,
    String words,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'files',
            method: 'findWordsInReview',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'files',
          methodName: 'findWordsInReview',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'folder': folder,
            'words': words,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_iuu1zl65.FilesMatches>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<int?> writer(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    String worktree,
    String path,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'files',
            method: 'writer',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'files',
          methodName: 'writer',
          parameters: _ist.testObjectToJson({
            'projectId': projectId,
            'worktree': worktree,
            'path': path,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<int?>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_ism7id8u.ChatThread> note(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    String worktree,
    String path,
    int first,
    int last,
    String text, {
    String? topic,
    int? chatId,
    List<_iq5rt0mt.ChatImage>? images,
    List<_ihhibz0x.MessageChip>? chips,
    String? sendId,
    _i7b1k3mo.DraftPlace? box,
    _i0x9932r.FilesNoted? noted,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'files',
            method: 'note',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'files',
          methodName: 'note',
          parameters: _ist.testObjectToJson({
            'projectId': projectId,
            'worktree': worktree,
            'path': path,
            'first': first,
            'last': last,
            'text': text,
            'topic': topic,
            'chatId': chatId,
            'images': images,
            'chips': chips,
            'sendId': sendId,
            'box': box,
            'noted': noted,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_ism7id8u.ChatThread>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_i6pploc9.MarkdownSaved> save(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    String worktree,
    String path,
    String opened,
    List<_i5yo7ogr.MarkdownChange> changes,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'files',
            method: 'save',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'files',
          methodName: 'save',
          parameters: _ist.testObjectToJson({
            'projectId': projectId,
            'worktree': worktree,
            'path': path,
            'opened': opened,
            'changes': changes,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_i6pploc9.MarkdownSaved>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> page(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    String worktree,
    String path, {
    bool? hasLetters,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'files',
            method: 'page',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'files',
          methodName: 'page',
          parameters: _ist.testObjectToJson({
            'projectId': projectId,
            'worktree': worktree,
            'path': path,
            'hasLetters': hasLetters,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_idt.ByteData> pageFile(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    String worktree,
    String path,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'files',
            method: 'pageFile',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'files',
          methodName: 'pageFile',
          parameters: _ist.testObjectToJson({
            'projectId': projectId,
            'worktree': worktree,
            'path': path,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_idt.ByteData>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_id683qcd.PageFilePart> pageFilePart(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    String worktree,
    String path,
    int? first,
    int? last,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'files',
            method: 'pageFilePart',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'files',
          methodName: 'pageFilePart',
          parameters: _ist.testObjectToJson({
            'projectId': projectId,
            'worktree': worktree,
            'path': path,
            'first': first,
            'last': last,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_id683qcd.PageFilePart>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_iq1k10v9.FilesLinked?> linked(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    String worktree,
    String from,
    String address,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'files',
            method: 'linked',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'files',
          methodName: 'linked',
          parameters: _ist.testObjectToJson({
            'projectId': projectId,
            'worktree': worktree,
            'from': from,
            'address': address,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_iq1k10v9.FilesLinked?>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Stream<_ict4g0a8.ThreadEvent> notes(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    String worktree,
  ) {
    var _localTestStreamManager =
        _ist.TestStreamManager<_ict4g0a8.ThreadEvent>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'files',
              method: 'notes',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'files',
              methodName: 'notes',
              arguments: {
                'projectId': projectId,
                'worktree': worktree,
              },
              requestedInputStreams: [],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }
}

class _IssuesEndpoint {
  _IssuesEndpoint(
    this._endpointDispatch,
    this._serializationManager,
  );

  final _is.EndpointDispatch _endpointDispatch;

  final _is.SerializationManager _serializationManager;

  _ida.Stream<_iiyi3bfd.IssueGlance> watch(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    int number, {
    String? repository,
  }) {
    var _localTestStreamManager =
        _ist.TestStreamManager<_iiyi3bfd.IssueGlance>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'issues',
              method: 'watch',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'issues',
              methodName: 'watch',
              arguments: {
                'projectId': projectId,
                'number': number,
                'repository': repository,
              },
              requestedInputStreams: [],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Future<String?> reply(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    int number,
    String words, {
    String? repository,
    bool? joins,
    _i7b1k3mo.DraftPlace? box,
    int? takes,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'issues',
            method: 'reply',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'issues',
          methodName: 'reply',
          parameters: _ist.testObjectToJson({
            'projectId': projectId,
            'number': number,
            'words': words,
            'repository': repository,
            'joins': joins,
            'box': box,
            'takes': takes,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String?>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> replyFromBox(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    int number, {
    String? repository,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'issues',
            method: 'replyFromBox',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'issues',
          methodName: 'replyFromBox',
          parameters: _ist.testObjectToJson({
            'projectId': projectId,
            'number': number,
            'repository': repository,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> discardReply(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    int number, {
    String? repository,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'issues',
            method: 'discardReply',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'issues',
          methodName: 'discardReply',
          parameters: _ist.testObjectToJson({
            'projectId': projectId,
            'number': number,
            'repository': repository,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_iw1j5u4w.IssuePostSheet> postSheet(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    int number, {
    String? repository,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'issues',
            method: 'postSheet',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'issues',
          methodName: 'postSheet',
          parameters: _ist.testObjectToJson({
            'projectId': projectId,
            'number': number,
            'repository': repository,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_iw1j5u4w.IssuePostSheet>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> post(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    int number,
    String words, {
    String? repository,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'issues',
            method: 'post',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'issues',
          methodName: 'post',
          parameters: _ist.testObjectToJson({
            'projectId': projectId,
            'number': number,
            'words': words,
            'repository': repository,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Stream<_i5d0hnlu.IssuesEvent> watchOpen(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
  ) {
    var _localTestStreamManager =
        _ist.TestStreamManager<_i5d0hnlu.IssuesEvent>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'issues',
              method: 'watchOpen',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'issues',
              methodName: 'watchOpen',
              arguments: {'projectId': projectId},
              requestedInputStreams: [],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Future<void> lookedAt(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    _isciew2a.IssueTab tab,
    DateTime upTo,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'issues',
            method: 'lookedAt',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'issues',
          methodName: 'lookedAt',
          parameters: _ist.testObjectToJson({
            'projectId': projectId,
            'tab': tab,
            'upTo': upTo,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<List<_it08che0.IssueFound>> find(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    _isciew2a.IssueTab tab,
    String words,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'issues',
            method: 'find',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'issues',
          methodName: 'find',
          parameters: _ist.testObjectToJson({
            'projectId': projectId,
            'tab': tab,
            'words': words,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<List<_it08che0.IssueFound>>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_i459caje.IssuesFound> findAll(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    _isciew2a.IssueTab tab,
    String words,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'issues',
            method: 'findAll',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'issues',
          methodName: 'findAll',
          parameters: _ist.testObjectToJson({
            'projectId': projectId,
            'tab': tab,
            'words': words,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_i459caje.IssuesFound>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> giveTo(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    int number,
    int chatId,
    String ask, {
    List<_ihhibz0x.MessageChip>? chips,
    String? sendId,
    _i7b1k3mo.DraftPlace? box,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'issues',
            method: 'giveTo',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'issues',
          methodName: 'giveTo',
          parameters: _ist.testObjectToJson({
            'projectId': projectId,
            'number': number,
            'chatId': chatId,
            'ask': ask,
            'chips': chips,
            'sendId': sendId,
            'box': box,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> startCoordinator(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    int number,
    _iu2qilf2.LaunchRequest request, {
    String? element,
    String? text,
    _i4vdkbz7.QuotedWords? words,
    List<_iq5rt0mt.ChatImage>? images,
    List<_ihhibz0x.MessageChip>? chips,
    bool? draft,
    String? sendId,
    _i7b1k3mo.DraftPlace? box,
    int? takes,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'issues',
            method: 'startCoordinator',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'issues',
          methodName: 'startCoordinator',
          parameters: _ist.testObjectToJson({
            'projectId': projectId,
            'number': number,
            'request': request,
            'element': element,
            'text': text,
            'words': words,
            'images': images,
            'chips': chips,
            'draft': draft,
            'sendId': sendId,
            'box': box,
            'takes': takes,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> takeBack(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    int number,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'issues',
            method: 'takeBack',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'issues',
          methodName: 'takeBack',
          parameters: _ist.testObjectToJson({
            'projectId': projectId,
            'number': number,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_i6jhwx2h.Page> open(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    int number, {
    String? repository,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'issues',
            method: 'open',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'issues',
          methodName: 'open',
          parameters: _ist.testObjectToJson({
            'projectId': projectId,
            'number': number,
            'repository': repository,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_i6jhwx2h.Page>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_imjfxj41.PageEntry> noteTo(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    int number,
    int chatId,
    String element,
    String text, {
    _i4vdkbz7.QuotedWords? words,
    List<_iq5rt0mt.ChatImage>? images,
    List<_ihhibz0x.MessageChip>? chips,
    bool? draft,
    String? sendId,
    _i7b1k3mo.DraftPlace? box,
    int? takes,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'issues',
            method: 'noteTo',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'issues',
          methodName: 'noteTo',
          parameters: _ist.testObjectToJson({
            'projectId': projectId,
            'number': number,
            'chatId': chatId,
            'element': element,
            'text': text,
            'words': words,
            'images': images,
            'chips': chips,
            'draft': draft,
            'sendId': sendId,
            'box': box,
            'takes': takes,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_imjfxj41.PageEntry>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_imjfxj41.PageEntry> askDraft(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    int number,
    String? note,
    String text, {
    List<_ihhibz0x.MessageChip>? chips,
    String? repository,
    String? sendId,
    _i7b1k3mo.DraftPlace? box,
    bool? keepsDraft,
    int? takes,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'issues',
            method: 'askDraft',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'issues',
          methodName: 'askDraft',
          parameters: _ist.testObjectToJson({
            'projectId': projectId,
            'number': number,
            'note': note,
            'text': text,
            'chips': chips,
            'repository': repository,
            'sendId': sendId,
            'box': box,
            'keepsDraft': keepsDraft,
            'takes': takes,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_imjfxj41.PageEntry>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> seen(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    int number,
    int upTo, {
    String? repository,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'issues',
            method: 'seen',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'issues',
          methodName: 'seen',
          parameters: _ist.testObjectToJson({
            'projectId': projectId,
            'number': number,
            'upTo': upTo,
            'repository': repository,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_izce5nij.ChatDraft> setDraft(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    int number,
    String text, {
    bool? note,
    String? repository,
    List<_iqihcwyl.DraftImage>? images,
    List<_ihhibz0x.MessageChip>? chips,
    String? extra,
    Duration? typedAgo,
    int? typedOver,
    _iu6obcrp.DraftWrite? write,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'issues',
            method: 'setDraft',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'issues',
          methodName: 'setDraft',
          parameters: _ist.testObjectToJson({
            'projectId': projectId,
            'number': number,
            'text': text,
            'note': note,
            'repository': repository,
            'images': images,
            'chips': chips,
            'extra': extra,
            'typedAgo': typedAgo,
            'typedOver': typedOver,
            'write': write,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_izce5nij.ChatDraft>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }
}

class _PullRequestsEndpoint {
  _PullRequestsEndpoint(
    this._endpointDispatch,
    this._serializationManager,
  );

  final _is.EndpointDispatch _endpointDispatch;

  final _is.SerializationManager _serializationManager;

  _ida.Stream<_i5nn0gfy.PullRequestEvent> watch(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
  ) {
    var _localTestStreamManager =
        _ist.TestStreamManager<_i5nn0gfy.PullRequestEvent>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'pullRequests',
              method: 'watch',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'pullRequests',
              methodName: 'watch',
              arguments: {'projectId': projectId},
              requestedInputStreams: [],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Future<void> pin(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    int number,
    bool pinned,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'pullRequests',
            method: 'pin',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'pullRequests',
          methodName: 'pin',
          parameters: _ist.testObjectToJson({
            'projectId': projectId,
            'number': number,
            'pinned': pinned,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> ignore(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    int number,
    bool ignored,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'pullRequests',
            method: 'ignore',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'pullRequests',
          methodName: 'ignore',
          parameters: _ist.testObjectToJson({
            'projectId': projectId,
            'number': number,
            'ignored': ignored,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_i55w1w55.PullRequestStanding> act(
    _ist.TestSessionBuilder sessionBuilder,
    _ie9k74ep.PullRequestPlace on,
    _idg5z4wg.PullRequestAct act, {
    String? word,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'pullRequests',
            method: 'act',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'pullRequests',
          methodName: 'act',
          parameters: _ist.testObjectToJson({
            'on': on,
            'act': act,
            'word': word,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_i55w1w55.PullRequestStanding>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_i55w1w55.PullRequestStanding> ask(
    _ist.TestSessionBuilder sessionBuilder,
    _ie9k74ep.PullRequestPlace on,
    List<String> people,
    List<String> teams,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'pullRequests',
            method: 'ask',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'pullRequests',
          methodName: 'ask',
          parameters: _ist.testObjectToJson({
            'on': on,
            'people': people,
            'teams': teams,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_i55w1w55.PullRequestStanding>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_i55w1w55.PullRequestStanding> takeBack(
    _ist.TestSessionBuilder sessionBuilder,
    _ie9k74ep.PullRequestPlace on,
    List<String> people,
    List<String> teams,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'pullRequests',
            method: 'takeBack',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'pullRequests',
          methodName: 'takeBack',
          parameters: _ist.testObjectToJson({
            'on': on,
            'people': people,
            'teams': teams,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_i55w1w55.PullRequestStanding>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<List<_ix9n3bvk.PullRequestPerson>> people(
    _ist.TestSessionBuilder sessionBuilder,
    _ie9k74ep.PullRequestPlace on,
    String find,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'pullRequests',
            method: 'people',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'pullRequests',
          methodName: 'people',
          parameters: _ist.testObjectToJson({
            'on': on,
            'find': find,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<List<_ix9n3bvk.PullRequestPerson>>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Stream<_ib3n35im.CollaboratorsEvent> collaborators(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
  ) {
    var _localTestStreamManager =
        _ist.TestStreamManager<_ib3n35im.CollaboratorsEvent>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'pullRequests',
              method: 'collaborators',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'pullRequests',
              methodName: 'collaborators',
              arguments: {'projectId': projectId},
              requestedInputStreams: [],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Future<void> addCollaborator(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    String login,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'pullRequests',
            method: 'addCollaborator',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'pullRequests',
          methodName: 'addCollaborator',
          parameters: _ist.testObjectToJson({
            'projectId': projectId,
            'login': login,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> removeCollaborator(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    String login,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'pullRequests',
            method: 'removeCollaborator',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'pullRequests',
          methodName: 'removeCollaborator',
          parameters: _ist.testObjectToJson({
            'projectId': projectId,
            'login': login,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }
}

class _UnpostedEndpoint {
  _UnpostedEndpoint(
    this._endpointDispatch,
    this._serializationManager,
  );

  final _is.EndpointDispatch _endpointDispatch;

  final _is.SerializationManager _serializationManager;

  _ida.Stream<_i3ktkw3i.UnpostedEvent> watch(
    _ist.TestSessionBuilder sessionBuilder,
    int? projectId,
  ) {
    var _localTestStreamManager =
        _ist.TestStreamManager<_i3ktkw3i.UnpostedEvent>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'unposted',
              method: 'watch',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'unposted',
              methodName: 'watch',
              arguments: {'projectId': projectId},
              requestedInputStreams: [],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Future<String> drop(
    _ist.TestSessionBuilder sessionBuilder,
    String key,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'unposted',
            method: 'drop',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'unposted',
          methodName: 'drop',
          parameters: _ist.testObjectToJson({'key': key}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> dropDraft(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    String note,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'unposted',
            method: 'dropDraft',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'unposted',
          methodName: 'dropDraft',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'note': note,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> dropReply(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    int number, {
    String? repository,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'unposted',
            method: 'dropReply',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'unposted',
          methodName: 'dropReply',
          parameters: _ist.testObjectToJson({
            'projectId': projectId,
            'number': number,
            'repository': repository,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> restore(
    _ist.TestSessionBuilder sessionBuilder,
    String dropped,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'unposted',
            method: 'restore',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'unposted',
          methodName: 'restore',
          parameters: _ist.testObjectToJson({'dropped': dropped}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }
}

class _MachineEndpoint {
  _MachineEndpoint(
    this._endpointDispatch,
    this._serializationManager,
  );

  final _is.EndpointDispatch _endpointDispatch;

  final _is.SerializationManager _serializationManager;

  _ida.Stream<_i5943jan.MachineEvent> watch(
    _ist.TestSessionBuilder sessionBuilder,
  ) {
    var _localTestStreamManager =
        _ist.TestStreamManager<_i5943jan.MachineEvent>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'machine',
              method: 'watch',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'machine',
              methodName: 'watch',
              arguments: {},
              requestedInputStreams: [],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Future<void> startCore(_ist.TestSessionBuilder sessionBuilder) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'machine',
            method: 'startCore',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'machine',
          methodName: 'startCore',
          parameters: _ist.testObjectToJson({}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> add(
    _ist.TestSessionBuilder sessionBuilder,
    String what,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'machine',
            method: 'add',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'machine',
          methodName: 'add',
          parameters: _ist.testObjectToJson({'what': what}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String?> signInAgent(
    _ist.TestSessionBuilder sessionBuilder,
    _iz9qp2ye.AgentKind agent, {
    String? way,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'machine',
            method: 'signInAgent',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'machine',
          methodName: 'signInAgent',
          parameters: _ist.testObjectToJson({
            'agent': agent,
            'way': way,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String?>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> cancelAgentSignIn(
    _ist.TestSessionBuilder sessionBuilder,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'machine',
            method: 'cancelAgentSignIn',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'machine',
          methodName: 'cancelAgentSignIn',
          parameters: _ist.testObjectToJson({}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> lookForAgents(
    _ist.TestSessionBuilder sessionBuilder,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'machine',
            method: 'lookForAgents',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'machine',
          methodName: 'lookForAgents',
          parameters: _ist.testObjectToJson({}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> readAgentSignIn(
    _ist.TestSessionBuilder sessionBuilder,
    _iz9qp2ye.AgentKind agent,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'machine',
            method: 'readAgentSignIn',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'machine',
          methodName: 'readAgentSignIn',
          parameters: _ist.testObjectToJson({'agent': agent}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String?> rename(
    _ist.TestSessionBuilder sessionBuilder,
    String name,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'machine',
            method: 'rename',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'machine',
          methodName: 'rename',
          parameters: _ist.testObjectToJson({'name': name}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String?>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> setAwakePick(
    _ist.TestSessionBuilder sessionBuilder,
    _ibq8hf8r.AwakePick pick,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'machine',
            method: 'setAwakePick',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'machine',
          methodName: 'setAwakePick',
          parameters: _ist.testObjectToJson({'pick': pick}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Stream<bool> awakeHeld(
    _ist.TestSessionBuilder sessionBuilder,
    _ida.Stream<_i552e70f.AwakeHeld> says,
  ) {
    var _localTestStreamManager = _ist.TestStreamManager<bool>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'machine',
              method: 'awakeHeld',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'machine',
              methodName: 'awakeHeld',
              arguments: {},
              requestedInputStreams: ['says'],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {'says': says},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Future<void> goesToSleep(_ist.TestSessionBuilder sessionBuilder) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'machine',
            method: 'goesToSleep',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'machine',
          methodName: 'goesToSleep',
          parameters: _ist.testObjectToJson({}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> wokeUp(_ist.TestSessionBuilder sessionBuilder) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'machine',
            method: 'wokeUp',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'machine',
          methodName: 'wokeUp',
          parameters: _ist.testObjectToJson({}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<bool> restart(_ist.TestSessionBuilder sessionBuilder) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'machine',
            method: 'restart',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'machine',
          methodName: 'restart',
          parameters: _ist.testObjectToJson({}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<bool>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Stream<_iw4m6igo.DiskEvent> watchDisk(
    _ist.TestSessionBuilder sessionBuilder,
  ) {
    var _localTestStreamManager = _ist.TestStreamManager<_iw4m6igo.DiskEvent>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'machine',
              method: 'watchDisk',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'machine',
              methodName: 'watchDisk',
              arguments: {},
              requestedInputStreams: [],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Future<void> measureDisk(_ist.TestSessionBuilder sessionBuilder) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'machine',
            method: 'measureDisk',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'machine',
          methodName: 'measureDisk',
          parameters: _ist.testObjectToJson({}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> startLoop(_ist.TestSessionBuilder sessionBuilder) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'machine',
            method: 'startLoop',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'machine',
          methodName: 'startLoop',
          parameters: _ist.testObjectToJson({}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> readProviders(
    _ist.TestSessionBuilder sessionBuilder,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'machine',
            method: 'readProviders',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'machine',
          methodName: 'readProviders',
          parameters: _ist.testObjectToJson({}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_ilt2k78t.ProviderSubscription> keepSubscription(
    _ist.TestSessionBuilder sessionBuilder,
    String name,
    String token, {
    _ifbwupbm.SubscriptionPlan? plan,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'machine',
            method: 'keepSubscription',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'machine',
          methodName: 'keepSubscription',
          parameters: _ist.testObjectToJson({
            'name': name,
            'token': token,
            'plan': plan,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_ilt2k78t.ProviderSubscription>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> addSubscription(
    _ist.TestSessionBuilder sessionBuilder,
    String name,
    String token, {
    _ifbwupbm.SubscriptionPlan? plan,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'machine',
            method: 'addSubscription',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'machine',
          methodName: 'addSubscription',
          parameters: _ist.testObjectToJson({
            'name': name,
            'token': token,
            'plan': plan,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Stream<_i2j4fsz9.TerminalEvent> signInSubscription(
    _ist.TestSessionBuilder sessionBuilder,
    _iz9qp2ye.AgentKind agent,
    _ida.Stream<_ibwqvhse.TerminalView> view,
  ) {
    var _localTestStreamManager =
        _ist.TestStreamManager<_i2j4fsz9.TerminalEvent>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'machine',
              method: 'signInSubscription',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'machine',
              methodName: 'signInSubscription',
              arguments: {
                'agent': _idc.jsonDecode(
                  _is.SerializationManager.encode(agent),
                ),
              },
              requestedInputStreams: ['view'],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {'view': view},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Future<void> setSubscriptionPlan(
    _ist.TestSessionBuilder sessionBuilder,
    int id,
    _ifbwupbm.SubscriptionPlan plan,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'machine',
            method: 'setSubscriptionPlan',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'machine',
          methodName: 'setSubscriptionPlan',
          parameters: _ist.testObjectToJson({
            'id': id,
            'plan': plan,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> removeSubscription(
    _ist.TestSessionBuilder sessionBuilder,
    int id,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'machine',
            method: 'removeSubscription',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'machine',
          methodName: 'removeSubscription',
          parameters: _ist.testObjectToJson({'id': id}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> resetUsage(
    _ist.TestSessionBuilder sessionBuilder,
    _iz9qp2ye.AgentKind agent,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'machine',
            method: 'resetUsage',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'machine',
          methodName: 'resetUsage',
          parameters: _ist.testObjectToJson({'agent': agent}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }
}

class _RuddrEndpoint {
  _RuddrEndpoint(
    this._endpointDispatch,
    this._serializationManager,
  );

  final _is.EndpointDispatch _endpointDispatch;

  final _is.SerializationManager _serializationManager;

  _ida.Future<String> identify(_ist.TestSessionBuilder sessionBuilder) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'ruddr',
            method: 'identify',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'ruddr',
          methodName: 'identify',
          parameters: _ist.testObjectToJson({}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> savings(
    _ist.TestSessionBuilder sessionBuilder,
    int days,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'ruddr',
            method: 'savings',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'ruddr',
          methodName: 'savings',
          parameters: _ist.testObjectToJson({'days': days}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }
}

class _PagesEndpoint {
  _PagesEndpoint(
    this._endpointDispatch,
    this._serializationManager,
  );

  final _is.EndpointDispatch _endpointDispatch;

  final _is.SerializationManager _serializationManager;

  _ida.Future<String> open(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String file,
    String topic,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'pages',
            method: 'open',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'pages',
          methodName: 'open',
          parameters: _ist.testObjectToJson({
            'token': token,
            'file': file,
            'topic': topic,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> create(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String topic,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'pages',
            method: 'create',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'pages',
          methodName: 'create',
          parameters: _ist.testObjectToJson({
            'token': token,
            'topic': topic,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> shot(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String address,
    String capture, {
    String? topic,
    String? file,
    String? on,
    String? out,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'pages',
            method: 'shot',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'pages',
          methodName: 'shot',
          parameters: _ist.testObjectToJson({
            'token': token,
            'address': address,
            'capture': capture,
            'topic': topic,
            'file': file,
            'on': on,
            'out': out,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> kit(
    _ist.TestSessionBuilder sessionBuilder, {
    bool? hasLetters,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'pages',
            method: 'kit',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'pages',
          methodName: 'kit',
          parameters: _ist.testObjectToJson({'hasLetters': hasLetters}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> publish(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String topic,
    List<String> answers,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'pages',
            method: 'publish',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'pages',
          methodName: 'publish',
          parameters: _ist.testObjectToJson({
            'token': token,
            'topic': topic,
            'answers': answers,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> publishWithDecision(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String topic,
    List<String> answers,
    String decision, {
    bool? several,
    String? pageAt,
    String? pageOn,
    String? fromNote,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'pages',
            method: 'publishWithDecision',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'pages',
          methodName: 'publishWithDecision',
          parameters: _ist.testObjectToJson({
            'token': token,
            'topic': topic,
            'answers': answers,
            'decision': decision,
            'several': several,
            'pageAt': pageAt,
            'pageOn': pageOn,
            'fromNote': fromNote,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> drop(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String topic,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'pages',
            method: 'drop',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'pages',
          methodName: 'drop',
          parameters: _ist.testObjectToJson({
            'token': token,
            'topic': topic,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> reply(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String note,
    String markdown,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'pages',
            method: 'reply',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'pages',
          methodName: 'reply',
          parameters: _ist.testObjectToJson({
            'token': token,
            'note': note,
            'markdown': markdown,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> draft(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String note,
    String markdown,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'pages',
            method: 'draft',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'pages',
          methodName: 'draft',
          parameters: _ist.testObjectToJson({
            'token': token,
            'note': note,
            'markdown': markdown,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> openNote(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String topic,
    String on,
    String markdown, {
    String? at,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'pages',
            method: 'openNote',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'pages',
          methodName: 'openNote',
          parameters: _ist.testObjectToJson({
            'token': token,
            'topic': topic,
            'on': on,
            'markdown': markdown,
            'at': at,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> showNote(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String note,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'pages',
            method: 'showNote',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'pages',
          methodName: 'showNote',
          parameters: _ist.testObjectToJson({
            'token': token,
            'note': note,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> listNotes(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String topic,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'pages',
            method: 'listNotes',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'pages',
          methodName: 'listNotes',
          parameters: _ist.testObjectToJson({
            'token': token,
            'topic': topic,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> resolve(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String note,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'pages',
            method: 'resolve',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'pages',
          methodName: 'resolve',
          parameters: _ist.testObjectToJson({
            'token': token,
            'note': note,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_imjfxj41.PageEntry> resolveNote(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    String note, {
    String? sendId,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'pages',
            method: 'resolveNote',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'pages',
          methodName: 'resolveNote',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'note': note,
            'sendId': sendId,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_imjfxj41.PageEntry>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Stream<_iln3vrjj.PageEvent> watch(
    _ist.TestSessionBuilder sessionBuilder, {
    bool? holdsNone,
    bool? issues,
  }) {
    var _localTestStreamManager = _ist.TestStreamManager<_iln3vrjj.PageEvent>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'pages',
              method: 'watch',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'pages',
              methodName: 'watch',
              arguments: {
                'holdsNone': holdsNone,
                'issues': issues,
              },
              requestedInputStreams: [],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Future<_idt.ByteData> image(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    String imageId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'pages',
            method: 'image',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'pages',
          methodName: 'image',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'imageId': imageId,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_idt.ByteData>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Stream<_im05syic.PageViewEvent> get(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    int? version,
  ) {
    var _localTestStreamManager =
        _ist.TestStreamManager<_im05syic.PageViewEvent>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'pages',
              method: 'get',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'pages',
              methodName: 'get',
              arguments: {
                'pageId': pageId,
                'version': version,
              },
              requestedInputStreams: [],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Future<_idt.ByteData> file(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    int version,
    String path, {
    bool? hasLetters,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'pages',
            method: 'file',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'pages',
          methodName: 'file',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'version': version,
            'path': path,
            'hasLetters': hasLetters,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_idt.ByteData>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_id683qcd.PageFilePart?> filePart(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    int version,
    String path,
    int? first,
    int? last,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'pages',
            method: 'filePart',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'pages',
          methodName: 'filePart',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'version': version,
            'path': path,
            'first': first,
            'last': last,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_id683qcd.PageFilePart?>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_idt.ByteData?> picture(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    int version,
    bool dark,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'pages',
            method: 'picture',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'pages',
          methodName: 'picture',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'version': version,
            'dark': dark,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_idt.ByteData?>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_izv4c110.PagesStyle> style(
    _ist.TestSessionBuilder sessionBuilder,
    bool phone,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'pages',
            method: 'style',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'pages',
          methodName: 'style',
          parameters: _ist.testObjectToJson({'phone': phone}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_izv4c110.PagesStyle>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> setStyle(
    _ist.TestSessionBuilder sessionBuilder,
    bool phone,
    _izv4c110.PagesStyle style,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'pages',
            method: 'setStyle',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'pages',
          methodName: 'setStyle',
          parameters: _ist.testObjectToJson({
            'phone': phone,
            'style': style,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String?> block(
    _ist.TestSessionBuilder sessionBuilder,
    String markdown,
    int from,
    int to,
    bool item,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'pages',
            method: 'block',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'pages',
          methodName: 'block',
          parameters: _ist.testObjectToJson({
            'markdown': markdown,
            'from': from,
            'to': to,
            'item': item,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String?>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_i6pploc9.MarkdownSaved> save(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    int version,
    List<_i5yo7ogr.MarkdownChange> changes,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'pages',
            method: 'save',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'pages',
          methodName: 'save',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'version': version,
            'changes': changes,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_i6pploc9.MarkdownSaved>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_imjfxj41.PageEntry> note(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    int version,
    String path,
    String element,
    String? address,
    String text, {
    List<_iq5rt0mt.ChatImage>? images,
    List<_ihhibz0x.MessageChip>? chips,
    _i4vdkbz7.QuotedWords? words,
    String? sendId,
    _i7b1k3mo.DraftPlace? box,
    bool? keepsDraft,
    int? takes,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'pages',
            method: 'note',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'pages',
          methodName: 'note',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'version': version,
            'path': path,
            'element': element,
            'address': address,
            'text': text,
            'images': images,
            'chips': chips,
            'words': words,
            'sendId': sendId,
            'box': box,
            'keepsDraft': keepsDraft,
            'takes': takes,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_imjfxj41.PageEntry>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_imjfxj41.PageEntry> write(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    String note,
    String text, {
    List<_iq5rt0mt.ChatImage>? images,
    List<_ihhibz0x.MessageChip>? chips,
    String? sendId,
    _i7b1k3mo.DraftPlace? box,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'pages',
            method: 'write',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'pages',
          methodName: 'write',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'note': note,
            'text': text,
            'images': images,
            'chips': chips,
            'sendId': sendId,
            'box': box,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_imjfxj41.PageEntry>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> setNotes(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    _if0v2oxw.PageNotes notes,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'pages',
            method: 'setNotes',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'pages',
          methodName: 'setNotes',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'notes': notes,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> setNotesLine(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    String line,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'pages',
            method: 'setNotesLine',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'pages',
          methodName: 'setNotesLine',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'line': line,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> sendNotes(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'pages',
            method: 'sendNotes',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'pages',
          methodName: 'sendNotes',
          parameters: _ist.testObjectToJson({'pageId': pageId}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> delete(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    String note,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'pages',
            method: 'delete',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'pages',
          methodName: 'delete',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'note': note,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_imjfxj41.PageEntry> edit(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    String note,
    String text, {
    List<_iq5rt0mt.ChatImage>? images,
    List<_ihhibz0x.MessageChip>? chips,
    String? sendId,
    _i7b1k3mo.DraftPlace? box,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'pages',
            method: 'edit',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'pages',
          methodName: 'edit',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'note': note,
            'text': text,
            'images': images,
            'chips': chips,
            'sendId': sendId,
            'box': box,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_imjfxj41.PageEntry>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> seen(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId, {
    int? version,
    int? upTo,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'pages',
            method: 'seen',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'pages',
          methodName: 'seen',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'version': version,
            'upTo': upTo,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> read(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    String note, {
    int? upTo,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'pages',
            method: 'read',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'pages',
          methodName: 'read',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'note': note,
            'upTo': upTo,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }
}

class _PairingEndpoint {
  _PairingEndpoint(
    this._endpointDispatch,
    this._serializationManager,
  );

  final _is.EndpointDispatch _endpointDispatch;

  final _is.SerializationManager _serializationManager;

  _ida.Future<_i4e4o6kx.PairingToken> claimWithKeys(
    _ist.TestSessionBuilder sessionBuilder,
    _i1330vsi.DevicePlatform platform,
    String? code, {
    String? endpointId,
    String? model,
    String? secret,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'pairing',
            method: 'claimWithKeys',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'pairing',
          methodName: 'claimWithKeys',
          parameters: _ist.testObjectToJson({
            'platform': platform,
            'code': code,
            'endpointId': endpointId,
            'model': model,
            'secret': secret,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_i4e4o6kx.PairingToken>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_i4e4o6kx.PairingToken> claimInstead(
    _ist.TestSessionBuilder sessionBuilder,
    _i1330vsi.DevicePlatform platform, {
    String? secret,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'pairing',
            method: 'claimInstead',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'pairing',
          methodName: 'claimInstead',
          parameters: _ist.testObjectToJson({
            'platform': platform,
            'secret': secret,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_i4e4o6kx.PairingToken>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Stream<_ilmc9sj0.PhonePairingEvent> pairPhone(
    _ist.TestSessionBuilder sessionBuilder,
  ) {
    var _localTestStreamManager =
        _ist.TestStreamManager<_ilmc9sj0.PhonePairingEvent>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'pairing',
              method: 'pairPhone',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'pairing',
              methodName: 'pairPhone',
              arguments: {},
              requestedInputStreams: [],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Future<String> reset(_ist.TestSessionBuilder sessionBuilder) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'pairing',
            method: 'reset',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'pairing',
          methodName: 'reset',
          parameters: _ist.testObjectToJson({}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Stream<_imxpmupt.PairedPhonesEvent> phones(
    _ist.TestSessionBuilder sessionBuilder,
  ) {
    var _localTestStreamManager =
        _ist.TestStreamManager<_imxpmupt.PairedPhonesEvent>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'pairing',
              method: 'phones',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'pairing',
              methodName: 'phones',
              arguments: {},
              requestedInputStreams: [],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Future<void> unpair(
    _ist.TestSessionBuilder sessionBuilder,
    int phone,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'pairing',
            method: 'unpair',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'pairing',
          methodName: 'unpair',
          parameters: _ist.testObjectToJson({'phone': phone}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> leave(_ist.TestSessionBuilder sessionBuilder) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'pairing',
            method: 'leave',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'pairing',
          methodName: 'leave',
          parameters: _ist.testObjectToJson({}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Stream<_ispte4hx.PairingState> watch(
    _ist.TestSessionBuilder sessionBuilder,
    String? pushTarget, {
    String? model,
    bool? byKey,
  }) {
    var _localTestStreamManager =
        _ist.TestStreamManager<_ispte4hx.PairingState>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'pairing',
              method: 'watch',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'pairing',
              methodName: 'watch',
              arguments: {
                'pushTarget': pushTarget,
                'model': model,
                'byKey': byKey,
              },
              requestedInputStreams: [],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }
}

class _NotesEndpoint {
  _NotesEndpoint(
    this._endpointDispatch,
    this._serializationManager,
  );

  final _is.EndpointDispatch _endpointDispatch;

  final _is.SerializationManager _serializationManager;

  _ida.Future<List<_i0g739lz.NoteView>> list(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'notes',
            method: 'list',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'notes',
          methodName: 'list',
          parameters: _ist.testObjectToJson({'projectId': projectId}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<List<_i0g739lz.NoteView>>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_i0g739lz.NoteView> save(
    _ist.TestSessionBuilder sessionBuilder,
    _i0g739lz.NoteView note, {
    List<_iq5rt0mt.ChatImage>? images,
    _i7b1k3mo.DraftPlace? box,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'notes',
            method: 'save',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'notes',
          methodName: 'save',
          parameters: _ist.testObjectToJson({
            'note': note,
            'images': images,
            'box': box,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_i0g739lz.NoteView>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_i0g739lz.NoteView> setTitle(
    _ist.TestSessionBuilder sessionBuilder,
    String id,
    int projectId,
    String title, {
    _i7b1k3mo.DraftPlace? box,
    Duration? typedAgo,
    int? typedOver,
    _iu6obcrp.DraftWrite? write,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'notes',
            method: 'setTitle',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'notes',
          methodName: 'setTitle',
          parameters: _ist.testObjectToJson({
            'id': id,
            'projectId': projectId,
            'title': title,
            'box': box,
            'typedAgo': typedAgo,
            'typedOver': typedOver,
            'write': write,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_i0g739lz.NoteView>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_i0g739lz.NoteView> setWords(
    _ist.TestSessionBuilder sessionBuilder,
    String id,
    int projectId,
    String words, {
    List<_ivib2mdu.NotePlace>? places,
    List<_ihhibz0x.MessageChip>? chips,
    _i7b1k3mo.DraftPlace? box,
    Duration? typedAgo,
    int? typedOver,
    _iu6obcrp.DraftWrite? write,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'notes',
            method: 'setWords',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'notes',
          methodName: 'setWords',
          parameters: _ist.testObjectToJson({
            'id': id,
            'projectId': projectId,
            'words': words,
            'places': places,
            'chips': chips,
            'box': box,
            'typedAgo': typedAgo,
            'typedOver': typedOver,
            'write': write,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_i0g739lz.NoteView>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_i0g739lz.NoteView> addPicture(
    _ist.TestSessionBuilder sessionBuilder,
    String id,
    int projectId,
    String placement,
    _iq5rt0mt.ChatImage image, {
    required String after,
    _i7b1k3mo.DraftPlace? box,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'notes',
            method: 'addPicture',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'notes',
          methodName: 'addPicture',
          parameters: _ist.testObjectToJson({
            'id': id,
            'projectId': projectId,
            'placement': placement,
            'image': image,
            'after': after,
            'box': box,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_i0g739lz.NoteView>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_i0g739lz.NoteView> takePicture(
    _ist.TestSessionBuilder sessionBuilder,
    String id,
    String placement,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'notes',
            method: 'takePicture',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'notes',
          methodName: 'takePicture',
          parameters: _ist.testObjectToJson({
            'id': id,
            'placement': placement,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_i0g739lz.NoteView>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> delete(
    _ist.TestSessionBuilder sessionBuilder,
    String id,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'notes',
            method: 'delete',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'notes',
          methodName: 'delete',
          parameters: _ist.testObjectToJson({'id': id}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_i0g739lz.NoteView> move(
    _ist.TestSessionBuilder sessionBuilder,
    String id,
    int projectId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'notes',
            method: 'move',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'notes',
          methodName: 'move',
          parameters: _ist.testObjectToJson({
            'id': id,
            'projectId': projectId,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_i0g739lz.NoteView>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_ii3u2jdn.PostedIssue> postIssue(
    _ist.TestSessionBuilder sessionBuilder,
    String noteId,
    String title,
    String body, {
    String? sendId,
    bool? holdsPictures,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'notes',
            method: 'postIssue',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'notes',
          methodName: 'postIssue',
          parameters: _ist.testObjectToJson({
            'noteId': noteId,
            'title': title,
            'body': body,
            'sendId': sendId,
            'holdsPictures': holdsPictures,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_ii3u2jdn.PostedIssue>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_idt.ByteData> image(
    _ist.TestSessionBuilder sessionBuilder,
    String noteId,
    String imageId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'notes',
            method: 'image',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'notes',
          methodName: 'image',
          parameters: _ist.testObjectToJson({
            'noteId': noteId,
            'imageId': imageId,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_idt.ByteData>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }
}

class _ProjectsEndpoint {
  _ProjectsEndpoint(
    this._endpointDispatch,
    this._serializationManager,
  );

  final _is.EndpointDispatch _endpointDispatch;

  final _is.SerializationManager _serializationManager;

  _ida.Future<List<_i5opgst2.ProjectView>> list(
    _ist.TestSessionBuilder sessionBuilder,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'projects',
            method: 'list',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'projects',
          methodName: 'list',
          parameters: _ist.testObjectToJson({}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<List<_i5opgst2.ProjectView>>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Stream<_i45toe5o.ArtifactsEvent> watchArtifacts(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId, {
    bool? cards,
  }) {
    var _localTestStreamManager =
        _ist.TestStreamManager<_i45toe5o.ArtifactsEvent>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'projects',
              method: 'watchArtifacts',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'projects',
              methodName: 'watchArtifacts',
              arguments: {
                'projectId': projectId,
                'cards': cards,
              },
              requestedInputStreams: [],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Future<String> gitHubWords(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    String words,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'projects',
            method: 'gitHubWords',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'projects',
          methodName: 'gitHubWords',
          parameters: _ist.testObjectToJson({
            'projectId': projectId,
            'words': words,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<List<String>> homeFolders(
    _ist.TestSessionBuilder sessionBuilder,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'projects',
            method: 'homeFolders',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'projects',
          methodName: 'homeFolders',
          parameters: _ist.testObjectToJson({}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<List<String>>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Stream<_i0rrdthp.ProjectNumbersEvent> watchNumbers(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
  ) {
    var _localTestStreamManager =
        _ist.TestStreamManager<_i0rrdthp.ProjectNumbersEvent>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'projects',
              method: 'watchNumbers',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'projects',
              methodName: 'watchNumbers',
              arguments: {'projectId': projectId},
              requestedInputStreams: [],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Stream<_i7kvaj6h.ProjectEvent> watch(
    _ist.TestSessionBuilder sessionBuilder,
  ) {
    var _localTestStreamManager =
        _ist.TestStreamManager<_i7kvaj6h.ProjectEvent>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'projects',
              method: 'watch',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'projects',
              methodName: 'watch',
              arguments: {},
              requestedInputStreams: [],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Future<_i5opgst2.ProjectView> make(
    _ist.TestSessionBuilder sessionBuilder,
    String folder,
    String name, {
    String? color,
    bool? makeFolder,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'projects',
            method: 'make',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'projects',
          methodName: 'make',
          parameters: _ist.testObjectToJson({
            'folder': folder,
            'name': name,
            'color': color,
            'makeFolder': makeFolder,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_i5opgst2.ProjectView>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_i5opgst2.ProjectView> setColor(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    String color,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'projects',
            method: 'setColor',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'projects',
          methodName: 'setColor',
          parameters: _ist.testObjectToJson({
            'projectId': projectId,
            'color': color,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_i5opgst2.ProjectView>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<List<_iy62xirw.RepositoryPulls>> openPulls(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'projects',
            method: 'openPulls',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'projects',
          methodName: 'openPulls',
          parameters: _ist.testObjectToJson({'projectId': projectId}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<List<_iy62xirw.RepositoryPulls>>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_i5opgst2.ProjectView> pickGitHub(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    String repository,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'projects',
            method: 'pickGitHub',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'projects',
          methodName: 'pickGitHub',
          parameters: _ist.testObjectToJson({
            'projectId': projectId,
            'repository': repository,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_i5opgst2.ProjectView>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_i5opgst2.ProjectView> rename(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    String name,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'projects',
            method: 'rename',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'projects',
          methodName: 'rename',
          parameters: _ist.testObjectToJson({
            'projectId': projectId,
            'name': name,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_i5opgst2.ProjectView>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> archive(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'projects',
            method: 'archive',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'projects',
          methodName: 'archive',
          parameters: _ist.testObjectToJson({'projectId': projectId}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> reopen(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'projects',
            method: 'reopen',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'projects',
          methodName: 'reopen',
          parameters: _ist.testObjectToJson({'projectId': projectId}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_if0js9gi.ProjectDeletion> deletion(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'projects',
            method: 'deletion',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'projects',
          methodName: 'deletion',
          parameters: _ist.testObjectToJson({'projectId': projectId}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_if0js9gi.ProjectDeletion>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> delete(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'projects',
            method: 'delete',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'projects',
          methodName: 'delete',
          parameters: _ist.testObjectToJson({'projectId': projectId}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_ipttmirh.ProjectFit> folderFits(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    String folder,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'projects',
            method: 'folderFits',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'projects',
          methodName: 'folderFits',
          parameters: _ist.testObjectToJson({
            'projectId': projectId,
            'folder': folder,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_ipttmirh.ProjectFit>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_i5opgst2.ProjectView> pointAt(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    String folder, {
    String? yes,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'projects',
            method: 'pointAt',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'projects',
          methodName: 'pointAt',
          parameters: _ist.testObjectToJson({
            'projectId': projectId,
            'folder': folder,
            'yes': yes,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_i5opgst2.ProjectView>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> archiveByAgent(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String project,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'projects',
            method: 'archiveByAgent',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'projects',
          methodName: 'archiveByAgent',
          parameters: _ist.testObjectToJson({
            'token': token,
            'project': project,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> reopenByAgent(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String project,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'projects',
            method: 'reopenByAgent',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'projects',
          methodName: 'reopenByAgent',
          parameters: _ist.testObjectToJson({
            'token': token,
            'project': project,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> deleteByAgent(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String project,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'projects',
            method: 'deleteByAgent',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'projects',
          methodName: 'deleteByAgent',
          parameters: _ist.testObjectToJson({
            'token': token,
            'project': project,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<List<_ig2k17o8.ProjectFolder>> folders(
    _ist.TestSessionBuilder sessionBuilder,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'projects',
            method: 'folders',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'projects',
          methodName: 'folders',
          parameters: _ist.testObjectToJson({}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<List<_ig2k17o8.ProjectFolder>>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> makeByAgent(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String folder,
    String name,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'projects',
            method: 'makeByAgent',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'projects',
          methodName: 'makeByAgent',
          parameters: _ist.testObjectToJson({
            'token': token,
            'folder': folder,
            'name': name,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> renameByAgent(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String project,
    String name,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'projects',
            method: 'renameByAgent',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'projects',
          methodName: 'renameByAgent',
          parameters: _ist.testObjectToJson({
            'token': token,
            'project': project,
            'name': name,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> colourByAgent(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String project,
    String colour,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'projects',
            method: 'colourByAgent',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'projects',
          methodName: 'colourByAgent',
          parameters: _ist.testObjectToJson({
            'token': token,
            'project': project,
            'colour': colour,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> noteByAgent(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String project,
    String markdown,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'projects',
            method: 'noteByAgent',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'projects',
          methodName: 'noteByAgent',
          parameters: _ist.testObjectToJson({
            'token': token,
            'project': project,
            'markdown': markdown,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> folderHere(
    _ist.TestSessionBuilder sessionBuilder,
    String typed,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'projects',
            method: 'folderHere',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'projects',
          methodName: 'folderHere',
          parameters: _ist.testObjectToJson({'typed': typed}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<List<String>> complete(
    _ist.TestSessionBuilder sessionBuilder,
    String typed,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'projects',
            method: 'complete',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'projects',
          methodName: 'complete',
          parameters: _ist.testObjectToJson({'typed': typed}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<List<String>>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }
}

class _ReviewsEndpoint {
  _ReviewsEndpoint(
    this._endpointDispatch,
    this._serializationManager,
  );

  final _is.EndpointDispatch _endpointDispatch;

  final _is.SerializationManager _serializationManager;

  _ida.Future<_i6jhwx2h.Page> open(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'open',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'open',
          parameters: _ist.testObjectToJson({'chatId': chatId}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_i6jhwx2h.Page>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_i6jhwx2h.Page> reopen(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'reopen',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'reopen',
          parameters: _ist.testObjectToJson({'pageId': pageId}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_i6jhwx2h.Page>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_i6jhwx2h.Page> openPull(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
    int number,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'openPull',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'openPull',
          parameters: _ist.testObjectToJson({
            'projectId': projectId,
            'number': number,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_i6jhwx2h.Page>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> setAsk(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    String ask,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'setAsk',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'setAsk',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'ask': ask,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_i6jhwx2h.Page> giveTo(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    int chatId,
    String ask, {
    bool? keepAsk,
    List<_ihhibz0x.MessageChip>? chips,
    String? sendId,
    _i7b1k3mo.DraftPlace? box,
    String? check,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'giveTo',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'giveTo',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'chatId': chatId,
            'ask': ask,
            'keepAsk': keepAsk,
            'chips': chips,
            'sendId': sendId,
            'box': box,
            'check': check,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_i6jhwx2h.Page>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_ilf6m0r6.AgentView> startReviewer(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    _iu2qilf2.LaunchRequest request, {
    bool? keepAsk,
    String? sendId,
    _i7b1k3mo.DraftPlace? box,
    String? check,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'startReviewer',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'startReviewer',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'request': request,
            'keepAsk': keepAsk,
            'sendId': sendId,
            'box': box,
            'check': check,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_ilf6m0r6.AgentView>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_i6jhwx2h.Page> takeBack(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'takeBack',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'takeBack',
          parameters: _ist.testObjectToJson({'pageId': pageId}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_i6jhwx2h.Page>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> openFor(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String? url, {
    String? cwd,
    String? branch,
    String? repo,
    String? base,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'openFor',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'openFor',
          parameters: _ist.testObjectToJson({
            'token': token,
            'url': url,
            'cwd': cwd,
            'branch': branch,
            'repo': repo,
            'base': base,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> closeFor(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String topic,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'closeFor',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'closeFor',
          parameters: _ist.testObjectToJson({
            'token': token,
            'topic': topic,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Stream<_i3i4obnl.WorkEvent> work(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
  ) {
    var _localTestStreamManager = _ist.TestStreamManager<_i3i4obnl.WorkEvent>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'reviews',
              method: 'work',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'reviews',
              methodName: 'work',
              arguments: {'projectId': projectId},
              requestedInputStreams: [],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Stream<_ivwqees2.ReviewEvent> get(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    bool? tellsOpened, {
    bool? readsMoves,
    bool? readsViewMoves,
    bool? readsSteps,
  }) {
    var _localTestStreamManager =
        _ist.TestStreamManager<_ivwqees2.ReviewEvent>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'reviews',
              method: 'get',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'reviews',
              methodName: 'get',
              arguments: {
                'pageId': pageId,
                'tellsOpened': tellsOpened,
                'readsMoves': readsMoves,
                'readsViewMoves': readsViewMoves,
                'readsSteps': readsSteps,
              },
              requestedInputStreams: [],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Stream<_iq20m6bo.ReviewCheckEvent> watchCheck(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    String check,
  ) {
    var _localTestStreamManager =
        _ist.TestStreamManager<_iq20m6bo.ReviewCheckEvent>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'reviews',
              method: 'watchCheck',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'reviews',
              methodName: 'watchCheck',
              arguments: {
                'pageId': pageId,
                'check': check,
              },
              requestedInputStreams: [],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Future<_igi07yo3.ReviewCheckLines> checkLines(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    String check,
    int from,
    int to,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'checkLines',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'checkLines',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'check': check,
            'from': from,
            'to': to,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_igi07yo3.ReviewCheckLines>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_i6z0yb9d.ReviewCheckFound> checkFind(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    String check,
    String words,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'checkFind',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'checkFind',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'check': check,
            'words': words,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_i6z0yb9d.ReviewCheckFound>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<List<String?>> checkFiles(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    String check,
    List<String> paths,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'checkFiles',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'checkFiles',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'check': check,
            'paths': paths,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<List<String?>>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> opened(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'opened',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'opened',
          parameters: _ist.testObjectToJson({'pageId': pageId}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> seenGitHub(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    DateTime upTo,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'seenGitHub',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'seenGitHub',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'upTo': upTo,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> mark(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    List<String> changes,
    bool marked,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'mark',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'mark',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'changes': changes,
            'marked': marked,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> markFile(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    String path,
    bool marked,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'markFile',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'markFile',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'path': path,
            'marked': marked,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> markCommit(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    String sha,
    bool marked,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'markCommit',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'markCommit',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'sha': sha,
            'marked': marked,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> markTests(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    String path,
    List<String> calls,
    bool marked,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'markTests',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'markTests',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'path': path,
            'calls': calls,
            'marked': marked,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> prepareAgain(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'prepareAgain',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'prepareAgain',
          parameters: _ist.testObjectToJson({'pageId': pageId}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> prepare(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'prepare',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'prepare',
          parameters: _ist.testObjectToJson({'pageId': pageId}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_ily9wlw9.ReviewTests> tests(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'tests',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'tests',
          parameters: _ist.testObjectToJson({'pageId': pageId}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_ily9wlw9.ReviewTests>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_ipu49u86.ReviewCommitDiff> commitDiff(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    String commit, {
    String? path,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'commitDiff',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'commitDiff',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'commit': commit,
            'path': path,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_ipu49u86.ReviewCommitDiff>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> seen(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId, {
    String? folder,
    Map<String, String>? heads,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'seen',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'seen',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'folder': folder,
            'heads': heads,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<List<_ii08vbso.ReviewPlace>> definition(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    String path,
    _ikbun945.ReviewSide side,
    int line,
    int start, {
    bool? ahead,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'definition',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'definition',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'path': path,
            'side': side,
            'line': line,
            'start': start,
            'ahead': ahead,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<List<_ii08vbso.ReviewPlace>>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<List<_ii08vbso.ReviewPlace>> usages(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    String path,
    _ikbun945.ReviewSide side,
    int line,
    int start,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'usages',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'usages',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'path': path,
            'side': side,
            'line': line,
            'start': start,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<List<_ii08vbso.ReviewPlace>>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<List<_ii08vbso.ReviewPlace>> implementations(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    String path,
    _ikbun945.ReviewSide side,
    int line,
    int start,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'implementations',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'implementations',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'path': path,
            'side': side,
            'line': line,
            'start': start,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<List<_ii08vbso.ReviewPlace>>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<List<_inetmwt8.ReviewSymbolPlace>> places(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    String path,
    _ikbun945.ReviewSide side,
    int line,
    int start, {
    String? ahead,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'places',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'places',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'path': path,
            'side': side,
            'line': line,
            'start': start,
            'ahead': ahead,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<List<_inetmwt8.ReviewSymbolPlace>>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<List<_i10q24wr.ReviewFoundSymbol>> symbolsNamed(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    String words, {
    String? ahead,
    String? folder,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'symbolsNamed',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'symbolsNamed',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'words': words,
            'ahead': ahead,
            'folder': folder,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<List<_i10q24wr.ReviewFoundSymbol>>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String?> hover(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    String path,
    _ikbun945.ReviewSide side,
    int line,
    int start, {
    bool? ahead,
    String? commit,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'hover',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'hover',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'path': path,
            'side': side,
            'line': line,
            'start': start,
            'ahead': ahead,
            'commit': commit,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String?>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_ik9880b3.ReviewChanges?> changes(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    String path, {
    bool? bare,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'changes',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'changes',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'path': path,
            'bare': bare,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_ik9880b3.ReviewChanges?>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_iagbrq52.ReviewChangeCommits?> changeCommits(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    String path,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'changeCommits',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'changeCommits',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'path': path,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_iagbrq52.ReviewChangeCommits?>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<List<_ivci8ckf.ReviewCommitChanges>> commitChanges(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    List<String> commits,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'commitChanges',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'commitChanges',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'commits': commits,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<List<_ivci8ckf.ReviewCommitChanges>>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_inhllwl4.ReviewLines> lines(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    String path,
    _ikbun945.ReviewSide side,
    int from,
    int to,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'lines',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'lines',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'path': path,
            'side': side,
            'from': from,
            'to': to,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_inhllwl4.ReviewLines>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<List<_ibmyhy2k.ReviewText>> texts(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    List<String> blobs, {
    String? commit,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'texts',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'texts',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'blobs': blobs,
            'commit': commit,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<List<_ibmyhy2k.ReviewText>>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_i530pi3m.ReviewLinked?> linked(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    String from,
    String at,
    String address,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'linked',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'linked',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'from': from,
            'at': at,
            'address': address,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_i530pi3m.ReviewLinked?>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_i7cz12z7.ReviewPicture?> picture(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    String from,
    String at,
    String address, {
    String? has,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'picture',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'picture',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'from': from,
            'at': at,
            'address': address,
            'has': has,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_i7cz12z7.ReviewPicture?>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_i2y0rml6.ReviewCode?> code(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    String path, {
    String? commit,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'code',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'code',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'path': path,
            'commit': commit,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_i2y0rml6.ReviewCode?>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_i2a16p86.ReviewBlame?> blame(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    String path, {
    String? commit,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'blame',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'blame',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'path': path,
            'commit': commit,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_i2a16p86.ReviewBlame?>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_imjfxj41.PageEntry> noteOnGitHub(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    int thread,
    String text,
    bool draft, {
    List<_iq5rt0mt.ChatImage>? images,
    List<_ihhibz0x.MessageChip>? chips,
    String? sendId,
    _i7b1k3mo.DraftPlace? box,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'noteOnGitHub',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'noteOnGitHub',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'thread': thread,
            'text': text,
            'draft': draft,
            'images': images,
            'chips': chips,
            'sendId': sendId,
            'box': box,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_imjfxj41.PageEntry>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_imjfxj41.PageEntry> askDraft(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    String note,
    String text, {
    List<_ihhibz0x.MessageChip>? chips,
    String? sendId,
    _i7b1k3mo.DraftPlace? box,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'askDraft',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'askDraft',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'note': note,
            'text': text,
            'chips': chips,
            'sendId': sendId,
            'box': box,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_imjfxj41.PageEntry>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_imjfxj41.PageEntry> askSummary(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    String text, {
    List<_ihhibz0x.MessageChip>? chips,
    String? sendId,
    _i7b1k3mo.DraftPlace? box,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'askSummary',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'askSummary',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'text': text,
            'chips': chips,
            'sendId': sendId,
            'box': box,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_imjfxj41.PageEntry>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_imjfxj41.PageEntry> editDraft(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    String note,
    String text, {
    String? sendId,
    _i7b1k3mo.DraftPlace? box,
    String? adds,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'editDraft',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'editDraft',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'note': note,
            'text': text,
            'sendId': sendId,
            'box': box,
            'adds': adds,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_imjfxj41.PageEntry>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_imjfxj41.PageEntry> commentOnGitHub(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    int thread,
    String text, {
    String? sendId,
    _i7b1k3mo.DraftPlace? box,
    bool? joins,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'commentOnGitHub',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'commentOnGitHub',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'thread': thread,
            'text': text,
            'sendId': sendId,
            'box': box,
            'joins': joins,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_imjfxj41.PageEntry>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_imjfxj41.PageEntry> commentOnLines(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    String path,
    String? address,
    String text, {
    String? sendId,
    _i7b1k3mo.DraftPlace? box,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'commentOnLines',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'commentOnLines',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'path': path,
            'address': address,
            'text': text,
            'sendId': sendId,
            'box': box,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_imjfxj41.PageEntry>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_imjfxj41.PageEntry> commentOnLinesNow(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    String path,
    String? address,
    String text, {
    String? sendId,
    _i7b1k3mo.DraftPlace? box,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'commentOnLinesNow',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'commentOnLinesNow',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'path': path,
            'address': address,
            'text': text,
            'sendId': sendId,
            'box': box,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_imjfxj41.PageEntry>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_imjfxj41.PageEntry> draftOnLines(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    String path,
    String? address,
    String text, {
    List<_iq5rt0mt.ChatImage>? images,
    List<_ihhibz0x.MessageChip>? chips,
    String? sendId,
    _i7b1k3mo.DraftPlace? box,
    int? takes,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'draftOnLines',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'draftOnLines',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'path': path,
            'address': address,
            'text': text,
            'images': images,
            'chips': chips,
            'sendId': sendId,
            'box': box,
            'takes': takes,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_imjfxj41.PageEntry>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> setBox(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    _irs2zuic.ReviewBox box,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'setBox',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'setBox',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'box': box,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_imjfxj41.PageEntry> makeDraft(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    String answer,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'makeDraft',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'makeDraft',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'answer': answer,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_imjfxj41.PageEntry>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_imjfxj41.PageEntry> resolveHere(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    int thread, {
    String? sendId,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'resolveHere',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'resolveHere',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'thread': thread,
            'sendId': sendId,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_imjfxj41.PageEntry>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_i5jb9qie.ReviewGitHubThread> resolveThread(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    int thread,
    bool resolved, {
    bool? onGitHubAlone,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'resolveThread',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'resolveThread',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'thread': thread,
            'resolved': resolved,
            'onGitHubAlone': onGitHubAlone,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_i5jb9qie.ReviewGitHubThread>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_imjfxj41.PageEntry> discardDraft(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    String note,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'discardDraft',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'discardDraft',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'note': note,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_imjfxj41.PageEntry>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_ikew8ind.ReviewPostSheet> postSheet(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'postSheet',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'postSheet',
          parameters: _ist.testObjectToJson({'pageId': pageId}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_ikew8ind.ReviewPostSheet>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_it1q06u8.ReviewPosted> post(
    _ist.TestSessionBuilder sessionBuilder,
    int pageId,
    _i2j9tn10.ReviewVerdict verdict,
    String summary,
    String stamp, {
    _i7b1k3mo.DraftPlace? box,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'reviews',
            method: 'post',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'reviews',
          methodName: 'post',
          parameters: _ist.testObjectToJson({
            'pageId': pageId,
            'verdict': verdict,
            'summary': summary,
            'stamp': stamp,
            'box': box,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_it1q06u8.ReviewPosted>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }
}

class _RolesEndpoint {
  _RolesEndpoint(
    this._endpointDispatch,
    this._serializationManager,
  );

  final _is.EndpointDispatch _endpointDispatch;

  final _is.SerializationManager _serializationManager;

  _ida.Future<List<_inchexlm.AgentRole>> list(
    _ist.TestSessionBuilder sessionBuilder, {
    int? projectId,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'roles',
            method: 'list',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'roles',
          methodName: 'list',
          parameters: _ist.testObjectToJson({'projectId': projectId}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<List<_inchexlm.AgentRole>>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Stream<_i2t9a9mb.RolesEvent> watch(
    _ist.TestSessionBuilder sessionBuilder, {
    int? projectId,
  }) {
    var _localTestStreamManager =
        _ist.TestStreamManager<_i2t9a9mb.RolesEvent>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'roles',
              method: 'watch',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'roles',
              methodName: 'watch',
              arguments: {'projectId': projectId},
              requestedInputStreams: [],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Future<_ihfn8etx.RoleTemplate> role(
    _ist.TestSessionBuilder sessionBuilder,
    String name,
    _ivikbtwv.TemplatePlace place, {
    int? projectId,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'roles',
            method: 'role',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'roles',
          methodName: 'role',
          parameters: _ist.testObjectToJson({
            'name': name,
            'place': place,
            'projectId': projectId,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_ihfn8etx.RoleTemplate>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_ihfn8etx.RoleTemplate> save(
    _ist.TestSessionBuilder sessionBuilder,
    _ihfn8etx.RoleTemplate template, {
    int? projectId,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'roles',
            method: 'save',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'roles',
          methodName: 'save',
          parameters: _ist.testObjectToJson({
            'template': template,
            'projectId': projectId,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_ihfn8etx.RoleTemplate>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_ihfn8etx.RoleTemplate> move(
    _ist.TestSessionBuilder sessionBuilder,
    String name,
    _ivikbtwv.TemplatePlace from,
    _ivikbtwv.TemplatePlace to,
    int projectId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'roles',
            method: 'move',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'roles',
          methodName: 'move',
          parameters: _ist.testObjectToJson({
            'name': name,
            'from': from,
            'to': to,
            'projectId': projectId,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_ihfn8etx.RoleTemplate>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<List<_izi3j5yl.TeamTemplate>> teams(
    _ist.TestSessionBuilder sessionBuilder, {
    int? projectId,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'roles',
            method: 'teams',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'roles',
          methodName: 'teams',
          parameters: _ist.testObjectToJson({'projectId': projectId}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<List<_izi3j5yl.TeamTemplate>>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_izi3j5yl.TeamTemplate> saveTeam(
    _ist.TestSessionBuilder sessionBuilder,
    _izi3j5yl.TeamTemplate template, {
    int? projectId,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'roles',
            method: 'saveTeam',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'roles',
          methodName: 'saveTeam',
          parameters: _ist.testObjectToJson({
            'template': template,
            'projectId': projectId,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_izi3j5yl.TeamTemplate>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_izi3j5yl.TeamTemplate> moveTeam(
    _ist.TestSessionBuilder sessionBuilder,
    String name,
    _ivikbtwv.TemplatePlace from,
    _ivikbtwv.TemplatePlace to,
    int projectId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'roles',
            method: 'moveTeam',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'roles',
          methodName: 'moveTeam',
          parameters: _ist.testObjectToJson({
            'name': name,
            'from': from,
            'to': to,
            'projectId': projectId,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_izi3j5yl.TeamTemplate>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_izi3j5yl.TeamTemplate> saveTeamFrom(
    _ist.TestSessionBuilder sessionBuilder,
    int coordinatorChatId,
    String name,
    _ivikbtwv.TemplatePlace place,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'roles',
            method: 'saveTeamFrom',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'roles',
          methodName: 'saveTeamFrom',
          parameters: _ist.testObjectToJson({
            'coordinatorChatId': coordinatorChatId,
            'name': name,
            'place': place,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_izi3j5yl.TeamTemplate>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }
}

class _RoutinesEndpoint {
  _RoutinesEndpoint(
    this._endpointDispatch,
    this._serializationManager,
  );

  final _is.EndpointDispatch _endpointDispatch;

  final _is.SerializationManager _serializationManager;

  _ida.Stream<_i3xorash.RoutinesEvent> watch(
    _ist.TestSessionBuilder sessionBuilder,
    int? projectId,
  ) {
    var _localTestStreamManager =
        _ist.TestStreamManager<_i3xorash.RoutinesEvent>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'routines',
              method: 'watch',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'routines',
              methodName: 'watch',
              arguments: {'projectId': projectId},
              requestedInputStreams: [],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Stream<_i3xorash.RoutinesEvent> watchWith(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
  ) {
    var _localTestStreamManager =
        _ist.TestStreamManager<_i3xorash.RoutinesEvent>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'routines',
              method: 'watchWith',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'routines',
              methodName: 'watchWith',
              arguments: {'chatId': chatId},
              requestedInputStreams: [],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Future<void> setActive(
    _ist.TestSessionBuilder sessionBuilder,
    int id,
    bool active,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'routines',
            method: 'setActive',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'routines',
          methodName: 'setActive',
          parameters: _ist.testObjectToJson({
            'id': id,
            'active': active,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> delete(
    _ist.TestSessionBuilder sessionBuilder,
    int id,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'routines',
            method: 'delete',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'routines',
          methodName: 'delete',
          parameters: _ist.testObjectToJson({'id': id}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> undelete(
    _ist.TestSessionBuilder sessionBuilder,
    int id,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'routines',
            method: 'undelete',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'routines',
          methodName: 'undelete',
          parameters: _ist.testObjectToJson({'id': id}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> set(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String name,
    String cron,
    String instructions, {
    bool? startsFresh,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'routines',
            method: 'set',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'routines',
          methodName: 'set',
          parameters: _ist.testObjectToJson({
            'token': token,
            'name': name,
            'cron': cron,
            'instructions': instructions,
            'startsFresh': startsFresh,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> list(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'routines',
            method: 'list',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'routines',
          methodName: 'list',
          parameters: _ist.testObjectToJson({'token': token}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> turn(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String name,
    bool on,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'routines',
            method: 'turn',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'routines',
          methodName: 'turn',
          parameters: _ist.testObjectToJson({
            'token': token,
            'name': name,
            'on': on,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> drop(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String name,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'routines',
            method: 'drop',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'routines',
          methodName: 'drop',
          parameters: _ist.testObjectToJson({
            'token': token,
            'name': name,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }
}

class _RowsEndpoint {
  _RowsEndpoint(
    this._endpointDispatch,
    this._serializationManager,
  );

  final _is.EndpointDispatch _endpointDispatch;

  final _is.SerializationManager _serializationManager;

  _ida.Future<String> add(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String doc,
    String table,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'rows',
            method: 'add',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'rows',
          methodName: 'add',
          parameters: _ist.testObjectToJson({
            'token': token,
            'doc': doc,
            'table': table,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> mark(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String row,
    String status,
    String evidence,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'rows',
            method: 'mark',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'rows',
          methodName: 'mark',
          parameters: _ist.testObjectToJson({
            'token': token,
            'row': row,
            'status': status,
            'evidence': evidence,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> list(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String? doc,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'rows',
            method: 'list',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'rows',
          methodName: 'list',
          parameters: _ist.testObjectToJson({
            'token': token,
            'doc': doc,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }
}

class _StarEndpoint {
  _StarEndpoint(
    this._endpointDispatch,
    this._serializationManager,
  );

  final _is.EndpointDispatch _endpointDispatch;

  final _is.SerializationManager _serializationManager;

  _ida.Stream<_i67h3qj4.StarAsk> watch(_ist.TestSessionBuilder sessionBuilder) {
    var _localTestStreamManager = _ist.TestStreamManager<_i67h3qj4.StarAsk>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'star',
              method: 'watch',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'star',
              methodName: 'watch',
              arguments: {},
              requestedInputStreams: [],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Future<_ihahwbag.StarOutcome> give(
    _ist.TestSessionBuilder sessionBuilder,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'star',
            method: 'give',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'star',
          methodName: 'give',
          parameters: _ist.testObjectToJson({}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_ihahwbag.StarOutcome>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> close(_ist.TestSessionBuilder sessionBuilder) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'star',
            method: 'close',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'star',
          methodName: 'close',
          parameters: _ist.testObjectToJson({}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }
}

class _StateEndpoint {
  _StateEndpoint(
    this._endpointDispatch,
    this._serializationManager,
  );

  final _is.EndpointDispatch _endpointDispatch;

  final _is.SerializationManager _serializationManager;

  _ida.Future<String> setBlock(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String block,
    String? title,
    List<String>? who,
    String markdown,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'state',
            method: 'setBlock',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'state',
          methodName: 'setBlock',
          parameters: _ist.testObjectToJson({
            'token': token,
            'block': block,
            'title': title,
            'who': who,
            'markdown': markdown,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> item(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String block,
    _imc3iblo.StateItemKind? kind,
    String? title,
    List<String>? who,
    String? waits,
    String markdown,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'state',
            method: 'item',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'state',
          methodName: 'item',
          parameters: _ist.testObjectToJson({
            'token': token,
            'block': block,
            'kind': kind,
            'title': title,
            'who': who,
            'waits': waits,
            'markdown': markdown,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> done(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String block,
    String line,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'state',
            method: 'done',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'state',
          methodName: 'done',
          parameters: _ist.testObjectToJson({
            'token': token,
            'block': block,
            'line': line,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> next(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String block,
    _imc3iblo.StateItemKind kind,
    String title,
    String line,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'state',
            method: 'next',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'state',
          methodName: 'next',
          parameters: _ist.testObjectToJson({
            'token': token,
            'block': block,
            'kind': kind,
            'title': title,
            'line': line,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> fact(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String block,
    String label,
    String value,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'state',
            method: 'fact',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'state',
          methodName: 'fact',
          parameters: _ist.testObjectToJson({
            'token': token,
            'block': block,
            'label': label,
            'value': value,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> flag(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String block,
    String title,
    String line,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'state',
            method: 'flag',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'state',
          methodName: 'flag',
          parameters: _ist.testObjectToJson({
            'token': token,
            'block': block,
            'title': title,
            'line': line,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> drop(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String block,
    String? line,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'state',
            method: 'drop',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'state',
          methodName: 'drop',
          parameters: _ist.testObjectToJson({
            'token': token,
            'block': block,
            'line': line,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> show(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'state',
            method: 'show',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'state',
          methodName: 'show',
          parameters: _ist.testObjectToJson({'token': token}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> reply(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String block,
    String question,
    String markdown,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'state',
            method: 'reply',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'state',
          methodName: 'reply',
          parameters: _ist.testObjectToJson({
            'token': token,
            'block': block,
            'question': question,
            'markdown': markdown,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_icpaqc6w.StateEntry> ask(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
    String block,
    String text, {
    List<_iq5rt0mt.ChatImage>? images,
    List<_ihhibz0x.MessageChip>? chips,
    String? sendId,
    _i7b1k3mo.DraftPlace? box,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'state',
            method: 'ask',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'state',
          methodName: 'ask',
          parameters: _ist.testObjectToJson({
            'chatId': chatId,
            'block': block,
            'text': text,
            'images': images,
            'chips': chips,
            'sendId': sendId,
            'box': box,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_icpaqc6w.StateEntry>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Stream<_isimbvdh.StateEvent> watch(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
  ) {
    var _localTestStreamManager =
        _ist.TestStreamManager<_isimbvdh.StateEvent>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'state',
              method: 'watch',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'state',
              methodName: 'watch',
              arguments: {'chatId': chatId},
              requestedInputStreams: [],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Future<_io0kzfp8.StateBlockView> block(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
    String block,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'state',
            method: 'block',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'state',
          methodName: 'block',
          parameters: _ist.testObjectToJson({
            'chatId': chatId,
            'block': block,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_io0kzfp8.StateBlockView>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<List<_ijv1o7nt.StateUnit>> earlierUnits(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'state',
            method: 'earlierUnits',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'state',
          methodName: 'earlierUnits',
          parameters: _ist.testObjectToJson({'chatId': chatId}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<List<_ijv1o7nt.StateUnit>>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> seen(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
    DateTime at, {
    bool? opened,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'state',
            method: 'seen',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'state',
          methodName: 'seen',
          parameters: _ist.testObjectToJson({
            'chatId': chatId,
            'at': at,
            'opened': opened,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> opened(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'state',
            method: 'opened',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'state',
          methodName: 'opened',
          parameters: _ist.testObjectToJson({'chatId': chatId}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> read(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
    String block,
    int version,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'state',
            method: 'read',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'state',
          methodName: 'read',
          parameters: _ist.testObjectToJson({
            'chatId': chatId,
            'block': block,
            'version': version,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<void> closed(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
    DateTime at,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'state',
            method: 'closed',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'state',
          methodName: 'closed',
          parameters: _ist.testObjectToJson({
            'chatId': chatId,
            'at': at,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }
}

class _TeamEndpoint {
  _TeamEndpoint(
    this._endpointDispatch,
    this._serializationManager,
  );

  final _is.EndpointDispatch _endpointDispatch;

  final _is.SerializationManager _serializationManager;

  _ida.Future<String> start(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String role,
    String? name,
    String? worktree,
    String task, {
    String? model,
    String? effort,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'team',
            method: 'start',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'team',
          methodName: 'start',
          parameters: _ist.testObjectToJson({
            'token': token,
            'role': role,
            'name': name,
            'worktree': worktree,
            'task': task,
            'model': model,
            'effort': effort,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> bringIn(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String role,
    String name,
    String sessionId,
    _iz9qp2ye.AgentKind kind,
    bool stop,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'team',
            method: 'bringIn',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'team',
          methodName: 'bringIn',
          parameters: _ist.testObjectToJson({
            'token': token,
            'role': role,
            'name': name,
            'sessionId': sessionId,
            'kind': kind,
            'stop': stop,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> found(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'team',
            method: 'found',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'team',
          methodName: 'found',
          parameters: _ist.testObjectToJson({'token': token}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> bring(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String sessionId,
    String? name,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'team',
            method: 'bring',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'team',
          methodName: 'bring',
          parameters: _ist.testObjectToJson({
            'token': token,
            'sessionId': sessionId,
            'name': name,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> send(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String name,
    String text,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'team',
            method: 'send',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'team',
          methodName: 'send',
          parameters: _ist.testObjectToJson({
            'token': token,
            'name': name,
            'text': text,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> deny(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String name,
    String approvalId,
    String reason,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'team',
            method: 'deny',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'team',
          methodName: 'deny',
          parameters: _ist.testObjectToJson({
            'token': token,
            'name': name,
            'approvalId': approvalId,
            'reason': reason,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> forward(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String name,
    String item,
    String note,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'team',
            method: 'forward',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'team',
          methodName: 'forward',
          parameters: _ist.testObjectToJson({
            'token': token,
            'name': name,
            'item': item,
            'note': note,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<List<_iraysovv.TeamMemberView>> list(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'team',
            method: 'list',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'team',
          methodName: 'list',
          parameters: _ist.testObjectToJson({'token': token}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<List<_iraysovv.TeamMemberView>>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> check(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'team',
            method: 'check',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'team',
          methodName: 'check',
          parameters: _ist.testObjectToJson({'token': token}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> peek(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String name,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'team',
            method: 'peek',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'team',
          methodName: 'peek',
          parameters: _ist.testObjectToJson({
            'token': token,
            'name': name,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<bool> stop(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String name,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'team',
            method: 'stop',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'team',
          methodName: 'stop',
          parameters: _ist.testObjectToJson({
            'token': token,
            'name': name,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<bool>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> detach(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String name,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'team',
            method: 'detach',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'team',
          methodName: 'detach',
          parameters: _ist.testObjectToJson({
            'token': token,
            'name': name,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> fresh(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String name,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'team',
            method: 'fresh',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'team',
          methodName: 'fresh',
          parameters: _ist.testObjectToJson({
            'token': token,
            'name': name,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> compact(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String? name,
    String focus,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'team',
            method: 'compact',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'team',
          methodName: 'compact',
          parameters: _ist.testObjectToJson({
            'token': token,
            'name': name,
            'focus': focus,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> role(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String name,
    String role,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'team',
            method: 'role',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'team',
          methodName: 'role',
          parameters: _ist.testObjectToJson({
            'token': token,
            'name': name,
            'role': role,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> pick(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String name,
    String model,
    String? effort,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'team',
            method: 'pick',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'team',
          methodName: 'pick',
          parameters: _ist.testObjectToJson({
            'token': token,
            'name': name,
            'model': model,
            'effort': effort,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> pickSubscription(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String name,
    String subscription,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'team',
            method: 'pickSubscription',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'team',
          methodName: 'pickSubscription',
          parameters: _ist.testObjectToJson({
            'token': token,
            'name': name,
            'subscription': subscription,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> pinSubscription(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String name,
    String subscription,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'team',
            method: 'pinSubscription',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'team',
          methodName: 'pinSubscription',
          parameters: _ist.testObjectToJson({
            'token': token,
            'name': name,
            'subscription': subscription,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> unpinSubscription(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String name,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'team',
            method: 'unpinSubscription',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'team',
          methodName: 'unpinSubscription',
          parameters: _ist.testObjectToJson({
            'token': token,
            'name': name,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> pickAgent(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String name,
    String agent,
    String? model,
    String? effort,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'team',
            method: 'pickAgent',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'team',
          methodName: 'pickAgent',
          parameters: _ist.testObjectToJson({
            'token': token,
            'name': name,
            'agent': agent,
            'model': model,
            'effort': effort,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> addWorktree(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String branch,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'team',
            method: 'addWorktree',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'team',
          methodName: 'addWorktree',
          parameters: _ist.testObjectToJson({
            'token': token,
            'branch': branch,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }
}

class _TerminalsEndpoint {
  _TerminalsEndpoint(
    this._endpointDispatch,
    this._serializationManager,
  );

  final _is.EndpointDispatch _endpointDispatch;

  final _is.SerializationManager _serializationManager;

  _ida.Stream<_iupxkjga.TerminalsEvent> watch(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
  ) {
    var _localTestStreamManager =
        _ist.TestStreamManager<_iupxkjga.TerminalsEvent>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'terminals',
              method: 'watch',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'terminals',
              methodName: 'watch',
              arguments: {'chatId': chatId},
              requestedInputStreams: [],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Stream<_iupxkjga.TerminalsEvent> watchProject(
    _ist.TestSessionBuilder sessionBuilder,
    int projectId,
  ) {
    var _localTestStreamManager =
        _ist.TestStreamManager<_iupxkjga.TerminalsEvent>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'terminals',
              method: 'watchProject',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'terminals',
              methodName: 'watchProject',
              arguments: {'projectId': projectId},
              requestedInputStreams: [],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Future<_iggl4a6w.ChatTerminal> open(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'terminals',
            method: 'open',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'terminals',
          methodName: 'open',
          parameters: _ist.testObjectToJson({'chatId': chatId}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_iggl4a6w.ChatTerminal>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Stream<_i2j4fsz9.TerminalEvent> view(
    _ist.TestSessionBuilder sessionBuilder,
    String address,
    _ida.Stream<_ibwqvhse.TerminalView> view,
  ) {
    var _localTestStreamManager =
        _ist.TestStreamManager<_i2j4fsz9.TerminalEvent>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'terminals',
              method: 'view',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'terminals',
              methodName: 'view',
              arguments: {'address': address},
              requestedInputStreams: ['view'],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {'view': view},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Future<void> end(
    _ist.TestSessionBuilder sessionBuilder,
    String address,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'terminals',
            method: 'end',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'terminals',
          methodName: 'end',
          parameters: _ist.testObjectToJson({'address': address}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<void>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }
}

class _ThreadsEndpoint {
  _ThreadsEndpoint(
    this._endpointDispatch,
    this._serializationManager,
  );

  final _is.EndpointDispatch _endpointDispatch;

  final _is.SerializationManager _serializationManager;

  _ida.Stream<_ict4g0a8.ThreadEvent> watch(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
  ) {
    var _localTestStreamManager =
        _ist.TestStreamManager<_ict4g0a8.ThreadEvent>();
    _ist.callStreamFunctionAndHandleExceptions(
      () async {
        var _localUniqueSession =
            (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
              endpoint: 'threads',
              method: 'watch',
            );
        var _localCallContext = await _endpointDispatch
            .getMethodStreamCallContext(
              createSessionCallback: (_) => _localUniqueSession,
              endpointPath: 'threads',
              methodName: 'watch',
              arguments: {'chatId': chatId},
              requestedInputStreams: [],
              serializationManager: _serializationManager,
            );
        await _localTestStreamManager.callStreamMethod(
          _localCallContext,
          _localUniqueSession,
          {},
        );
      },
      _localTestStreamManager.outputStreamController,
    );
    return _localTestStreamManager.outputStreamController.stream;
  }

  _ida.Future<_in4z0o0f.ChatPage> page(
    _ist.TestSessionBuilder sessionBuilder,
    int threadId,
    String? before,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'threads',
            method: 'page',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'threads',
          methodName: 'page',
          parameters: _ist.testObjectToJson({
            'threadId': threadId,
            'before': before,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_in4z0o0f.ChatPage>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_ism7id8u.ChatThread> start(
    _ist.TestSessionBuilder sessionBuilder,
    int chatId,
    String text, {
    String? topic,
    String? fromItem,
    List<_iq5rt0mt.ChatImage>? images,
    List<_ihhibz0x.MessageChip>? chips,
    _i4vdkbz7.QuotedWords? words,
    String? sendId,
    _i7b1k3mo.DraftPlace? box,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'threads',
            method: 'start',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'threads',
          methodName: 'start',
          parameters: _ist.testObjectToJson({
            'chatId': chatId,
            'text': text,
            'topic': topic,
            'fromItem': fromItem,
            'images': images,
            'chips': chips,
            'words': words,
            'sendId': sendId,
            'box': box,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_ism7id8u.ChatThread>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_ism7id8u.ChatThread> write(
    _ist.TestSessionBuilder sessionBuilder,
    int threadId,
    String text, {
    List<_iq5rt0mt.ChatImage>? images,
    List<_ihhibz0x.MessageChip>? chips,
    String? sendId,
    _i7b1k3mo.DraftPlace? box,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'threads',
            method: 'write',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'threads',
          methodName: 'write',
          parameters: _ist.testObjectToJson({
            'threadId': threadId,
            'text': text,
            'images': images,
            'chips': chips,
            'sendId': sendId,
            'box': box,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_ism7id8u.ChatThread>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_ism7id8u.ChatThread> resolve(
    _ist.TestSessionBuilder sessionBuilder,
    int threadId, {
    String? sendId,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'threads',
            method: 'resolve',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'threads',
          methodName: 'resolve',
          parameters: _ist.testObjectToJson({
            'threadId': threadId,
            'sendId': sendId,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_ism7id8u.ChatThread>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_ism7id8u.ChatThread> read(
    _ist.TestSessionBuilder sessionBuilder,
    int threadId, {
    DateTime? upTo,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'threads',
            method: 'read',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'threads',
          methodName: 'read',
          parameters: _ist.testObjectToJson({
            'threadId': threadId,
            'upTo': upTo,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_ism7id8u.ChatThread>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_ism7id8u.ChatThread> retitle(
    _ist.TestSessionBuilder sessionBuilder,
    int threadId,
    String title,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'threads',
            method: 'retitle',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'threads',
          methodName: 'retitle',
          parameters: _ist.testObjectToJson({
            'threadId': threadId,
            'title': title,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<_ism7id8u.ChatThread>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> open(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String topic,
    String markdown,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'threads',
            method: 'open',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'threads',
          methodName: 'open',
          parameters: _ist.testObjectToJson({
            'token': token,
            'topic': topic,
            'markdown': markdown,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> reply(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String thread,
    String markdown,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'threads',
            method: 'reply',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'threads',
          methodName: 'reply',
          parameters: _ist.testObjectToJson({
            'token': token,
            'thread': thread,
            'markdown': markdown,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> resolveByAgent(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String thread,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'threads',
            method: 'resolveByAgent',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'threads',
          methodName: 'resolveByAgent',
          parameters: _ist.testObjectToJson({
            'token': token,
            'thread': thread,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }
}

class _UnitsEndpoint {
  _UnitsEndpoint(
    this._endpointDispatch,
    this._serializationManager,
  );

  final _is.EndpointDispatch _endpointDispatch;

  final _is.SerializationManager _serializationManager;

  _ida.Future<String> add(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String member,
    String? review,
    String? after,
    String? over,
    String? afterLand,
    bool hold,
    String? item,
    String brief, {
    bool? fix,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'units',
            method: 'add',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'units',
          methodName: 'add',
          parameters: _ist.testObjectToJson({
            'token': token,
            'member': member,
            'review': review,
            'after': after,
            'over': over,
            'afterLand': afterLand,
            'hold': hold,
            'item': item,
            'brief': brief,
            'fix': fix,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> move(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String unit,
    String? after,
    bool first,
    String? to, {
    bool? out,
    String? review,
    String? over,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'units',
            method: 'move',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'units',
          methodName: 'move',
          parameters: _ist.testObjectToJson({
            'token': token,
            'unit': unit,
            'after': after,
            'first': first,
            'to': to,
            'out': out,
            'review': review,
            'over': over,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> drop(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String unit, {
    String? to,
    bool? unbuilt,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'units',
            method: 'drop',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'units',
          methodName: 'drop',
          parameters: _ist.testObjectToJson({
            'token': token,
            'unit': unit,
            'to': to,
            'unbuilt': unbuilt,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> hold(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    List<String> units, {
    String? untilLand,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'units',
            method: 'hold',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'units',
          methodName: 'hold',
          parameters: _ist.testObjectToJson({
            'token': token,
            'units': units,
            'untilLand': untilLand,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> release(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    List<String> units,
    bool flag, {
    String? ruling,
    String? decision,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'units',
            method: 'release',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'units',
          methodName: 'release',
          parameters: _ist.testObjectToJson({
            'token': token,
            'units': units,
            'flag': flag,
            'ruling': ruling,
            'decision': decision,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> answer(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String unit,
    String text,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'units',
            method: 'answer',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'units',
          methodName: 'answer',
          parameters: _ist.testObjectToJson({
            'token': token,
            'unit': unit,
            'text': text,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> show(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String unit, {
    bool? notes,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'units',
            method: 'show',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'units',
          methodName: 'show',
          parameters: _ist.testObjectToJson({
            'token': token,
            'unit': unit,
            'notes': notes,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> report(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String? since,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'units',
            method: 'report',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'units',
          methodName: 'report',
          parameters: _ist.testObjectToJson({
            'token': token,
            'since': since,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> next(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'units',
            method: 'next',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'units',
          methodName: 'next',
          parameters: _ist.testObjectToJson({'token': token}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> done(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String unit,
    String? patch,
    String note, {
    String? report,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'units',
            method: 'done',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'units',
          methodName: 'done',
          parameters: _ist.testObjectToJson({
            'token': token,
            'unit': unit,
            'patch': patch,
            'note': note,
            'report': report,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> tryTests(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String folder,
    List<String> paths,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'units',
            method: 'tryTests',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'units',
          methodName: 'tryTests',
          parameters: _ist.testObjectToJson({
            'token': token,
            'folder': folder,
            'paths': paths,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> dropTry(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String number,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'units',
            method: 'dropTry',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'units',
          methodName: 'dropTry',
          parameters: _ist.testObjectToJson({
            'token': token,
            'number': number,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> listTries(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'units',
            method: 'listTries',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'units',
          methodName: 'listTries',
          parameters: _ist.testObjectToJson({'token': token}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> moveTry(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String number,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'units',
            method: 'moveTry',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'units',
          methodName: 'moveTry',
          parameters: _ist.testObjectToJson({
            'token': token,
            'number': number,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> ask(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String unit,
    bool block,
    String text,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'units',
            method: 'ask',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'units',
          methodName: 'ask',
          parameters: _ist.testObjectToJson({
            'token': token,
            'unit': unit,
            'block': block,
            'text': text,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> findings(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String unit,
    bool repeats,
    String text,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'units',
            method: 'findings',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'units',
          methodName: 'findings',
          parameters: _ist.testObjectToJson({
            'token': token,
            'unit': unit,
            'repeats': repeats,
            'text': text,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> pass(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String unit, {
    String? note,
    String? tests,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'units',
            method: 'pass',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'units',
          methodName: 'pass',
          parameters: _ist.testObjectToJson({
            'token': token,
            'unit': unit,
            'note': note,
            'tests': tests,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> passIn(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    List<String> units,
    String goesInWith,
    String reader, {
    String? note,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'units',
            method: 'passIn',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'units',
          methodName: 'passIn',
          parameters: _ist.testObjectToJson({
            'token': token,
            'units': units,
            'goesInWith': goesInWith,
            'reader': reader,
            'note': note,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> land(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    List<String> units,
    String message, {
    bool? first,
    bool? alone,
    bool? pr,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'units',
            method: 'land',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'units',
          methodName: 'land',
          parameters: _ist.testObjectToJson({
            'token': token,
            'units': units,
            'message': message,
            'first': first,
            'alone': alone,
            'pr': pr,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> stopLand(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String named,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'units',
            method: 'stopLand',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'units',
          methodName: 'stopLand',
          parameters: _ist.testObjectToJson({
            'token': token,
            'named': named,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> landLine(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String folder,
    String commit,
    String message, {
    String? reads,
    bool? dry,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'units',
            method: 'landLine',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'units',
          methodName: 'landLine',
          parameters: _ist.testObjectToJson({
            'token': token,
            'folder': folder,
            'commit': commit,
            'message': message,
            'reads': reads,
            'dry': dry,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> commit(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String message, {
    bool? pr,
  }) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'units',
            method: 'commit',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'units',
          methodName: 'commit',
          parameters: _ist.testObjectToJson({
            'token': token,
            'message': message,
            'pr': pr,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }
}

class _WakesEndpoint {
  _WakesEndpoint(
    this._endpointDispatch,
    this._serializationManager,
  );

  final _is.EndpointDispatch _endpointDispatch;

  final _is.SerializationManager _serializationManager;

  _ida.Future<String> land(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String unit,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'wakes',
            method: 'land',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'wakes',
          methodName: 'land',
          parameters: _ist.testObjectToJson({
            'token': token,
            'unit': unit,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> rest(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String name,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'wakes',
            method: 'rest',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'wakes',
          methodName: 'rest',
          parameters: _ist.testObjectToJson({
            'token': token,
            'name': name,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> at(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String time,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'wakes',
            method: 'at',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'wakes',
          methodName: 'at',
          parameters: _ist.testObjectToJson({
            'token': token,
            'time': time,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> list(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'wakes',
            method: 'list',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'wakes',
          methodName: 'list',
          parameters: _ist.testObjectToJson({'token': token}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<String> drop(
    _ist.TestSessionBuilder sessionBuilder,
    String token,
    String wake,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'wakes',
            method: 'drop',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'wakes',
          methodName: 'drop',
          parameters: _ist.testObjectToJson({
            'token': token,
            'wake': wake,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue =
            await (_localCallContext.method.call(
                  _localUniqueSession,
                  _localCallContext.arguments,
                )
                as _ida.Future<String>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }
}

class _RoutineCallsFutureCall {
  Future<void> timeCame(
    _ist.TestSessionBuilder sessionBuilder,
    int routineId,
    DateTime at,
  ) async {
    var object = _i1l742z0.RoutineCallsTimeCameModel(
      routineId: routineId,
      at: at,
    );
    var _localUniqueSession =
        (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild();
    try {
      await _islq0jtz.RoutineCallsTimeCameFutureCall().invoke(
        _localUniqueSession,
        object,
      );
    } finally {
      await _localUniqueSession.close();
    }
  }
}
