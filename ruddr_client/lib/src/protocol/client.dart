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
import 'dart:typed_data' as _idt;
import 'package:http/http.dart' as _i85jenna;
import 'package:ruddr_client/src/protocol/account/ruddr_account.dart'
    as _ilrcjoq0;
import 'package:ruddr_client/src/protocol/account/ruddr_price.dart'
    as _izzeduxh;
import 'package:ruddr_client/src/protocol/agents/agent_descriptor.dart'
    as _is5jeps0;
import 'package:ruddr_client/src/protocol/agents/agent_kind.dart' as _ik4xnqtv;
import 'package:ruddr_client/src/protocol/agents/agent_models.dart'
    as _idc6wgbi;
import 'package:ruddr_client/src/protocol/agents/agent_view.dart' as _igaqg2b9;
import 'package:ruddr_client/src/protocol/agents/bring_in_start.dart'
    as _ifgnkg5f;
import 'package:ruddr_client/src/protocol/agents/found_event.dart' as _iwgrmt4k;
import 'package:ruddr_client/src/protocol/agents/launch_request.dart'
    as _i0ppx3sh;
import 'package:ruddr_client/src/protocol/agents/message_chip.dart'
    as _ib9qcymk;
import 'package:ruddr_client/src/protocol/agents/next_agent.dart' as _irq6nqr5;
import 'package:ruddr_client/src/protocol/agents/pulled_message.dart'
    as _if9job9e;
import 'package:ruddr_client/src/protocol/agents/pulled_messages.dart'
    as _ivjgagnv;
import 'package:ruddr_client/src/protocol/agents/send_fate.dart' as _immqaodv;
import 'package:ruddr_client/src/protocol/agents/shortcuts_event.dart'
    as _iba4sbyf;
import 'package:ruddr_client/src/protocol/agents/terminal_event.dart'
    as _i5kpgm5v;
import 'package:ruddr_client/src/protocol/agents/terminal_view.dart'
    as _iq66cojg;
import 'package:ruddr_client/src/protocol/approvals/approval_answer.dart'
    as _i949cpe1;
import 'package:ruddr_client/src/protocol/calls/app_place.dart' as _i0vjymfy;
import 'package:ruddr_client/src/protocol/calls/call_event.dart' as _iv4ld0mc;
import 'package:ruddr_client/src/protocol/calls/call_type.dart' as _iwqtp2m2;
import 'package:ruddr_client/src/protocol/calls/call_view.dart' as _iud8c6yx;
import 'package:ruddr_client/src/protocol/calls/device_platform.dart'
    as _iqu4gab7;
import 'package:ruddr_client/src/protocol/changes/server_changes.dart'
    as _i6jxd3st;
import 'package:ruddr_client/src/protocol/chats/chat_draft.dart' as _igtg7tjd;
import 'package:ruddr_client/src/protocol/chats/chat_event.dart' as _iaisfltw;
import 'package:ruddr_client/src/protocol/chats/chat_found.dart' as _it7i1s75;
import 'package:ruddr_client/src/protocol/chats/chat_image.dart' as _invvmr0o;
import 'package:ruddr_client/src/protocol/chats/chat_list_event.dart'
    as _iqafsgwb;
import 'package:ruddr_client/src/protocol/chats/chat_on.dart' as _igncpurw;
import 'package:ruddr_client/src/protocol/chats/chats_found.dart' as _i785c5gr;
import 'package:ruddr_client/src/protocol/chats/command_printed.dart'
    as _ixzf4sde;
import 'package:ruddr_client/src/protocol/chats/draft_image.dart' as _i5ew5i9o;
import 'package:ruddr_client/src/protocol/chats/draft_place.dart' as _isp1h15t;
import 'package:ruddr_client/src/protocol/chats/draft_write.dart' as _iwav2lzb;
import 'package:ruddr_client/src/protocol/chats/drafts_event.dart' as _iy2zgbu6;
import 'package:ruddr_client/src/protocol/chats/model/chat_history.dart'
    as _ie7vgn7o;
import 'package:ruddr_client/src/protocol/chats/model/chat_model.dart'
    as _iiityp90;
import 'package:ruddr_client/src/protocol/chats/model/chat_model_event.dart'
    as _icvr3ep7;
import 'package:ruddr_client/src/protocol/chats/model/chat_view.dart'
    as _isamarns;
import 'package:ruddr_client/src/protocol/chats/model/held_chat.dart'
    as _i3znyyex;
import 'package:ruddr_client/src/protocol/chats/new_chat_draft.dart'
    as _ieus4ktc;
import 'package:ruddr_client/src/protocol/chats/pause_all_told.dart'
    as _i83wyyvn;
import 'package:ruddr_client/src/protocol/chats/picture_up.dart' as _irg2s2rp;
import 'package:ruddr_client/src/protocol/chats/subagent_event.dart'
    as _i7jsckug;
import 'package:ruddr_client/src/protocol/chats/subagents_now.dart'
    as _iyibqpja;
import 'package:ruddr_client/src/protocol/decisions/decision_entry.dart'
    as _ieyncbfw;
import 'package:ruddr_client/src/protocol/decisions/decision_event.dart'
    as _izx306qe;
import 'package:ruddr_client/src/protocol/decisions/decision_kind.dart'
    as _i5mpaurx;
import 'package:ruddr_client/src/protocol/decisions/decision_match.dart'
    as _i3skqhub;
import 'package:ruddr_client/src/protocol/decisions/decision_view_event.dart'
    as _i7bwk0gq;
import 'package:ruddr_client/src/protocol/feedback/answer_report_outcome.dart'
    as _ibe0sfyr;
import 'package:ruddr_client/src/protocol/feedback/answered_wrong.dart'
    as _i149j90y;
import 'package:ruddr_client/src/protocol/files/files_code.dart' as _it675tw9;
import 'package:ruddr_client/src/protocol/files/files_entry.dart' as _imsva0j7;
import 'package:ruddr_client/src/protocol/files/files_file.dart' as _iakffwdm;
import 'package:ruddr_client/src/protocol/files/files_file_event.dart'
    as _i02a0p1b;
import 'package:ruddr_client/src/protocol/files/files_linked.dart' as _i0vh5s7w;
import 'package:ruddr_client/src/protocol/files/files_matches.dart'
    as _iidd6hwu;
import 'package:ruddr_client/src/protocol/files/files_names.dart' as _ij728cla;
import 'package:ruddr_client/src/protocol/files/files_noted.dart' as _iffmoq93;
import 'package:ruddr_client/src/protocol/files/files_tree_event.dart'
    as _isnb59py;
import 'package:ruddr_client/src/protocol/files/files_worktree.dart'
    as _im5gchgw;
import 'package:ruddr_client/src/protocol/files/named_file.dart' as _ihy1xdw4;
import 'package:ruddr_client/src/protocol/files/named_text.dart' as _i9cpibsm;
import 'package:ruddr_client/src/protocol/github/collaborators_event.dart'
    as _iimy00r3;
import 'package:ruddr_client/src/protocol/github/issue_found.dart' as _i5nt18m8;
import 'package:ruddr_client/src/protocol/github/issue_glance.dart'
    as _i23mpq5z;
import 'package:ruddr_client/src/protocol/github/issue_post_sheet.dart'
    as _i4rzoxbm;
import 'package:ruddr_client/src/protocol/github/issue_tab.dart' as _ilailpt1;
import 'package:ruddr_client/src/protocol/github/issues_event.dart'
    as _ige1axim;
import 'package:ruddr_client/src/protocol/github/issues_found.dart'
    as _itclc23i;
import 'package:ruddr_client/src/protocol/github/pull_request_act.dart'
    as _ixju5tl7;
import 'package:ruddr_client/src/protocol/github/pull_request_event.dart'
    as _ihf7niqy;
import 'package:ruddr_client/src/protocol/github/pull_request_person.dart'
    as _ij8jmunr;
import 'package:ruddr_client/src/protocol/github/pull_request_place.dart'
    as _ifea1c7n;
import 'package:ruddr_client/src/protocol/github/pull_request_standing.dart'
    as _ia8ok8mc;
import 'package:ruddr_client/src/protocol/github/unposted_event.dart'
    as _it8cem5w;
import 'package:ruddr_client/src/protocol/machine/awake_held.dart' as _iyzx61f5;
import 'package:ruddr_client/src/protocol/machine/awake_pick.dart' as _i0od3208;
import 'package:ruddr_client/src/protocol/machine/disk_event.dart' as _i4my6try;
import 'package:ruddr_client/src/protocol/machine/machine_event.dart'
    as _i29enhan;
import 'package:ruddr_client/src/protocol/machine/provider_subscription.dart'
    as _iru4i79k;
import 'package:ruddr_client/src/protocol/machine/subscription_plan.dart'
    as _i3i4jac7;
import 'package:ruddr_client/src/protocol/pages/markdown_change.dart'
    as _is8424n4;
import 'package:ruddr_client/src/protocol/pages/markdown_saved.dart'
    as _i7ja8knw;
import 'package:ruddr_client/src/protocol/pages/page.dart' as _i2vynv2w;
import 'package:ruddr_client/src/protocol/pages/page_entry.dart' as _ie1o6zhp;
import 'package:ruddr_client/src/protocol/pages/page_event.dart' as _i74ft74r;
import 'package:ruddr_client/src/protocol/pages/page_file_part.dart'
    as _iawcasvs;
import 'package:ruddr_client/src/protocol/pages/page_notes.dart' as _i8wvsg95;
import 'package:ruddr_client/src/protocol/pages/page_view_event.dart'
    as _immulhsm;
import 'package:ruddr_client/src/protocol/pages/pages_style.dart' as _i2mgvgpu;
import 'package:ruddr_client/src/protocol/pairing/paired_phones_event.dart'
    as _iy0s4goz;
import 'package:ruddr_client/src/protocol/pairing/pairing_state.dart'
    as _iqrc1nbe;
import 'package:ruddr_client/src/protocol/pairing/pairing_token.dart'
    as _iblvfvhk;
import 'package:ruddr_client/src/protocol/pairing/phone_pairing_event.dart'
    as _idxo8lgz;
import 'package:ruddr_client/src/protocol/projects/artifacts_event.dart'
    as _inw4y115;
import 'package:ruddr_client/src/protocol/projects/note_place.dart'
    as _iz38zo9x;
import 'package:ruddr_client/src/protocol/projects/note_view.dart' as _i0459iad;
import 'package:ruddr_client/src/protocol/projects/posted_issue.dart'
    as _i85zhc66;
import 'package:ruddr_client/src/protocol/projects/project_deletion.dart'
    as _iwoa0we3;
import 'package:ruddr_client/src/protocol/projects/project_event.dart'
    as _iwurw57w;
import 'package:ruddr_client/src/protocol/projects/project_fit.dart'
    as _i8d8879c;
import 'package:ruddr_client/src/protocol/projects/project_folder.dart'
    as _izorrmay;
import 'package:ruddr_client/src/protocol/projects/project_numbers_event.dart'
    as _ikwsxkc8;
import 'package:ruddr_client/src/protocol/projects/project_view.dart'
    as _ijf67sg8;
import 'package:ruddr_client/src/protocol/projects/repository_pulls.dart'
    as _ijg61yu9;
import 'package:ruddr_client/src/protocol/reviews/review_blame.dart'
    as _ir2uhvnn;
import 'package:ruddr_client/src/protocol/reviews/review_box.dart' as _ib6ck6wh;
import 'package:ruddr_client/src/protocol/reviews/review_change_commits.dart'
    as _ipelo58l;
import 'package:ruddr_client/src/protocol/reviews/review_changes.dart'
    as _igkzfo51;
import 'package:ruddr_client/src/protocol/reviews/review_check_event.dart'
    as _ieqms5f6;
import 'package:ruddr_client/src/protocol/reviews/review_check_found.dart'
    as _imyojf2l;
import 'package:ruddr_client/src/protocol/reviews/review_check_lines.dart'
    as _i54ng5un;
import 'package:ruddr_client/src/protocol/reviews/review_code.dart'
    as _itlfgrmt;
import 'package:ruddr_client/src/protocol/reviews/review_commit_changes.dart'
    as _ia1qi03c;
import 'package:ruddr_client/src/protocol/reviews/review_commit_diff.dart'
    as _iepkvpn3;
import 'package:ruddr_client/src/protocol/reviews/review_event.dart'
    as _ishh68tx;
import 'package:ruddr_client/src/protocol/reviews/review_found_symbol.dart'
    as _i7xydf8l;
import 'package:ruddr_client/src/protocol/reviews/review_github_thread.dart'
    as _ibrtnyrs;
import 'package:ruddr_client/src/protocol/reviews/review_lines.dart'
    as _iysc3k2w;
import 'package:ruddr_client/src/protocol/reviews/review_linked.dart'
    as _i0jr5m0z;
import 'package:ruddr_client/src/protocol/reviews/review_picture.dart'
    as _i7u2c00s;
import 'package:ruddr_client/src/protocol/reviews/review_place.dart'
    as _icxckvz5;
import 'package:ruddr_client/src/protocol/reviews/review_post_sheet.dart'
    as _i3r5dunm;
import 'package:ruddr_client/src/protocol/reviews/review_posted.dart'
    as _iwiefbt8;
import 'package:ruddr_client/src/protocol/reviews/review_side.dart'
    as _i959two0;
import 'package:ruddr_client/src/protocol/reviews/review_symbol_place.dart'
    as _i7wgx76o;
import 'package:ruddr_client/src/protocol/reviews/review_tests.dart'
    as _iyn979yo;
import 'package:ruddr_client/src/protocol/reviews/review_text.dart'
    as _i0jico3z;
import 'package:ruddr_client/src/protocol/reviews/review_verdict.dart'
    as _icv3t28p;
import 'package:ruddr_client/src/protocol/reviews/work_event.dart' as _ir1gyqf1;
import 'package:ruddr_client/src/protocol/roles/agent_role.dart' as _ikkvequ9;
import 'package:ruddr_client/src/protocol/roles/role_template.dart'
    as _i0b319y5;
import 'package:ruddr_client/src/protocol/roles/roles_event.dart' as _igwf4506;
import 'package:ruddr_client/src/protocol/roles/team_template.dart'
    as _iw9hxjwp;
import 'package:ruddr_client/src/protocol/roles/template_place.dart'
    as _i6uio0ia;
import 'package:ruddr_client/src/protocol/routines/routines_event.dart'
    as _inof49xz;
import 'package:ruddr_client/src/protocol/star/star_ask.dart' as _ikzj2txl;
import 'package:ruddr_client/src/protocol/star/star_outcome.dart' as _irnju2ps;
import 'package:ruddr_client/src/protocol/state/state_block_view.dart'
    as _igmdkhzp;
import 'package:ruddr_client/src/protocol/state/state_entry.dart' as _iyz7kafe;
import 'package:ruddr_client/src/protocol/state/state_event.dart' as _ieslcmdk;
import 'package:ruddr_client/src/protocol/state/state_item_kind.dart'
    as _iiiwo13z;
import 'package:ruddr_client/src/protocol/state/state_unit.dart' as _i2ftf95l;
import 'package:ruddr_client/src/protocol/team/team_member_view.dart'
    as _iliqunfn;
import 'package:ruddr_client/src/protocol/terminals/chat_terminal.dart'
    as _izufifmg;
import 'package:ruddr_client/src/protocol/terminals/terminals_event.dart'
    as _ixcjudou;
import 'package:ruddr_client/src/protocol/threads/chat_thread.dart'
    as _imjp6pcz;
import 'package:ruddr_client/src/protocol/threads/quoted_words.dart'
    as _ix4mayzx;
import 'package:ruddr_client/src/protocol/threads/thread_event.dart'
    as _ijywb9rf;
import 'package:ruddr_client/src/protocol/timing/scroll_stretch.dart'
    as _ix0focrt;
import 'package:ruddr_client/src/protocol/transcripts/chat_item.dart'
    as _ixhwxsf3;
import 'package:ruddr_client/src/protocol/transcripts/chat_links.dart'
    as _ih1mcj77;
import 'package:ruddr_client/src/protocol/transcripts/chat_map.dart'
    as _iudd7tjh;
import 'package:ruddr_client/src/protocol/transcripts/chat_page.dart'
    as _iddko62d;
import 'package:ruddr_cloud_client/src/protocol/machines/site_link_page.dart'
    as _ijnyggib;
import 'package:ruddr_cloud_client/src/protocol/plans/machine_plan_cycle.dart'
    as _iywzmq32;
import 'package:ruddr_cloud_client/src/protocol/plans/machine_plan_name.dart'
    as _isb09lma;
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import 'protocol.dart' as _il2as5qe;

/// This machine's Ruddr account (S418; payments.md, Signing in and the
/// plan): where it stands, its sign-in through your browser, and its
/// sign-out; and its plan, as the R reads it, and the site opened signed
/// in (S419; payments.md, Your plan, in the app). For the owner alone.
/// Errors are [AgentException]s: `unauthorized` for an agent's process.
/// {@category Endpoint}
class EndpointAccount extends _isc.EndpointRef {
  EndpointAccount(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'account';

  /// Where the machine stands now, then again at each change: signed out;
  /// signing in, with its link and when that ends; or signed in, with its
  /// account, the plan it holds, its email and its end, or none, and that
  /// plan as the R shows it, as Ruddr's cloud last read it. It ends as the
  /// app that watches is unpaired (S574).
  _ida.Stream<_ilrcjoq0.RuddrAccount> watch() =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_ilrcjoq0.RuddrAccount>,
        _ilrcjoq0.RuddrAccount
      >(
        'account',
        'watch',
        {},
        {},
      );

  /// Starts signing the machine in: the link for the app to open in your
  /// browser and show to copy. With [plan] and [cycle], as the paywall's
  /// Start asks, the site goes on from your account to that plan's
  /// checkout, which the server looks for once signed in, until your
  /// account holds a plan (A438); without, it's a plain sign-in. The server collects the
  /// sign-in once your browser finished it, which [watch] tells. A sign-in
  /// under way gives its own link again.
  ///
  /// Throws `invalid` for a plan or a cycle this server doesn't know, while
  /// it's signed in, or when Ruddr's cloud refused it, in its words;
  /// `unavailable` when the machine's id couldn't be read, or the cloud
  /// couldn't be reached.
  _ida.Future<String> signIn({
    _isb09lma.MachinePlanName? plan,
    _iywzmq32.MachinePlanCycle? cycle,
  }) => caller.callServerEndpoint<String>(
    'account',
    'signIn',
    {
      'plan': plan,
      'cycle': cycle,
    },
  );

  /// Cancels the sign-in under way: signed out, nothing kept.
  _ida.Future<void> cancelSignIn() => caller.callServerEndpoint<void>(
    'account',
    'cancelSignIn',
    {},
  );

  /// Signs the machine out: Ruddr's cloud is told, and the server forgets
  /// its credential and what its account holds, even when the cloud can't be
  /// reached.
  _ida.Future<void> signOut() => caller.callServerEndpoint<void>(
    'account',
    'signOut',
    {},
  );

  /// Reads your account again, as the R opens: [watch] tells what it holds and
  /// its plan once read, and all the server does by the plan goes by it from
  /// then on (S891). While a sign-in is under way, or a checkout looked for,
  /// Ruddr's cloud is asked of it at once. Nothing happens while the machine
  /// is signed out; a read that failed leaves all as it was.
  ///
  /// [atFront], as Ruddr comes to the front, it's read only while a sign-in or
  /// a checkout is waited for (S784), or no plan is held, once a minute at
  /// most: one that comes sooner is read then. Null, or false, as the R opens
  /// and from an app before S891, which asks at the front only for what's
  /// waited for.
  _ida.Future<void> readPlan({bool? atFront}) =>
      caller.callServerEndpoint<void>(
        'account',
        'readPlan',
        {'atFront': atFront},
      );

  /// Anywhere's price by the month, as ruddr.sh sells it, for the offer in
  /// the R (A438; payments.md, The paywall): read from Ruddr's cloud, which
  /// takes no account, as the R opens, and kept for a while. None when the
  /// cloud couldn't be reached and none was read before.
  _ida.Future<_izzeduxh.RuddrPrice?> price() =>
      caller.callServerEndpoint<_izzeduxh.RuddrPrice?>(
        'account',
        'price',
        {},
      );

  /// A link that opens the site's [page] once, signed in as your account:
  /// your plan's page, for Manage your plan and Update card, its fragment
  /// carrying what you've built here after its own part, for Cancel's
  /// lines ([BuiltHere]); or the checkout, for [plan] each [cycle], for
  /// Start and Renew, with nothing more, which the server then looks for
  /// until your account holds a plan (A438).
  ///
  /// Throws `invalid` for a plan or a cycle this server doesn't know, while
  /// the machine isn't signed in, or when Ruddr's cloud no longer knows its
  /// sign-in, signed out; `unavailable` when the cloud couldn't be reached.
  _ida.Future<String> siteLink(
    _ijnyggib.SiteLinkPage page, {
    _isb09lma.MachinePlanName? plan,
    _iywzmq32.MachinePlanCycle? cycle,
  }) => caller.callServerEndpoint<String>(
    'account',
    'siteLink',
    {
      'page': page,
      'plan': plan,
      'cycle': cycle,
    },
  );
}

/// The agents of the chats (SPEC §12.3). Errors are [AgentException]s.
/// {@category Endpoint}
class EndpointAgents extends _isc.EndpointRef {
  EndpointAgents(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'agents';

  /// Starts a chat's agent with the §8 recipe, and creates its chat row;
  /// with a session, resumes it in the new chat (§8.5). One with a first
  /// task, your first message, or its images (S72), refuses an agent's
  /// process (§20, Only the app speaks for you). With the app's [sendId]
  /// for it, it launches once, through a restart (S629): a launch of an id
  /// sent before returns its chat's agent, and the chat's row carries the
  /// id, on every event of it. The box of that new chat's draft, kept by the
  /// same id (S748; `drafts.set`), is its chat's from then on.
  _ida.Future<_igaqg2b9.AgentView> launch(
    _i0ppx3sh.LaunchRequest request, {
    String? sendId,
  }) => caller.callServerEndpoint<_igaqg2b9.AgentView>(
    'agents',
    'launch',
    {
      'request': request,
      'sendId': sendId,
    },
  );

  /// Each agent's descriptor (S180; other-agents.md, *The contract*): its
  /// kind, its name, its mark and what it can do of what an agent may
  /// lack, whether it's on this machine and signed in (A652), in the
  /// registry's order, which the app reads once as it starts (A147), and
  /// `chats.watchList` tells again as they change (S534).
  _ida.Future<List<_is5jeps0.AgentDescriptor>> descriptors() =>
      caller.callServerEndpoint<List<_is5jeps0.AgentDescriptor>>(
        'agents',
        'descriptors',
        {},
      );

  /// Your sessions no chat holds, by repository, running or not (S100;
  /// agents.md, A first start shows your running agents), for Bring in while
  /// it's open: each with its title, how it stands, where it runs and its
  /// face's seed. At once, as the server last read them, then all of them
  /// again each time they change, as a newer read finds them or a session
  /// coming in leaves them (S174).
  _ida.Stream<_iwgrmt4k.FoundEvent> watchFound() =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_iwgrmt4k.FoundEvent>,
        _iwgrmt4k.FoundEvent
      >(
        'agents',
        'watchFound',
        {},
        {},
      );

  /// Brings a found session in, the app's way (S100; agents.md, No form):
  /// answers once its chat stands, with how it's coming, and the rest goes
  /// on, the chat's row telling it; with [LaunchRequest.coordinatorChatId],
  /// as that chat's member. Yours alone: an agent's process is refused
  /// (§20, Only the app speaks for you), as it stops what runs elsewhere.
  _ida.Future<_ifgnkg5f.BringInStart> bringInFound(
    _i0ppx3sh.LaunchRequest request,
  ) => caller.callServerEndpoint<_ifgnkg5f.BringInStart>(
    'agents',
    'bringInFound',
    {'request': request},
  );

  /// What a box in chat [chatId] lists for its agent (S230; shortcuts.md):
  /// its skills and commands, as the agent itself lists them in the chat's
  /// folder and role, the commands its terminal keeps apart; the kept
  /// answer at once, then a fresh one when the chat's session's wasn't
  /// asked yet, and so again as the chat starts a new session or takes
  /// another role, each in its envelope (SPEC §12.1). It stays open until
  /// the app leaves it: its end is a drop, after which the app watches
  /// again (A376).
  _ida.Stream<_iba4sbyf.ShortcutsEvent> watchShortcuts(int chatId) =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_iba4sbyf.ShortcutsEvent>,
        _iba4sbyf.ShortcutsEvent
      >(
        'agents',
        'watchShortcuts',
        {'chatId': chatId},
        {},
      );

  /// What a new chat's box lists for its [kind] of agent in [folder], in
  /// [role], project [projectId]'s own when it has one (S230), as
  /// [watchShortcuts] gives a chat's, and open as it stays, with no session
  /// to follow.
  _ida.Stream<_iba4sbyf.ShortcutsEvent> watchShortcutsFor(
    _ik4xnqtv.AgentKind kind,
    String folder, {
    String? role,
    int? projectId,
  }) =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_iba4sbyf.ShortcutsEvent>,
        _iba4sbyf.ShortcutsEvent
      >(
        'agents',
        'watchShortcutsFor',
        {
          'kind': kind,
          'folder': folder,
          'role': role,
          'projectId': projectId,
        },
        {},
      );

  /// Presses the agent's stop key, as you: an agent's process is refused.
  _ida.Future<void> interrupt(String agentId) =>
      caller.callServerEndpoint<void>(
        'agents',
        'interrupt',
        {'agentId': agentId},
      );

  /// Pulls chat [chatId]'s queued messages back, as Up does in Claude's box
  /// (S57): answers your messages that came back, oldest first, joined with
  /// a line break, with the images they carried (S72), and leaves Claude's
  /// box empty; null when none came back.
  /// Refused for a Codex chat (`invalid`), with no live agent (`stopped`),
  /// while a dialog is open (`blocked`), and when Claude's box holds text
  /// typed in its terminal (`failed`).
  _ida.Future<_ivjgagnv.PulledMessages?> pullQueue(int chatId) =>
      caller.callServerEndpoint<_ivjgagnv.PulledMessages?>(
        'agents',
        'pullQueue',
        {'chatId': chatId},
      );

  /// Pulls back what you queued in chat [chatId] from one box of it alone, as
  /// Up does in that box (S934): its composer's messages, or, with a
  /// [threadId], that thread's replies. Answers those that came back, the
  /// oldest first; none when the agent took them first, or when nothing from
  /// that box was queued, and then no key is pressed. What was queued from the
  /// others stays queued, in its order.
  /// Refused as [pullQueue] is.
  _ida.Future<List<_if9job9e.PulledMessage>> pullQueueOf(
    int chatId, {
    int? threadId,
  }) => caller.callServerEndpoint<List<_if9job9e.PulledMessage>>(
    'agents',
    'pullQueueOf',
    {
      'chatId': chatId,
      'threadId': threadId,
    },
  );

  /// Chat [chatId]'s live terminal, for the screen view (S142; shell.md, The
  /// agent's live terminal), sized by the views open on it (S228;
  /// terminal.md, *Its size*): its size, then its output from hc's history
  /// and the screen now on, raw, for a terminal emulator, a new size before
  /// the output drawn at it, and its end when its program ends. Each size
  /// says whether it's narrower than the agent's screen's readers need
  /// (`narrow`, under 100 columns).
  ///
  /// [view] tells the view's size in cells at its font, first as it opens
  /// and again as it changes. The terminal takes the size of the narrowest
  /// view open on it, whole, and with none, hc's own, 200 × 120. The watch
  /// starts once [view] told its first size, so hc's history and the first
  /// paint come at the terminal's new size.
  ///
  /// It tells too how many bytes of output it has drawn, in all, as it draws
  /// them: past a mebibyte sent and not drawn, the server sends no more
  /// until it catches up, and hc then paints the screen afresh, its output
  /// starting with CAN (0x18). Closing the stream lets hc's viewer go.
  ///
  /// The view that holds the keys tells in [view] what it types, as bytes
  /// (`input`), as a terminal sends a key press or a paste in the program's
  /// modes (terminal/p2 A; terminal.md, *Your keys reach the program as
  /// bytes*). The server types them in order through the terminal's one
  /// sizer, so the narrowest view keeps the size. Only the app watches and
  /// types: an agent's process is refused, as a terminal shows whatever its
  /// agent saw (§20, Only the app speaks for you).
  _ida.Stream<_i5kpgm5v.TerminalEvent> sizedTerminal(
    int chatId,
    _ida.Stream<_iq66cojg.TerminalView> view,
  ) =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_i5kpgm5v.TerminalEvent>,
        _i5kpgm5v.TerminalEvent
      >(
        'agents',
        'sizedTerminal',
        {'chatId': chatId},
        {'view': view},
      );

  /// Pauses chat [chatId]'s agent (§21): once its step ends, a minute from
  /// now at the latest, its terminal ends and its session stays. A
  /// coordinator's members pause first. With [now], it doesn't wait for the
  /// turn's end, and joins a pause that does. Answers once the pause is
  /// under way, its refusals at once (The calls answer at once); the
  /// chat's row says pausing until its agent is paused.
  _ida.Future<void> pause(
    int chatId, {
    bool? now,
  }) => caller.callServerEndpoint<void>(
    'agents',
    'pause',
    {
      'chatId': chatId,
      'now': now,
    },
  );

  /// Resumes chat [chatId]'s paused agent with its session, in its folder
  /// (§21); a coordinator's members stay paused. Returns its agent.
  _ida.Future<_igaqg2b9.AgentView> resume(int chatId) =>
      caller.callServerEndpoint<_igaqg2b9.AgentView>(
        'agents',
        'resume',
        {'chatId': chatId},
      );

  /// Start fresh (S101; agents.md, A chat's menu): chat [chatId]'s agent
  /// starts a new session in the same chat, its name, face, place, role,
  /// model and effort kept, from its role's instructions alone; a running
  /// one ends at once, unless its own work runs on, its background shells:
  /// then it starts fresh at its next rest once they end, and the agent
  /// returned, as it runs, says so (AgentView.freshAtRest; L445). The
  /// earlier session stays Claude's or Codex's, and the chat keeps it for
  /// [undoFresh] until its next Start fresh. Its line shows once the new
  /// agent is in; a member's coordinator is told.
  /// Returns the new agent, or the one that waits.
  _ida.Future<_igaqg2b9.AgentView> startFresh(int chatId) =>
      caller.callServerEndpoint<_igaqg2b9.AgentView>(
        'agents',
        'startFresh',
        {'chatId': chatId},
      );

  /// Undo of chat [chatId]'s latest Start fresh (S101), which the app
  /// offers while its toast shows: the fresh agent ends, and the session it
  /// left resumes; the fresh session's messages and its line leave the
  /// chat. Returns the agent resumed.
  _ida.Future<_igaqg2b9.AgentView> undoFresh(int chatId) =>
      caller.callServerEndpoint<_igaqg2b9.AgentView>(
        'agents',
        'undoFresh',
        {'chatId': chatId},
      );

  /// Archive (S101; agents.md, A chat's menu, Archived chats): chat
  /// [chatId] goes to the list's foot, its row's `archivedAt` set, its
  /// agent paused as [pause] pauses it, a coordinator's members with it.
  /// Answers with nothing once its pauses are under way (L476).
  _ida.Future<void> archive(int chatId) => caller.callServerEndpoint<void>(
    'agents',
    'archive',
    {'chatId': chatId},
  );

  /// Reopen (S101; agents.md, Archived chats): chat [chatId] leaves the
  /// list's foot, a coordinator's members with it, each resuming its
  /// session, the coordinator first. Answers once each is back.
  _ida.Future<void> reopen(int chatId) => caller.callServerEndpoint<void>(
    'agents',
    'reopen',
    {'chatId': chatId},
  );

  /// New team from [template] in [cwd] (S101; agents.md, Templates): its
  /// coordinator, then each member, idle, each in its role, as the
  /// template, as the sheet left it, gives them: each chat with the face
  /// the sheet showed it with, and the coordinator's chat [name] (S108).
  /// Returns the coordinator's agent.
  _ida.Future<_igaqg2b9.AgentView> startTeam(
    String cwd,
    _iw9hxjwp.TeamTemplate template, {
    String? name,
  }) => caller.callServerEndpoint<_igaqg2b9.AgentView>(
    'agents',
    'startTeam',
    {
      'cwd': cwd,
      'template': template,
      'name': name,
    },
  );

  /// Pause all, the handbrake (§21; shell.md, A handbrake, not a button):
  /// refused while any agent is blocked, on an Allow? or its own dialog,
  /// naming each; else every running agent pauses at once, each as [pause]
  /// pauses one, a coordinator beside its members, its chat's row holding
  /// `inPauseAll` and telling its steps. With [now], each turn is
  /// interrupted, and a Pause all that waits joins in. With [compactFirst]
  /// (S708), each whose context is over 150k compacts once its step ends,
  /// then stops, with no limit but a [now] after it. Answers once the
  /// pauses are under way.
  _ida.Future<void> pauseAll({
    bool? now,
    bool? compactFirst,
  }) => caller.callServerEndpoint<void>(
    'agents',
    'pauseAll',
    {
      'now': now,
      'compactFirst': compactFirst,
    },
  );

  /// What Pause all's sheet reads beside the chats' rows (S699), now, then
  /// at each change: by when the last agent stops, while it pauses, whether
  /// it compacts large contexts first, the chats brought back, until all
  /// are, by a restart of the machine too, and whether one brings them back
  /// (S700).
  _ida.Stream<_i83wyyvn.PauseAllTold> watchPauseAll() =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_i83wyyvn.PauseAllTold>,
        _i83wyyvn.PauseAllTold
      >(
        'agents',
        'watchPauseAll',
        {},
        {},
      );

  /// Whether the agents a Pause all holds resume by themselves once the
  /// machine has restarted (S700; shell.md, A handbrake, not a button): the
  /// sheet's switch, [on] until you turn it off, before the pull or while it
  /// stands, and kept for the next. Every app is told ([watchPauseAll]).
  _ida.Future<void> setResumesAfterRestart(bool on) =>
      caller.callServerEndpoint<void>(
        'agents',
        'setResumesAfterRestart',
        {'on': on},
      );

  /// Resume all, and Pause all's Cancel (§21): ends the Pause all, calling
  /// off each pause short of its mark, and resumes every agent it stopped,
  /// or stops at its mark, each with its session in its folder, on its
  /// model and effort, coordinators before their members. Answers those
  /// chats, for the app to reopen their panels, as their resumes go on.
  _ida.Future<List<int>> resumeAll() => caller.callServerEndpoint<List<int>>(
    'agents',
    'resumeAll',
    {},
  );

  /// Resume (S146; agents.md, Auto resume): tries chat [chatId]'s
  /// interrupted agent now, "Continue where you stopped.", a minute after
  /// another of its cause; one past its 6 hours too, which count again
  /// from now. Answers once its row says when. Your voice: an agent's
  /// process is refused (§20, Only the app speaks for you); a chat with no
  /// interruption is refused as invalid.
  _ida.Future<void> resumeInterrupted(int chatId) =>
      caller.callServerEndpoint<void>(
        'agents',
        'resumeInterrupted',
        {'chatId': chatId},
      );

  /// Resume all now (S146; agents.md, One place for all of them): tries
  /// every interrupted agent now, those of one cause a minute apart, those
  /// past their 6 hours too. Answers their chats, in the order they're
  /// tried, once their rows say when. Your voice, as [resumeInterrupted].
  _ida.Future<List<int>> resumeAllInterrupted() =>
      caller.callServerEndpoint<List<int>>(
        'agents',
        'resumeAllInterrupted',
        {},
      );

  /// Update all now (S147; agents.md, Onto a new Claude Code or Codex):
  /// every agent on an older Claude Code or Codex than the one installed
  /// moves onto it, those resting now a minute apart; one working or
  /// blocked follows at its rest. Answers the chats resting now that move,
  /// in the order they go. Your voice, as [resumeInterrupted].
  _ida.Future<List<int>> updateAll() => caller.callServerEndpoint<List<int>>(
    'agents',
    'updateAll',
    {},
  );

  /// Each agent's models and efforts, for a chat's card (S85; picker.md,
  /// The lists): the server's settings' (config/models.yaml), each model
  /// by its name, then any model a role's file names that none of them is;
  /// and its own default, what a session with none named runs on (S98).
  _ida.Future<List<_idc6wgbi.AgentModels>> models() =>
      caller.callServerEndpoint<List<_idc6wgbi.AgentModels>>(
        'agents',
        'models',
        {},
      );

  /// Has chat [chatId]'s agent run on [model], by its name in its agent's
  /// list, at [effort] (S85; picker.md, When a pick applies, p9 D): an idle
  /// one at once, a working one at its turn's end, each compacted, then
  /// the agent's own commands typed into its session; a paused one at its
  /// resume, in its command; then every resume keeps what the session
  /// runs. A pick of what it runs on takes away the one waiting. Answers
  /// once the chat's row says the pick waiting. Your voice: an agent's
  /// process is refused (§20, Only the app speaks for you); a model or
  /// effort its agent's lists don't have is refused as invalid.
  _ida.Future<void> pick(
    int chatId,
    String model,
    String effort,
  ) => caller.callServerEndpoint<void>(
    'agents',
    'pick',
    {
      'chatId': chatId,
      'model': model,
      'effort': effort,
    },
  );

  /// Moves chat [chatId] to another agent with its next message (S650;
  /// other-agents.md, *A chat moves to another agent*): [next] waits on the
  /// chat, on every device and across a restart, and starts nothing; your
  /// message, a note, an answer or another agent's mail moves it, its
  /// agent ending its turn first. What [next] leaves out is the server's
  /// choice, which the chat's row names (ChatListRow.nextAgent): what that
  /// agent kept, for one the chat had, else what a new chat of it starts
  /// on. The chat's own agent takes the one waiting back. Picked while the
  /// chat is on its way to another agent, whose first message isn't in,
  /// [next] is where it goes instead, what waits going with it, or, for the
  /// agent it was leaving, that one has it back (S746). Your voice: an
  /// agent's process is refused (§20); a model, effort, role or
  /// subscription it can't take is refused as invalid, and so is an agent
  /// that can't take a chat on its way now.
  _ida.Future<void> pickAgent(
    int chatId,
    _irq6nqr5.NextAgent next,
  ) => caller.callServerEndpoint<void>(
    'agents',
    'pickAgent',
    {
      'chatId': chatId,
      'next': next,
    },
  );

  /// Has chat [chatId]'s agent move to subscription [subscriptionId],
  /// Main's for null, at its next rest (S221; subscriptions.md, Pin a
  /// subscription), its session, model and effort as they ran; one a usage
  /// limit holds moves now, one paused at its resume. A pick of the one it
  /// runs on takes away the one waiting. Its line says it, by you. Your
  /// voice: an agent's process is refused (§20). A subscription with no
  /// week left is refused as invalid, with when it resets.
  _ida.Future<void> pickSubscription(
    int chatId,
    int? subscriptionId,
  ) => caller.callServerEndpoint<void>(
    'agents',
    'pickSubscription',
    {
      'chatId': chatId,
      'subscriptionId': subscriptionId,
    },
  );

  /// Pins chat [chatId] to the subscription its agent runs on, or, with
  /// [pinned] false, unpins it (S221; subscriptions.md, Pin a
  /// subscription): the pin holds it there through every limit, each
  /// waiting for its reset, and no rule moves it; an unpin lets the rules
  /// decide again at once. Its line says it, by you. Your voice: an
  /// agent's process is refused (§20).
  _ida.Future<void> pinSubscription(
    int chatId,
    bool pinned,
  ) => caller.callServerEndpoint<void>(
    'agents',
    'pinSubscription',
    {
      'chatId': chatId,
      'pinned': pinned,
    },
  );

  /// Gives [text] to chat [chatId]'s agent (§21): straight in while it is
  /// live and nothing waits (D11); else kept until it takes it, after
  /// what waits, and a paused agent resumes for it; so does an ended one
  /// that isn't archived, on the session it ran last, else it's refused as
  /// having none (S111). Returns whether it waits. Your message: an
  /// agent's process is refused (§20, Only the app speaks for you), and
  /// reaches a chat with `ruddr agent send chat:<n>`.
  /// Its [images] are saved in the chat's folder, and the agent gets each
  /// one's path on a line of its own after the words (S72); one over 20 MB,
  /// or not a PNG, JPEG, GIF or WebP by its bytes, refuses the message.
  /// Taken, it clears the chat's draft on every device (§6), unless it
  /// [keepsDraft], as a message the app sends for a note does (L156).
  /// Its [chips], the skills, commands and files you picked in it, reach
  /// the agent in its own form, a file as its path (S230); one that starts
  /// with a command its agent's terminal keeps is refused, and never
  /// reaches it. With the app's [sendId] for it, it's typed once, through
  /// a restart (S301): a send of an id sent before types nothing, and
  /// answers as the first did. One that [stopsLoop], the strip's Stop of
  /// the chat's loop, `Stop the loop "<its words>".` (S531; goals.md), is
  /// marked so in its send's record: its own line draws as the loop's
  /// stop, by you, and no bubble.
  _ida.Future<bool> sendToChat(
    int chatId,
    String text, {
    List<_invvmr0o.ChatImage>? images,
    bool? keepsDraft,
    List<_ib9qcymk.MessageChip>? chips,
    String? sendId,
    bool? stopsLoop,
  }) => caller.callServerEndpoint<bool>(
    'agents',
    'sendToChat',
    {
      'chatId': chatId,
      'text': text,
      'images': images,
      'keepsDraft': keepsDraft,
      'chips': chips,
      'sendId': sendId,
      'stopsLoop': stopsLoop,
    },
  );

  /// What became of the message the app sent with [sendId] (S307;
  /// startup.md, *A message is on its way until a caught-up server
  /// confirms or refuses it*): `typed`, with the chat item its own line in
  /// the transcript became; `saved`, on its way, typed after a restart
  /// too; `refused`, with why; or `none`, no record of it, which, asked
  /// once its chat is caught up (ChatModel.caughtUp), means it never
  /// reached the server, and the app sends it again.
  _ida.Future<_immqaodv.SendFate> sendFate(String sendId) =>
      caller.callServerEndpoint<_immqaodv.SendFate>(
        'agents',
        'sendFate',
        {'sendId': sendId},
      );

  /// Cancels chat [chatId]'s waiting message [messageId], the id its item
  /// has, before it is marked going in (§21); or takes out one Not sent
  /// ([ChatItem.notSent]; S766), as Edit does to put it back in its box:
  /// once, `notFound` for one taken out already.
  _ida.Future<void> cancel(
    int chatId,
    String messageId,
  ) => caller.callServerEndpoint<void>(
    'agents',
    'cancel',
    {
      'chatId': chatId,
      'messageId': messageId,
    },
  );

  /// Sends chat [chatId]'s message [messageId], the id its item has, again:
  /// one that never went in, as its agent ended first ([ChatItem.notSent];
  /// S766), as the server kept it, its images and your picks with it, so any
  /// device can. It goes as your message does, starting an agent that ended,
  /// and answers whether it waits; refused, it throws as [sendToChat], and
  /// its item stays, with the new reason. Yours alone: an agent's process is
  /// refused.
  _ida.Future<bool> sendAgain(
    int chatId,
    String messageId,
  ) => caller.callServerEndpoint<bool>(
    'agents',
    'sendAgain',
    {
      'chatId': chatId,
      'messageId': messageId,
    },
  );
}

/// What Ruddr's hooks send the server as it came, for it to read and stamp
/// (S268; platform.md, What every machine needs: hooks need neither GNU's
/// `date` nor `jq`, the server stamps the time), through the agents' CLI,
/// each call carrying the calling agent's token, from its RUDDR_TOKEN.
/// {@category Endpoint}
class EndpointHooks extends _isc.EndpointRef {
  EndpointHooks(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'hooks';

  /// `ruddr hook statusline`: the line Claude's status line drew in hc
  /// terminal [terminal], from its HC_TERMINAL_ID, its input [input] as
  /// JSON, which the server labels the terminal from (StatusLines): a
  /// chat's, by its agent's token, or that of a subscription's read with no
  /// message under way, by the read's own (S664; TokenReads.takes).
  ///
  /// Throws [AgentException] `unauthorized` for any other token, one of a
  /// read that ended among them, or for a terminal that isn't its chat's or
  /// its read's.
  _ida.Future<void> statusLine(
    String token,
    String terminal,
    String input,
  ) => caller.callServerEndpoint<void>(
    'hooks',
    'statusLine',
    {
      'token': token,
      'terminal': terminal,
      'input': input,
    },
  );

  /// `ruddr hook stop`: the turn the calling agent ends, its Stop hook's
  /// input [input] as JSON (S749; loading.md, *A disk that takes no
  /// writes*), whose `last_assistant_message`, its last words, the server
  /// shows from memory where the agent's own record can't take them
  /// (LastWords). It returns at once: that record has a moment to.
  ///
  /// Throws [AgentException] `unauthorized` for a token of no chat's agent.
  _ida.Future<void> stop(
    String token,
    String input,
  ) => caller.callServerEndpoint<void>(
    'hooks',
    'stop',
    {
      'token': token,
      'input': input,
    },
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
  /// from the chat" (§8.4), so it isn't used yet. The owner's answer: an
  /// agent's process is refused (§20, Only the app speaks for you).
  _ida.Future<_i949cpe1.ApprovalAnswer> answer(
    String approvalId,
    bool allow, {
    String? message,
  }) => caller.callServerEndpoint<_i949cpe1.ApprovalAnswer>(
    'approvals',
    'answer',
    {
      'approvalId': approvalId,
      'allow': allow,
      'message': message,
    },
  );
}

/// The calls (SPEC §12.3, §24; S51): each call made while an app watches,
/// shown as where it is says.
/// {@category Endpoint}
class EndpointCalls extends _isc.EndpointRef {
  EndpointCalls(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'calls';

  /// Each call while the app watches, from [place], where it is: it sends
  /// one at once, at each change and every 60 s. No snapshot.
  _ida.Stream<_iv4ld0mc.CallEvent> watch(
    _ida.Stream<_i0vjymfy.AppPlace> place,
  ) =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_iv4ld0mc.CallEvent>,
        _iv4ld0mc.CallEvent
      >(
        'calls',
        'watch',
        {},
        {'place': place},
      );

  /// The newest call of [type] on chat [chatId], of [decisionId] or
  /// [approvalId] when its push named one; null for none. An Android
  /// phone's Ruddr from before A576 reads its notification's words here;
  /// one since shows those its push carries.
  _ida.Future<_iud8c6yx.CallView?> read(
    int chatId,
    _iwqtp2m2.CallType type,
    int? decisionId,
    String? approvalId,
  ) => caller.callServerEndpoint<_iud8c6yx.CallView?>(
    'calls',
    'read',
    {
      'chatId': chatId,
      'type': type,
      'decisionId': decisionId,
      'approvalId': approvalId,
    },
  );
}

/// The phones calls are pushed to (SPEC §12.3, §24), and what each paired
/// device counts of its frames (S965). Errors are [AgentException]s.
/// {@category Endpoint}
class EndpointDevices extends _isc.EndpointRef {
  EndpointDevices(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'devices';

  /// Registers a push target: [fcmToken], the phone app's FCM token, on
  /// [platform], with the public half of its phone's [noteKey] (S449),
  /// which each push is sealed to and an older app sends none of.
  /// Registering a token again keeps one row for it, as this call says.
  /// Yours alone (S269): only a paired app's call registers one.
  _ida.Future<void> register(
    _iqu4gab7.DevicePlatform platform,
    String fcmToken, {
    String? noteKey,
  }) => caller.callServerEndpoint<void>(
    'devices',
    'register',
    {
      'platform': platform,
      'fcmToken': fcmToken,
      'noteKey': noteKey,
    },
  );

  /// Takes what this device counted of its frames as you scrolled, a few
  /// [stretches] of it, its app of Ruddr's [version] (S965; [FrameTimes]).
  /// Kept after its reply, so it waits for none of it, and none that can't be
  /// kept fails it. Yours alone: only a paired app's call tells any.
  _ida.Future<void> scrolled(
    List<_ix0focrt.ScrollStretch> stretches, {
    String? version,
  }) => caller.callServerEndpoint<void>(
    'devices',
    'scrolled',
    {
      'stretches': stretches,
      'version': version,
    },
  );
}

/// What the server is and what changed in it (S90; the changelog,
/// design/changelog/index.html): its build and its changes, as its install
/// baked them. Read by the app, with its token (S446), and speaking for
/// no one; nothing is fetched from outside.
/// {@category Endpoint}
class EndpointChanges extends _isc.EndpointRef {
  EndpointChanges(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'changes';

  /// The server's build, the commit it was installed from, and its
  /// changes, the entries of `changelog.d` that landed with the server or
  /// the client, the newest landing first. A bundle built without git, or
  /// one whose baked file can't be read, answers with its build empty and
  /// no changes.
  ///
  /// An app that holds the changes it was last told names them by the mark
  /// they came with, [held] (A461): while they stand, it's answered so, with
  /// none of them ([ServerChanges.asHeld]). One that names none gets them
  /// all.
  _ida.Future<_i6jxd3st.ServerChanges> list({String? held}) =>
      caller.callServerEndpoint<_i6jxd3st.ServerChanges>(
        'changes',
        'list',
        {'held': held},
      );
}

/// One chat's history, live stream and draft (SPEC §6, §12.3, §12.4).
/// Errors are [AgentException]s.
/// {@category Endpoint}
class EndpointChat extends _isc.EndpointRef {
  EndpointChat(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'chat';

  /// The page of the chat's history ending at [before], or its newest.
  _ida.Future<_iddko62d.ChatPage> page(
    int chatId, {
    String? before,
  }) => caller.callServerEndpoint<_iddko62d.ChatPage>(
    'chat',
    'page',
    {
      'chatId': chatId,
      'before': before,
    },
  );

  /// Chat [chatId]'s model whole, as `chats.watchModels` sends a chat's
  /// (S154), read once: for a chat it doesn't list, as an archived one,
  /// or hasn't brought yet (A455), as it opens. Nothing of it follows. With
  /// [cards], the app takes each decision and page as its card reads it,
  /// as `chats.watchModels` has it (S527); an app from before names none,
  /// and takes each whole. With [holdsNone], as an app since S567 asks, a
  /// review no chat holds is among its pages, its [Page.chatId] 0; an app
  /// before it is sent none. With [messagesFirst], as an app since S728 asks
  /// of a chat its stream lists and hasn't brought yet, it answers once the
  /// chat's messages are read: its [ChatModel.follows] names every other
  /// part, which the stream's own copy brings, and its [ChatModel.answerKey]
  /// when that copy has caught up with it. Read whole all the same for a
  /// chat no stream of the app that calls holds; a server from before
  /// ignores it, and reads it whole. With [recentUnits], its state's units
  /// are as `chats.watchModels` has them (S924). `notFound` for a chat the
  /// server doesn't have.
  _ida.Future<_iiityp90.ChatModel> model(
    int chatId, {
    bool? cards,
    bool? holdsNone,
    bool? messagesFirst,
    bool? recentUnits,
  }) => caller.callServerEndpoint<_iiityp90.ChatModel>(
    'chat',
    'model',
    {
      'chatId': chatId,
      'cards': cards,
      'holdsNone': holdsNone,
      'messagesFirst': messagesFirst,
      'recentUnits': recentUnits,
    },
  );

  /// The page of chat [chatId]'s history ending at the cursor [before],
  /// above its current turn (S154): its items cut as its model's are, with
  /// the decisions and pages its cards and lines hold, each as it stands.
  /// The first takes its turn's `before`, each next one the page's. Sent
  /// as soon as its items are read while a `chats.watchModels` stream of
  /// the app that calls holds the chat (chat-open/p1 A): its records come
  /// on that stream, then a `follows` keyed by [before]
  /// (ChatHistory.follows). With [pieces], a page is as long as what the
  /// thread draws of it fills the devices' view, a piece more, each
  /// message, line alone and run whole, a run as its last four lines and
  /// a rest, where the chat's map is cut (S598); without it, and past
  /// there, a page holds the transcripts' items as far as a page reads,
  /// as an older app reads them. With [holdsNone], as [model]'s.
  _ida.Future<_ie7vgn7o.ChatHistory> history(
    int chatId,
    String before, {
    bool? pieces,
    bool? holdsNone,
  }) => caller.callServerEndpoint<_ie7vgn7o.ChatHistory>(
    'chat',
    'history',
    {
      'chatId': chatId,
      'before': before,
      'pieces': pieces,
      'holdsNone': holdsNone,
    },
  );

  /// The history above chat [chatId]'s turn that fills the first view of
  /// the devices' chat panel (A170), as its model would hold it, for the
  /// fill [key] names (ChatTurn.fillKey): a member's, whose model leaves
  /// it out, read as it opens. Its items cut as a model's are, each run
  /// held as it shows open, with the decisions and pages its cards and
  /// lines hold; its `before` the cursor a scroll up reads on from; its
  /// `fillKey` the key it filled for, the server's now, which a key that
  /// isn't it gets at once with no items. Its records come as [history]'s
  /// do, its `follows` keyed by [key] (chat-open/p1 A). With [holdsNone],
  /// as [model]'s. `notFound` for a chat the server doesn't have.
  _ida.Future<_ie7vgn7o.ChatHistory> fill(
    int chatId,
    String key, {
    bool? holdsNone,
  }) => caller.callServerEndpoint<_ie7vgn7o.ChatHistory>(
    'chat',
    'fill',
    {
      'chatId': chatId,
      'key': key,
      'holdsNone': holdsNone,
    },
  );

  /// The item of chat [chatId] whole that [wholeAt] names (S154): one its
  /// model or its history sent cut, read from its transcript's line as
  /// it's opened; take its texts, which its line alone tells whole.
  /// `invalid` for a place the server didn't write, `notFound` for a line
  /// that no longer holds it.
  _ida.Future<_ixhwxsf3.ChatItem> item(
    int chatId,
    String wholeAt,
  ) => caller.callServerEndpoint<_ixhwxsf3.ChatItem>(
    'chat',
    'item',
    {
      'chatId': chatId,
      'wholeAt': wholeAt,
    },
  );

  /// Chat [chatId]'s message [itemId] whole, by its item's id, however far
  /// back it was said (A626): what a thread you're about to start is on,
  /// for a device whose pages don't hold it. `notFound` for no such message.
  _ida.Future<_ixhwxsf3.ChatItem> message(
    int chatId,
    String itemId,
  ) => caller.callServerEndpoint<_ixhwxsf3.ChatItem>(
    'chat',
    'message',
    {
      'chatId': chatId,
      'itemId': itemId,
    },
  );

  /// The chat's map (S119; scroll.md, Build notes): its history in
  /// stretches of about a page, the oldest first, each with when it ran,
  /// what the thread draws of it (bubbles, folded runs, lines alone) and
  /// the cursor [page] reads the page that holds it with; and where each
  /// of its days starts, by the server's local clock. Its stream's `map`
  /// events bring what changes as it grows. Opening the thread at a
  /// stretch or a day is [page] with that stretch's cursor.
  _ida.Future<_iudd7tjh.ChatMap> map(int chatId) =>
      caller.callServerEndpoint<_iudd7tjh.ChatMap>(
        'chat',
        'map',
        {'chatId': chatId},
      );

  /// What the chat's Pages lists after its open pages (S103; live.md, The
  /// chat's Pages; in place of SPEC §12.3's artifacts.list): its artifacts,
  /// then every link that went by in it, each once, the newest first, read
  /// from its agent's record, local ones marked; none you removed, until
  /// it goes by again.
  _ida.Future<_ih1mcj77.ChatLinks> links(int chatId) =>
      caller.callServerEndpoint<_ih1mcj77.ChatLinks>(
        'chat',
        'links',
        {'chatId': chatId},
      );

  /// The chat's artifact at [url] pictured in the app's [dark] or light
  /// theme (S113): the file it was last published from, its top at 1,280
  /// by 800 as WebP, as a page's version is pictured; kept per artifact and
  /// version, taken the first time it's asked for, so it may take some
  /// seconds. Null when the chat lists no such artifact, its file has gone,
  /// or it can't be pictured.
  _ida.Future<_idt.ByteData?> artifactPicture(
    int chatId,
    String url,
    bool dark,
  ) => caller.callServerEndpoint<_idt.ByteData?>(
    'chat',
    'artifactPicture',
    {
      'chatId': chatId,
      'url': url,
      'dark': dark,
    },
  );

  /// Removes the link to [url] from the chat's Pages (S103), on every
  /// device, until it goes by in the chat again. An agent's process is
  /// refused (§20, Only the app speaks for you).
  _ida.Future<void> removeLink(
    int chatId,
    String url,
  ) => caller.callServerEndpoint<void>(
    'chat',
    'removeLink',
    {
      'chatId': chatId,
      'url': url,
    },
  );

  /// What chat [chatId] is on, on GitHub (S1027; review.md, *What a chat is
  /// on*): first as it stands, empty for nothing, then whole each time any of it
  /// moves. For the chat in front alone: while an app listens, its pull requests
  /// are read as those of its cards are, in the same question. `notFound` for a
  /// chat the server doesn't have.
  _ida.Stream<_igncpurw.ChatOn> watchOn(int chatId) =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_igncpurw.ChatOn>,
        _igncpurw.ChatOn
      >(
        'chat',
        'watchOn',
        {'chatId': chatId},
        {},
      );

  /// × on pull request or issue [number] of [repository], as `owner/name`, that
  /// you linked in chat [chatId] (S1027): the chat is on it no more, on every
  /// device, until its address comes in a later message of yours. One it's on
  /// some other way stays, and one it isn't on is no error. An agent's process
  /// is refused (§20, Only the app speaks for you).
  _ida.Future<void> unlink(
    int chatId,
    String repository,
    int number,
  ) => caller.callServerEndpoint<void>(
    'chat',
    'unlink',
    {
      'chatId': chatId,
      'repository': repository,
      'number': number,
    },
  );

  /// `resync` first, then live items, status and turns.
  _ida.Stream<_iaisfltw.ChatEvent> watch(int chatId) =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_iaisfltw.ChatEvent>,
        _iaisfltw.ChatEvent
      >(
        'chat',
        'watch',
        {'chatId': chatId},
        {},
      );

  /// Where each of chat [chatId]'s subagents is (S976), while its app shows
  /// them: first as they stand, those at work and the newest that ended, then
  /// whole each time that moves, a step or a count of tokens at most once a
  /// second. Only while an app listens is any of it read. `notFound` for a chat
  /// the server doesn't have.
  _ida.Stream<_iyibqpja.SubagentsNow> watchSubagents(int chatId) =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_iyibqpja.SubagentsNow>,
        _iyibqpja.SubagentsNow
      >(
        'chat',
        'watchSubagents',
        {'chatId': chatId},
        {},
      );

  /// The run of chat [chatId]'s subagent [id], by its [BackgroundRun.id] or
  /// its call's [CallRun.id] (S976): what it says of itself, then its newest
  /// page, then what comes in it. One that ended opens too, for as long as its
  /// agent's program keeps what it wrote; what can be read of it is its
  /// [SubagentRun.record]. `notFound` for a chat the server doesn't have.
  _ida.Stream<_i7jsckug.SubagentEvent> watchSubagent(
    int chatId,
    String id,
  ) =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_i7jsckug.SubagentEvent>,
        _i7jsckug.SubagentEvent
      >(
        'chat',
        'watchSubagent',
        {
          'chatId': chatId,
          'id': id,
        },
        {},
      );

  /// The page of that run ending at [before], or its newest, as [page] gives a
  /// chat's (S976); an item cut in it reads whole by [item], as a chat's does.
  /// `notFound` for a subagent whose transcript is gone, too; `invalid` for a
  /// cursor this server did not make.
  _ida.Future<_iddko62d.ChatPage> subagentPage(
    int chatId,
    String id, {
    String? before,
  }) => caller.callServerEndpoint<_iddko62d.ChatPage>(
    'chat',
    'subagentPage',
    {
      'chatId': chatId,
      'id': id,
      'before': before,
    },
  );

  /// What was said in that run that holds every one of [words], as [find] tells
  /// a chat's (S976): what it was asked, where its agent wrote it plain, its
  /// words and its notes, each by its item's id and time. It takes the place of
  /// the app's search before, a chat's too, and that one its own.
  _ida.Stream<_it7i1s75.ChatFound> findSubagent(
    int chatId,
    String id,
    String words,
  ) =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_it7i1s75.ChatFound>,
        _it7i1s75.ChatFound
      >(
        'chat',
        'findSubagent',
        {
          'chatId': chatId,
          'id': id,
          'words': words,
        },
        {},
      );

  /// What the command [id] that chat [chatId]'s agent left running, or one of
  /// its subagents, by its [BackgroundRun.id], printed so far (S976): first as
  /// it stands, then whole each time it moves, at most once a second, until it
  /// ended. `notFound` for a chat the server doesn't have, or a command it
  /// doesn't know.
  _ida.Stream<_ixzf4sde.CommandPrinted> watchCommand(
    int chatId,
    String id,
  ) =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_ixzf4sde.CommandPrinted>,
        _ixzf4sde.CommandPrinted
      >(
        'chat',
        'watchCommand',
        {
          'chatId': chatId,
          'id': id,
        },
        {},
      );

  /// What was said in chat [chatId] that holds every one of [words], as you
  /// typed them (S758; `find_words.dart` of the client's reads them), the
  /// newest first, as its transcripts are read back: your messages, its
  /// agent's, the mails between it and other agents, the images you
  /// attached by their names, and its decisions, pages and threads by
  /// theirs, or by their code typed alone, as `p4` or `t3`. What was said in
  /// a side thread is found as the thread, once, by its newest message that
  /// holds them (S836), as no page of the chat's holds that message. An
  /// item found opens at its time, by its id. It ends with its
  /// last word ([ChatFound.done]); as you stop listening; or, with none, as
  /// the app that calls looks for something else. Nothing of it is kept.
  /// `notFound` for a chat the server doesn't have.
  _ida.Stream<_it7i1s75.ChatFound> find(
    int chatId,
    String words,
  ) =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_it7i1s75.ChatFound>,
        _it7i1s75.ChatFound
      >(
        'chat',
        'find',
        {
          'chatId': chatId,
          'words': words,
        },
        {},
      );

  /// Replaces chat [chatId]'s draft with [text], and its [images] in their
  /// places, its [chips] and what the app keeps beside them, [extra], as
  /// `drafts.set` takes them (S748); with no words and no picture, it's
  /// cleared: the last write wins, from any device. An app from before gives
  /// none of the three, and what the draft held of them stays. Words a device
  /// held say how long ago you typed them, [typedAgo], and over which draft,
  /// [typedOver], and any say which of the device's writes it is, [write], as
  /// `drafts.set` takes them. Answers with
  /// the draft stored and its number, which the chat's watchers get as a
  /// `draft` event, or with the one that stands, typed or cleared after them;
  /// `notFound` for a picture the server keeps no more.
  _ida.Future<_igtg7tjd.ChatDraft> setDraft(
    int chatId,
    String text, {
    List<_i5ew5i9o.DraftImage>? images,
    List<_ib9qcymk.MessageChip>? chips,
    String? extra,
    Duration? typedAgo,
    int? typedOver,
    _iwav2lzb.DraftWrite? write,
  }) => caller.callServerEndpoint<_igtg7tjd.ChatDraft>(
    'chat',
    'setDraft',
    {
      'chatId': chatId,
      'text': text,
      'images': images,
      'chips': chips,
      'extra': extra,
      'typedAgo': typedAgo,
      'typedOver': typedOver,
      'write': write,
    },
  );

  /// Stages [text], the words of chat [chatId]'s box, with its [images],
  /// [chips] and [extra] as [setDraft] takes them, on top of its staged
  /// messages, and clears its draft as a send does (S118; chat.md, Stage a
  /// message, send another, bring it back): one change, numbered as a
  /// draft's write is, whose number is the staged message's id. Answers
  /// with the draft stored, its staged messages with it, which the chat's
  /// watchers get as a `draft` event. `invalid` for no words and no picture.
  ///
  /// With [sendId], the app's id for it, it's staged once (S714): a call of
  /// an id staged before stages nothing, once it was brought back or
  /// discarded too, and answers with the draft the first stored, its number
  /// that message's id, whatever changed since; an app built before S714
  /// calls without.
  _ida.Future<_igtg7tjd.ChatDraft> stage(
    int chatId,
    String text, {
    List<_i5ew5i9o.DraftImage>? images,
    List<_ib9qcymk.MessageChip>? chips,
    String? extra,
    String? sendId,
  }) => caller.callServerEndpoint<_igtg7tjd.ChatDraft>(
    'chat',
    'stage',
    {
      'chatId': chatId,
      'text': text,
      'images': images,
      'chips': chips,
      'extra': extra,
      'sendId': sendId,
    },
  );

  /// Brings chat [chatId]'s staged message [stagedId] back as its draft
  /// (S118), the draft's words, when it holds any, staged in its place in
  /// the same change. Answers as [stage] does; `notFound` for a message the
  /// chat no longer stages, brought back or discarded on any device.
  _ida.Future<_igtg7tjd.ChatDraft> bringBack(
    int chatId,
    int stagedId,
  ) => caller.callServerEndpoint<_igtg7tjd.ChatDraft>(
    'chat',
    'bringBack',
    {
      'chatId': chatId,
      'stagedId': stagedId,
    },
  );

  /// Discards chat [chatId]'s staged message [stagedId] (S118), the draft
  /// left as it is. Answers as [stage] does; `notFound` as [bringBack].
  _ida.Future<_igtg7tjd.ChatDraft> discardStaged(
    int chatId,
    int stagedId,
  ) => caller.callServerEndpoint<_igtg7tjd.ChatDraft>(
    'chat',
    'discardStaged',
    {
      'chatId': chatId,
      'stagedId': stagedId,
    },
  );

  /// The bytes of chat [chatId]'s image [imageId], one a message of yours
  /// carried (S72), as its item's `images` names it: from the chat's own
  /// folder, never any other path; `notFound` for one that isn't there.
  _ida.Future<_idt.ByteData> image(
    int chatId,
    String imageId,
  ) => caller.callServerEndpoint<_idt.ByteData>(
    'chat',
    'image',
    {
      'chatId': chatId,
      'imageId': imageId,
    },
  );
}

/// The rail's rows (SPEC §12.3), the chats' names (§19), when you saw
/// them (S82), and their compaction (§22). Errors are [AgentException]s.
/// {@category Endpoint}
class EndpointChats extends _isc.EndpointRef {
  EndpointChats(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'chats';

  /// Every chat, the most recently active first, then each change. With
  /// [agents], as an app since A621 asks, each agent's descriptor comes
  /// ahead of them, at once, as `agents.descriptors` reads it, so that the
  /// app asks for none; an app from before names nothing, and asks.
  _ida.Stream<_iqafsgwb.ChatListEvent> watchList({bool? agents}) =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_iqafsgwb.ChatListEvent>,
        _iqafsgwb.ChatListEvent
      >(
        'chats',
        'watchList',
        {'agents': agents},
        {},
      );

  /// Every chat not archived as it stands, one stream per device (S154):
  /// `listed` first, then each chat's model, its current turn, its draft
  /// and the parts read with it, sent as soon as its turn's items are
  /// read, each other part (the decisions and pages it holds, its map,
  /// state, threads, screen and history's date) after it as it's read,
  /// with a `follows` as those on their way shrink (chat-open/p1 A); then
  /// only what changes, in order. Each opening, one after a drop included,
  /// begins again so, for the app to replace what it held. [view], the
  /// device's largest view of a chat, is what each chat's history above
  /// its turn fills (A170), with the other devices'. The records of the
  /// pages of history the app reads (`chat.history`, `chat.fill`) come on
  /// its streams. With [cards], the app takes each decision and page as its
  /// card reads it, then what moved of it (S527; chat-open/p2 A); an app
  /// from before names none, and takes each whole, as it moves too. With
  /// [holdsNone], as an app since S567 asks, a review no chat holds is on
  /// it, its [Page.chatId] 0; an app before it is sent none. With
  /// [holds], the app takes marks (S643): it names each chat it holds by
  /// the mark that came with it, none as it first opens, and the server
  /// sends of those only what isn't as the app holds it; an app from
  /// before names nothing, and gets no mark. With [recentUnits], as an app
  /// since S924 asks, a coordinator's state holds its team's units open or
  /// over in the last day alone, `state.earlierUnits` reading the week's
  /// others; an app from before names none, and gets them all. [shows] is the
  /// chat the app opens on, read before the others as the server starts (S840);
  /// an app from before names none.
  _ida.Stream<_icvr3ep7.ChatModelEvent> watchModels(
    _isamarns.ChatView? view, {
    bool? cards,
    bool? holdsNone,
    List<_i3znyyex.HeldChat>? holds,
    bool? recentUnits,
    int? shows,
  }) =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_icvr3ep7.ChatModelEvent>,
        _icvr3ep7.ChatModelEvent
      >(
        'chats',
        'watchModels',
        {
          'view': view,
          'cards': cards,
          'holdsNone': holdsNone,
          'holds': holds,
          'recentUnits': recentUnits,
          'shows': shows,
        },
        {},
      );

  /// Every chat where [words] were said (S836), as a Find in one finds them
  /// (`chat.find`), an archived one too: each once, with the newest line that
  /// says them and how many do, the latest chats first, as they're found. It
  /// ends with its last word ([ChatsFound.done]); as you stop listening; or,
  /// with none, as the app that calls looks for something else: a key typed on
  /// ends the look before it. Nothing of it is kept. Yours alone, as a Find in
  /// one chat is: an agent's token is refused.
  _ida.Stream<_i785c5gr.ChatsFound> findSaid(String words) =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_i785c5gr.ChatsFound>,
        _i785c5gr.ChatsFound
      >(
        'chats',
        'findSaid',
        {'words': words},
        {},
      );

  /// Names chat [chatId] [name], yours: its row shows it over its agent's
  /// titles, on every device. Null or blank clears it, and the latest title
  /// shows again. The last call wins. Answers with nothing once it's named
  /// (L476).
  _ida.Future<void> rename(
    int chatId,
    String? name,
  ) => caller.callServerEndpoint<void>(
    'chats',
    'rename',
    {
      'chatId': chatId,
      'name': name,
    },
  );

  /// Gives chat [chatId] [role] after it's made (S133), null or blank for
  /// no role: a running agent takes it as it relaunches at its next idle
  /// moment, on its own session, model and effort, a paused one as it
  /// resumes; its row's role names it once it's in. Its own role again
  /// calls off one waiting. Answers once the role waits on its row. An
  /// agent's process is refused (§20, Only the app speaks for you): a
  /// role's instructions are words its agent follows.
  _ida.Future<void> setRole(
    int chatId,
    String? role,
  ) => caller.callServerEndpoint<void>(
    'chats',
    'setRole',
    {
      'chatId': chatId,
      'role': role,
    },
  );

  /// Delete (S101; agents.md, A chat's menu, Delete): Ruddr forgets chat
  /// [chatId], any chat, archived or not, and a coordinator's members with
  /// it: its messages, its name and its face; its row goes from the list,
  /// told as `removed`. Its pages and decisions stay with the project, and
  /// its agent ends, its session never deleted: Claude's or Codex's still,
  /// which Bring in can find again. Answers once it's forgotten. An agent's
  /// process is refused (§20, Only the app speaks for you).
  _ida.Future<void> delete(int chatId) => caller.callServerEndpoint<void>(
    'chats',
    'delete',
    {'chatId': chatId},
  );

  /// Marks chat [chatId] seen by you now (S82), as the app shows it and as
  /// it stops showing it: its row's seenAt takes the server's clock, kept
  /// across restarts, on every device. With [shows], whether it shows from
  /// now on on the device that calls (S520): one that shows has its reads
  /// go first among the start's, and its model first on that device's
  /// stream, told again as the app's connection comes back. With [upTo],
  /// the latest `forYouAt` the app had drawn of the chat and its members, the
  /// start of time for none, an event for you that came since is news still,
  /// on every device (S830): seenAt stops there, never moved back. An app
  /// from before names neither. An agent's process is refused (§20, Only the
  /// app speaks for you).
  _ida.Future<void> seen(
    int chatId, {
    bool? shows,
    DateTime? upTo,
  }) => caller.callServerEndpoint<void>(
    'chats',
    'seen',
    {
      'chatId': chatId,
      'shows': shows,
      'upTo': upTo,
    },
  );

  /// Compacts chat [chatId]'s agent: `/compact` goes in once its turn has
  /// ended and nothing waits, at once when that is so already. Its line
  /// shows you as the cause.
  _ida.Future<void> compact(int chatId) => caller.callServerEndpoint<void>(
    'chats',
    'compact',
    {'chatId': chatId},
  );

  /// Turns the idle rule on or off for chat [chatId]: whether the server
  /// compacts its agent after 50 idle minutes with a context over 150k
  /// tokens. The last call wins.
  _ida.Future<void> setAutoCompact(
    int chatId,
    bool on,
  ) => caller.callServerEndpoint<void>(
    'chats',
    'setAutoCompact',
    {
      'chatId': chatId,
      'on': on,
    },
  );

  /// `ruddr chat rename [<chat>]`, your housekeeping on your ask (S358;
  /// SPEC §20): names the chat [chat] reaches for the caller, its own for
  /// none, [name], as [rename] does. Returns the CLI's line, as
  /// `chat 12 · renamed`.
  _ida.Future<String> renameByAgent(
    String token,
    String? chat,
    String name,
  ) => caller.callServerEndpoint<String>(
    'chats',
    'renameByAgent',
    {
      'token': token,
      'chat': chat,
      'name': name,
    },
  );

  /// `ruddr chat archive [<chat>]` (S358): archives the chat [chat]
  /// reaches, as `agents.archive` does. Returns the CLI's line, as
  /// `chat 12 · archived`.
  _ida.Future<String> archiveByAgent(
    String token,
    String? chat,
  ) => caller.callServerEndpoint<String>(
    'chats',
    'archiveByAgent',
    {
      'token': token,
      'chat': chat,
    },
  );

  /// `ruddr chat delete <chat>` (S358): deletes the chat [chat] reaches,
  /// as [delete] does, never the caller's own or its coordinator's.
  /// Returns the CLI's line, as `chat 12 · deleted`.
  _ida.Future<String> deleteByAgent(
    String token,
    String? chat,
  ) => caller.callServerEndpoint<String>(
    'chats',
    'deleteByAgent',
    {
      'token': token,
      'chat': chat,
    },
  );

  /// `ruddr chat ls` (S358): the chats the list holds, archived ones too,
  /// a line each. Returns the CLI's lines.
  _ida.Future<String> listByAgent(String token) =>
      caller.callServerEndpoint<String>(
        'chats',
        'listByAgent',
        {'token': token},
      );
}

/// What you're writing in every box of Ruddr's but a chat's own, whose words
/// go by `chat.setDraft`, and an issue's, by `issues.setDraft` (S748;
/// chat.md, *Your draft follows you*): each by its place, the same on each of
/// your devices. Each call refuses an agent's process (§20, Only the app
/// speaks for you). Errors are [AgentException]s.
/// {@category Endpoint}
class EndpointDrafts extends _isc.EndpointRef {
  EndpointDrafts(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'drafts';

  /// Every box that holds something, then each as it changes.
  _ida.Stream<_iy2zgbu6.DraftsEvent> watch() =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_iy2zgbu6.DraftsEvent>,
        _iy2zgbu6.DraftsEvent
      >(
        'drafts',
        'watch',
        {},
        {},
      );

  /// Replaces what the box at [place] holds, as you typed it on a device:
  /// its [text], its [images] in their places, its [chips], a new thread's
  /// [title], what a new chat is set to, [newChat], and what the app keeps
  /// beside them, [extra]. The last write wins, whichever device it came
  /// from. With no words, pictures, title or [newChat] it holds nothing: a
  /// new chat you haven't begun keeps what it's set to with no words too, and
  /// goes once [newChat] is null. Returns the draft stored, numbered, which
  /// [watch] tells every device.
  ///
  /// What a device held while it couldn't reach the server says how long ago
  /// you typed it, [typedAgo], and over which draft of the box, by its
  /// number, [typedOver], null for none it knew: one written meanwhile and
  /// typed or cleared after it, on another device, stays, and is what this
  /// returns. A write the device didn't hold, or one from an older app,
  /// gives neither. One that gives [typedOver] alone, with nothing in it, takes
  /// out the draft of that number, as a message that waited for the server took
  /// it, and leaves any written since, whenever it was typed.
  ///
  /// [write] says which of the device's own writes it is, by its count of them:
  /// one that comes once a later one of its did, as after a network that went
  /// silent, leaves the box as it is, and returns what stands (S832). Null from
  /// an app that doesn't count them, which goes by when it was typed alone.
  ///
  /// A new chat's box whose chat started is that chat's own: a write that
  /// comes late, as from your other device, is its chat's draft
  /// (`chat.setDraft`), and is answered as one, its number past any the box
  /// had.
  ///
  /// Throws `notFound` for a chat or a thread that's gone, or a picture the
  /// server keeps no more, by its id: put it up again; `invalid` for a kind
  /// of place it doesn't know.
  _ida.Future<_igtg7tjd.ChatDraft> set(
    _isp1h15t.DraftPlace place,
    String text, {
    List<_i5ew5i9o.DraftImage>? images,
    List<_ib9qcymk.MessageChip>? chips,
    String? title,
    _ieus4ktc.NewChatDraft? newChat,
    String? extra,
    Duration? typedAgo,
    int? typedOver,
    _iwav2lzb.DraftWrite? write,
  }) => caller.callServerEndpoint<_igtg7tjd.ChatDraft>(
    'drafts',
    'set',
    {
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
    },
  );

  /// Keeps [image], as you paste it into any box, a chat's and an issue's
  /// too, and returns its id: what a draft names it by ([DraftImage]), and
  /// what a message takes it by in place of its bytes ([ChatImage.id]). One
  /// over 20 MB, or not a PNG, JPEG, GIF or WebP by its bytes, is `invalid`.
  /// One that no draft and no staged message has held for a day goes. For an
  /// app before S795, whose bytes go in base64: `pictures.begin` since.
  _ida.Future<String> putUp(_invvmr0o.ChatImage image) =>
      caller.callServerEndpoint<String>(
        'drafts',
        'putUp',
        {'image': image},
      );

  /// The bytes of the picture [id] ([putUp]), for your other devices, those
  /// before S795.
  ///
  /// Throws `notFound` for one the server keeps no more.
  _ida.Future<_idt.ByteData> image(String id) =>
      caller.callServerEndpoint<_idt.ByteData>(
        'drafts',
        'image',
        {'id': id},
      );
}

/// The pictures you send, put up once (S795; SPEC §12.2): what the server
/// has of one, before its bytes go by [PictureBytesEndpoint]. Each call
/// refuses an agent's process (§20, Only the app speaks for you).
/// {@category Endpoint}
class EndpointPictures extends _isc.EndpointRef {
  EndpointPictures(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'pictures';

  /// Begins putting up the picture you pasted or picked as [name], of [size]
  /// bytes, known by its [key], the first 20 digits of their SHA-256 in hex
  /// (`pictureKey`). It answers with its id once the server has it, in
  /// whichever chat, page, note or box, and none of it need go; else with
  /// how much of it came before its connection was cut, for the rest to go
  /// from there: by `PictureCalls.putUp`, as they are.
  ///
  /// Throws `invalid` for one over 20 MB, which never goes.
  _ida.Future<_irg2s2rp.PictureUp> begin(
    String name,
    String key,
    int size,
  ) => caller.callServerEndpoint<_irg2s2rp.PictureUp>(
    'pictures',
    'begin',
    {
      'name': name,
      'key': key,
      'size': size,
    },
  );
}

/// The decisions (SPEC §25; decisions.md): the agents' CLI opens, patches,
/// captures, settles and links them, reads them back and replies to your
/// notes and answers, which reach it typed in (S157), each call carrying
/// the calling agent's token, from its RUDDR_TOKEN, and acting in that
/// chat's project;
/// the app follows them, reads their versions, captures and threads, and
/// writes your notes and answers. Errors are [AgentException]s; a token of
/// no live chat is `unauthorized`.
/// {@category Endpoint}
class EndpointDecisions extends _isc.EndpointRef {
  EndpointDecisions(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'decisions';

  /// `ruddr decision open`: opens a decision of [kind] in [topic], from its
  /// [markdown], waited for with [waits], else going on with [goesOnWith];
  /// a page's question, pinned to the topic's page with [pageAt] (`--at`),
  /// [pageOn] (`--on`) and [fromNote] (`--from`), which a CLI built before
  /// pages doesn't send; a check's [checkAnswer] (`--answer`, S86), the
  /// word its one answer says, Done when none, as from a CLI built before
  /// it. Returns the CLI's line, as `shell/p8 · waiting · v1`.
  _ida.Future<String> open(
    String token,
    String topic,
    _i5mpaurx.DecisionKind kind,
    bool waits,
    String? goesOnWith,
    String markdown, {
    String? pageAt,
    String? pageOn,
    String? fromNote,
    String? checkAnswer,
  }) => caller.callServerEndpoint<String>(
    'decisions',
    'open',
    {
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
    },
  );

  /// `ruddr hook ask`, from Claude's AskUserQuestion hook (S66): opens a
  /// decision for each question of [input], the hook's input as it came,
  /// as JSON (S268), each waiting for your answer, and returns what the
  /// hook tells the agent as it denies the call, naming them.
  _ida.Future<String> ask(
    String token,
    String input,
  ) => caller.callServerEndpoint<String>(
    'decisions',
    'ask',
    {
      'token': token,
      'input': input,
    },
  );

  /// `ruddr decision show`: the caller's decision [id], as `shell/p8`, at
  /// [version], else its latest: a line with its state and, while it's
  /// open, whom it waits on, then the version's Markdown.
  _ida.Future<String> show(
    String token,
    String id,
    int? version,
  ) => caller.callServerEndpoint<String>(
    'decisions',
    'show',
    {
      'token': token,
      'id': id,
      'version': version,
    },
  );

  /// `ruddr decision patch`: replaces the caller's decision [id]'s block
  /// [block] with [markdown], or appends it as the next option, in a new
  /// version. Returns the CLI's line, as `shell/p8 · v2 · block A`.
  _ida.Future<String> patch(
    String token,
    String id,
    String block,
    String markdown,
  ) => caller.callServerEndpoint<String>(
    'decisions',
    'patch',
    {
      'token': token,
      'id': id,
      'block': block,
      'markdown': markdown,
    },
  );

  /// `ruddr decision capture`: copies the PNGs at [paths], absolute, into
  /// the caller's decision [id]'s captures, each replacing one of its name.
  /// Returns the CLI's line, as `8 captures replaced on a`.
  _ida.Future<String> addCaptures(
    String token,
    String id,
    List<String> paths,
  ) => caller.callServerEndpoint<String>(
    'decisions',
    'addCaptures',
    {
      'token': token,
      'id': id,
      'paths': paths,
    },
  );

  /// `ruddr decision wait`: puts the caller's decision [id], not blocking,
  /// in Needs you. Returns the CLI's line.
  _ida.Future<String> wait(
    String token,
    String id,
  ) => caller.callServerEndpoint<String>(
    'decisions',
    'wait',
    {
      'token': token,
      'id': id,
    },
  );

  /// `ruddr decision settle`: settles the caller's decision [id] on
  /// [options], keeping their captures and deleting the rest. Returns the
  /// CLI's line, as `shell/p8 · settled on A · 8 captures kept, 8 deleted`.
  _ida.Future<String> settle(
    String token,
    String id,
    List<String> options,
  ) => caller.callServerEndpoint<String>(
    'decisions',
    'settle',
    {
      'token': token,
      'id': id,
      'options': options,
    },
  );

  /// `ruddr decision withdraw`: takes back the caller's chat's decision
  /// [id], opened by mistake, with [reason] (S83): it waits on no one and
  /// reads Withdrawn. Returns the CLI's line, as `shell/p8 · withdrawn`.
  _ida.Future<String> withdraw(
    String token,
    String id,
    String reason,
  ) => caller.callServerEndpoint<String>(
    'decisions',
    'withdraw',
    {
      'token': token,
      'id': id,
      'reason': reason,
    },
  );

  /// `ruddr decision link`: links [commits] to the caller's decision [id],
  /// each of the project's repository, that of [folder], where the command
  /// ran, or another its project's chats work in (S702); a CLI built
  /// before it doesn't send [folder]. Returns the CLI's line, as
  /// `search/p2 · built · 3 commits`.
  _ida.Future<String> link(
    String token,
    String id,
    List<String> commits, {
    String? folder,
  }) => caller.callServerEndpoint<String>(
    'decisions',
    'link',
    {
      'token': token,
      'id': id,
      'commits': commits,
      'folder': folder,
    },
  );

  /// `ruddr decision list --open`: the caller's project's open decisions,
  /// one line each.
  _ida.Future<String> listOpen(String token) =>
      caller.callServerEndpoint<String>(
        'decisions',
        'listOpen',
        {'token': token},
      );

  /// `ruddr decision find`: the ids of the caller's project's decisions
  /// that [text] finds, as [search] finds them.
  _ida.Future<String> find(
    String token,
    String text,
  ) => caller.callServerEndpoint<String>(
    'decisions',
    'find',
    {
      'token': token,
      'text': text,
    },
  );

  /// `ruddr decision reply`: replies to your note or answer [note] in the
  /// caller's decision [id] with [markdown]. Returns the reply's id, as
  /// `n2`.
  _ida.Future<String> reply(
    String token,
    String id,
    String note,
    String markdown,
  ) => caller.callServerEndpoint<String>(
    'decisions',
    'reply',
    {
      'token': token,
      'id': id,
      'note': note,
      'markdown': markdown,
    },
  );

  /// Every decision's pointer row, with what a row of the Decisions view
  /// shows of it and whom it waits on, then each change, whom it waits on
  /// moving included.
  _ida.Stream<_izx306qe.DecisionEvent> watch() =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_izx306qe.DecisionEvent>,
        _izx306qe.DecisionEvent
      >(
        'decisions',
        'watch',
        {},
        {},
      );

  /// Decision [decisionId], its row's id: a snapshot of version [version],
  /// else its latest, with its blocks, the decision's captures' names and
  /// its thread; then each new entry of the thread and each change to the
  /// captures.
  _ida.Stream<_i7bwk0gq.DecisionViewEvent> get(
    int decisionId,
    int? version,
  ) =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_i7bwk0gq.DecisionViewEvent>,
        _i7bwk0gq.DecisionViewEvent
      >(
        'decisions',
        'get',
        {
          'decisionId': decisionId,
          'version': version,
        },
        {},
      );

  /// The app's Find: the decisions [text] finds, its case aside, in project
  /// [projectId], or in every project without it, or, given chat [chatId],
  /// where that chat's are kept, its project's or, for a chat in no
  /// project, its own (S355), the newest opened first: one whose code or
  /// id [text] is, by its code; any other by the first line that holds it,
  /// in its latest version's question, context and options, then in its
  /// thread's notes, answers and replies.
  _ida.Future<List<_i3skqhub.DecisionMatch>> search(
    String text, {
    int? projectId,
    int? chatId,
  }) => caller.callServerEndpoint<List<_i3skqhub.DecisionMatch>>(
    'decisions',
    'search',
    {
      'text': text,
      'projectId': projectId,
      'chatId': chatId,
    },
  );

  /// The bytes of decision [decisionId]'s capture [name], one of the names
  /// [get] gives.
  _ida.Future<_idt.ByteData> capture(
    int decisionId,
    String name,
  ) => caller.callServerEndpoint<_idt.ByteData>(
    'decisions',
    'capture',
    {
      'decisionId': decisionId,
      'name': name,
    },
  );

  /// Your note on decision [decisionId], pinned to [pin] (`q`, an option of
  /// [version], the version you saw, or a capture's name). From a page's
  /// question's element, with that element: the one [path] finds on
  /// [pageVersion], the version of the page you saw, showing [element], at
  /// the page's [address] with its state, and the [words] you selected in
  /// it (S409), null for the whole element. An app built before S64 calls
  /// without them, and one before S409 without [words]. Your [text]'s
  /// [images] are kept with the decision's chat's, as a message's are
  /// (S84); an app built before S84 calls without them. The skills and
  /// files you picked in it, its [chips], reach its agent in that agent's
  /// own form, as a page's note's do (S757); an app built before S757 calls
  /// without them, and its words go as they are. Returns its entry.
  /// With [sendId], the app's id for it, it's taken once (S491): a call of
  /// an id taken before writes nothing, and is answered with that one's
  /// entry, as a chat's send is (S301); an app built before S491 calls
  /// without. An agent's process is refused (§20, Only the app speaks for
  /// you).
  /// Taken, it empties the [box] it was written in (S748; `drafts.set`).
  _ida.Future<_ieyncbfw.DecisionEntry> note(
    int decisionId,
    int version,
    String pin,
    String text, {
    String? path,
    String? element,
    String? address,
    int? pageVersion,
    List<_invvmr0o.ChatImage>? images,
    List<_ib9qcymk.MessageChip>? chips,
    _ix4mayzx.QuotedWords? words,
    String? sendId,
    _isp1h15t.DraftPlace? box,
  }) => caller.callServerEndpoint<_ieyncbfw.DecisionEntry>(
    'decisions',
    'note',
    {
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
    },
  );

  /// Your answer to decision [decisionId]: [options] of [version], the
  /// version you saw, with [note] or none, and its [images] and [chips],
  /// kept as a note's are (S84, S757). Returns its entry. One that is
  /// answered takes no
  /// other answer until its agent replies. With [withNotes], as the app
  /// answers on a page (S136), a page's question whose page's notes go
  /// together keeps it with them until Send notes, another answer replacing
  /// it meanwhile; an app built before it calls without, and its answer
  /// goes at once. With [sendId], it's taken once, as [this.note] is
  /// (S491). An agent's process is refused (§20, Only the app speaks for
  /// you).
  /// Taken, it empties the [box] it was written in (S748; `drafts.set`).
  _ida.Future<_ieyncbfw.DecisionEntry> answer(
    int decisionId,
    int version,
    List<String> options,
    String? note, {
    List<_invvmr0o.ChatImage>? images,
    List<_ib9qcymk.MessageChip>? chips,
    bool? withNotes,
    String? sendId,
    _isp1h15t.DraftPlace? box,
  }) => caller.callServerEndpoint<_ieyncbfw.DecisionEntry>(
    'decisions',
    'answer',
    {
      'decisionId': decisionId,
      'version': version,
      'options': options,
      'note': note,
      'images': images,
      'chips': chips,
      'withNotes': withNotes,
      'sendId': sendId,
      'box': box,
    },
  );

  /// Deletes your [note], as `n3`, on decision [decisionId], a page's
  /// question, while it waits to be sent with its page's notes (S81), or
  /// your answer while it waits with them (S136). An agent's process is
  /// refused (§20, Only the app speaks for you).
  _ida.Future<void> delete(
    int decisionId,
    String note,
  ) => caller.callServerEndpoint<void>(
    'decisions',
    'delete',
    {
      'decisionId': decisionId,
      'note': note,
    },
  );

  /// Edits your [note], as `n3`, on decision [decisionId], a page's
  /// question, while it waits to be sent with its page's notes (S136): its
  /// words [text], its [images] and its [chips] (S757) in place of the
  /// note's. Returns the edit's entry. With [sendId], the app's id for it,
  /// it's taken once
  /// (S497): a call of an id taken before changes nothing, and is answered
  /// with the edit that one made, as [this.note]'s is (S491); an app built
  /// before S497 calls without. An agent's process is refused (§20, Only
  /// the app speaks for you).
  /// Taken, it empties the [box] it was written in (S748; `drafts.set`).
  _ida.Future<_ieyncbfw.DecisionEntry> edit(
    int decisionId,
    String note,
    String text, {
    List<_invvmr0o.ChatImage>? images,
    List<_ib9qcymk.MessageChip>? chips,
    String? sendId,
    _isp1h15t.DraftPlace? box,
  }) => caller.callServerEndpoint<_ieyncbfw.DecisionEntry>(
    'decisions',
    'edit',
    {
      'decisionId': decisionId,
      'note': note,
      'text': text,
      'images': images,
      'chips': chips,
      'sendId': sendId,
      'box': box,
    },
  );

  /// Clears decision [decisionId]'s mark for a reply you haven't seen, and
  /// with [version], the version the app showed you, keeps the newest you've
  /// seen on its row, never moved back. With [upTo], the number of the latest
  /// entry of its thread the app had drawn, as 5 for `n5`, 0 for none, a
  /// reply that came since keeps the mark (S830). An app built before either
  /// calls without it.
  _ida.Future<void> seen(
    int decisionId, {
    int? version,
    int? upTo,
  }) => caller.callServerEndpoint<void>(
    'decisions',
    'seen',
    {
      'decisionId': decisionId,
      'version': version,
      'upTo': upTo,
    },
  );
}

/// What you send Ruddr's makers from the app (S581; feedback.md): an
/// agent's answer you report, from your desktop or a paired phone.
/// {@category Endpoint}
class EndpointFeedback extends _isc.EndpointRef {
  EndpointFeedback(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'feedback';

  /// Reports [answer], an agent's answer you quote, to Ruddr's makers, with
  /// no account, signed in or not (feedback.md, How it travels): sent, past
  /// the day's 10, or ruddr.sh out of reach, which nothing tries again
  /// (AnswerReports). Nothing of it is kept.
  ///
  /// With [sendId], the app's id for it, it's sent once (S714): a call of
  /// an id that went is answered `sent`, and sends nothing; an app built
  /// before S714 calls without.
  ///
  /// Throws [AgentException] `invalid` for a quote past 16,000 characters
  /// or words past 4,000, before anything leaves.
  _ida.Future<_ibe0sfyr.AnswerReportOutcome> answer(
    _i149j90y.AnsweredWrong answer, {
    String? sendId,
  }) => caller.callServerEndpoint<_ibe0sfyr.AnswerReportOutcome>(
    'feedback',
    'answer',
    {
      'answer': answer,
      'sendId': sendId,
    },
  );
}

/// `ruddr feedback` (S652; feedback.md, How it travels): the agents' answers
/// people reported, for a machine signed in to an account on ruddr.sh's
/// admin list, which ruddr.sh holds each call to. From your own account on
/// this machine alone (HereKey), your agents' calls and yours, which take no
/// token, as from your own terminal or a nightly step.
///
/// Errors are [AgentException]s: `unauthorized` for a call from elsewhere
/// and for an account that isn't an admin's, `invalid` while the machine is
/// signed out, `unavailable` when ruddr.sh couldn't be reached.
/// {@category Endpoint}
class EndpointReportedAnswers extends _isc.EndpointRef {
  EndpointReportedAnswers(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'reportedAnswers';

  /// `ruddr feedback ls`: a line a report, the newest day first; with
  /// [onlyNew], as `--new`, those this machine hasn't printed yet, and
  /// nothing for none.
  _ida.Future<String> list({required bool onlyNew}) =>
      caller.callServerEndpoint<String>(
        'reportedAnswers',
        'list',
        {'onlyNew': onlyNew},
      );

  /// `ruddr feedback show`: the report [id], whole. `notFound` when there's
  /// none.
  _ida.Future<String> show(String id) => caller.callServerEndpoint<String>(
    'reportedAnswers',
    'show',
    {'id': id},
  );

  /// `ruddr feedback remove`: deletes the report [id] at ruddr.sh, for good.
  _ida.Future<String> remove(String id) => caller.callServerEndpoint<String>(
    'reportedAnswers',
    'remove',
    {'id': id},
  );
}

/// Files (S132; review.md, Round 3, Files): a project's repository read as
/// it stands, any worktree of it, for Code's Files. Each call names its
/// project, and its worktree by its full path, one of those [worktrees]
/// lists; a file by its path from the worktree's top. Errors are
/// [AgentException]s.
/// {@category Endpoint}
class EndpointFiles extends _isc.EndpointRef {
  EndpointFiles(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'files';

  /// Project [projectId]'s repository's worktrees, its main one first: each
  /// with its branch, who works there, and whether the picker folds it, as
  /// Ruddr's own and a member's check.
  _ida.Future<List<_im5gchgw.FilesWorktree>> worktrees(int projectId) =>
      caller.callServerEndpoint<List<_im5gchgw.FilesWorktree>>(
        'files',
        'worktrees',
        {'projectId': projectId},
      );

  /// The whole tree of [worktree] (S148): every folder and file of it,
  /// those git tracks and those it doesn't ignore, as the server keeps
  /// them, first whole, then whole again after each change, as a file
  /// comes or goes.
  _ida.Stream<_isnb59py.FilesTreeEvent> watchFilesTree(
    int projectId,
    String worktree,
  ) =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_isnb59py.FilesTreeEvent>,
        _isnb59py.FilesTreeEvent
      >(
        'files',
        'watchFilesTree',
        {
          'projectId': projectId,
          'worktree': worktree,
        },
        {},
      );

  /// Which text the file at [path] of [worktree] holds, by its hash, while a
  /// screen has it open (A625): first as it stands, then again after each
  /// write that changed it, whatever wrote it. [file] reads it.
  _ida.Stream<_i02a0p1b.FilesFileEvent> watchFile(
    int projectId,
    String worktree,
    String path,
  ) =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_i02a0p1b.FilesFileEvent>,
        _i02a0p1b.FilesFileEvent
      >(
        'files',
        'watchFile',
        {
          'projectId': projectId,
          'worktree': worktree,
          'path': path,
        },
        {},
      );

  /// What [folder] of [worktree] holds, empty for its top: its folders,
  /// then its files, those git tracks and those it doesn't ignore.
  _ida.Future<List<_imsva0j7.FilesEntry>> tree(
    int projectId,
    String worktree,
    String folder,
  ) => caller.callServerEndpoint<List<_imsva0j7.FilesEntry>>(
    'files',
    'tree',
    {
      'projectId': projectId,
      'worktree': worktree,
      'folder': folder,
    },
  );

  /// What folder [path] on this machine holds, for `#` with a path from
  /// `~/` or `/` (S230; shortcuts.md): its folders, then its files, every
  /// one, each path as [path] writes the folder. Your voice alone: an
  /// agent's process is refused (§20, Only the app speaks for you).
  _ida.Future<List<_imsva0j7.FilesEntry>> machineFolder(String path) =>
      caller.callServerEndpoint<List<_imsva0j7.FilesEntry>>(
        'files',
        'machineFolder',
        {'path': path},
      );

  /// The file at [path] of [worktree] as it stands, at once: its text, its
  /// hash and its language; [code] gives its tokens and symbols (S198).
  _ida.Future<_iakffwdm.FilesFile> file(
    int projectId,
    String worktree,
    String path,
  ) => caller.callServerEndpoint<_iakffwdm.FilesFile>(
    'files',
    'file',
    {
      'projectId': projectId,
      'worktree': worktree,
      'path': path,
    },
  );

  /// The code of the file at [path] of [worktree] whose text has [hash]
  /// ([FilesFile.hash]), from its language's server, once it has it
  /// (S198): its tokens, its symbols, as a tree, and the parts its server
  /// lacks; none for a hash that's no longer its text's.
  _ida.Future<_it675tw9.FilesCode?> code(
    int projectId,
    String worktree,
    String path,
    String hash,
  ) => caller.callServerEndpoint<_it675tw9.FilesCode?>(
    'files',
    'code',
    {
      'projectId': projectId,
      'worktree': worktree,
      'path': path,
      'hash': hash,
    },
  );

  /// The places of the symbol at [start] of line [line], from 1, of the
  /// file at [path] of [worktree] (S198): in that file, each with how it's
  /// used there, read or written, as its language's server marks them.
  _ida.Future<List<_i7wgx76o.ReviewSymbolPlace>> places(
    int projectId,
    String worktree,
    String path,
    int line,
    int start,
  ) => caller.callServerEndpoint<List<_i7wgx76o.ReviewSymbolPlace>>(
    'files',
    'places',
    {
      'projectId': projectId,
      'worktree': worktree,
      'path': path,
      'line': line,
      'start': start,
    },
  );

  /// The blame of the file at [path] of [worktree] whose text has [hash]
  /// (S199), as its text stands: each line's commit, who wrote it, when,
  /// and its subject, a line Ruddr's team landed naming its units, and
  /// one not committed yet as such; null for a hash that's no longer its
  /// text's. No lines for a file outside git, as one git doesn't track.
  _ida.Future<_ir2uhvnn.ReviewBlame?> blame(
    int projectId,
    String worktree,
    String path,
    String hash,
  ) => caller.callServerEndpoint<_ir2uhvnn.ReviewBlame?>(
    'files',
    'blame',
    {
      'projectId': projectId,
      'worktree': worktree,
      'path': path,
      'hash': hash,
    },
  );

  /// What the language server says of what's at [start] of line [line],
  /// from 1, of the file at [path] of [worktree], as Markdown; null for
  /// nothing.
  _ida.Future<String?> hover(
    int projectId,
    String worktree,
    String path,
    int line,
    int start,
  ) => caller.callServerEndpoint<String?>(
    'files',
    'hover',
    {
      'projectId': projectId,
      'worktree': worktree,
      'path': path,
      'line': line,
      'start': start,
    },
  );

  /// Where what's at [start] of line [line], from 1, of the file at [path]
  /// of [worktree] is defined, as its language's server says: F12.
  _ida.Future<List<_icxckvz5.ReviewPlace>> definition(
    int projectId,
    String worktree,
    String path,
    int line,
    int start,
  ) => caller.callServerEndpoint<List<_icxckvz5.ReviewPlace>>(
    'files',
    'definition',
    {
      'projectId': projectId,
      'worktree': worktree,
      'path': path,
      'line': line,
      'start': start,
    },
  );

  /// Where what's declared at [start] of line [line], from 1, of the file
  /// at [path] of [worktree] is used, its declaration left out (S162).
  _ida.Future<List<_icxckvz5.ReviewPlace>> usages(
    int projectId,
    String worktree,
    String path,
    int line,
    int start,
  ) => caller.callServerEndpoint<List<_icxckvz5.ReviewPlace>>(
    'files',
    'usages',
    {
      'projectId': projectId,
      'worktree': worktree,
      'path': path,
      'line': line,
      'start': start,
    },
  );

  /// Where the class or the method at [start] of line [line], from 1, of
  /// the file at [path] of [worktree] is implemented (S162).
  _ida.Future<List<_icxckvz5.ReviewPlace>> implementations(
    int projectId,
    String worktree,
    String path,
    int line,
    int start,
  ) => caller.callServerEndpoint<List<_icxckvz5.ReviewPlace>>(
    'files',
    'implementations',
    {
      'projectId': projectId,
      'worktree': worktree,
      'path': path,
      'line': line,
      'start': start,
    },
  );

  /// The files that words of [texts] name, the texts of chat [chatId] the
  /// app draws (S741): a message's, a thread's, a page's notes, a decision's.
  /// Each names its words that may be a file's, its code marks' and its
  /// links' addresses, as its Markdown has them, and when it was written.
  /// Answered as the files stand now, for those that name one alone, each
  /// with its project, its worktree and its path, as [file] takes them, and
  /// the lines its words give. At most 40 texts, and 200 words of each: more
  /// is refused.
  _ida.Future<List<_ihy1xdw4.NamedFile>> named(
    int chatId,
    List<_i9cpibsm.NamedText> texts,
  ) => caller.callServerEndpoint<List<_ihy1xdw4.NamedFile>>(
    'files',
    'named',
    {
      'chatId': chatId,
      'texts': texts,
    },
  );

  /// Find: the files of [worktree] whose names hold [words].
  _ida.Future<_ij728cla.FilesNames> findByName(
    int projectId,
    String worktree,
    String words,
  ) => caller.callServerEndpoint<_ij728cla.FilesNames>(
    'files',
    'findByName',
    {
      'projectId': projectId,
      'worktree': worktree,
      'words': words,
    },
  );

  /// Find: the lines of [worktree]'s files that hold [words].
  _ida.Future<_iidd6hwu.FilesMatches> findWords(
    int projectId,
    String worktree,
    String words,
  ) => caller.callServerEndpoint<_iidd6hwu.FilesMatches>(
    'files',
    'findWords',
    {
      'projectId': projectId,
      'worktree': worktree,
      'words': words,
    },
  );

  /// Find in a review (S209): the files of review [pageId]'s folder whose
  /// key is [folder] whose names hold [words], in its code at its head, a
  /// PR's too.
  _ida.Future<_ij728cla.FilesNames> findByNameInReview(
    int pageId,
    String folder,
    String words,
  ) => caller.callServerEndpoint<_ij728cla.FilesNames>(
    'files',
    'findByNameInReview',
    {
      'pageId': pageId,
      'folder': folder,
      'words': words,
    },
  );

  /// Find in a review (S209): the lines of review [pageId]'s folder whose
  /// key is [folder] that hold [words], in its code at its head, a PR's
  /// too.
  _ida.Future<_iidd6hwu.FilesMatches> findWordsInReview(
    int pageId,
    String folder,
    String words,
  ) => caller.callServerEndpoint<_iidd6hwu.FilesMatches>(
    'files',
    'findWordsInReview',
    {
      'pageId': pageId,
      'folder': folder,
      'words': words,
    },
  );

  /// The chat a [note] on the file at [path] of [worktree] goes to unless
  /// you name another (S792): the one whose agent last wrote that file, none
  /// archived or deleted; null for none, so you name one.
  _ida.Future<int?> writer(
    int projectId,
    String worktree,
    String path,
  ) => caller.callServerEndpoint<int?>(
    'files',
    'writer',
    {
      'projectId': projectId,
      'worktree': worktree,
      'path': path,
    },
  );

  /// Your note [text] on lines [first] to [last], from 1, of the file at
  /// [path] of [worktree], with its [images] as a message takes them: a
  /// thread of chat [chatId], else of the chat whose agent last wrote that
  /// file ([writer]), titled [topic], else by your first words. Returns the
  /// thread. An agent's process is refused (§20, Only the app speaks for
  /// you). With the app's [sendId] for it, it starts its
  /// thread once, as `threads.start` does (S629).
  /// Taken, it empties the [box] it was written in (S748; `drafts.set`).
  /// With what you [noted], those lines as you read them, it goes on them
  /// wherever they stand by now (A617); with none, as from an app before
  /// it, on the lines of those numbers.
  _ida.Future<_imjp6pcz.ChatThread> note(
    int projectId,
    String worktree,
    String path,
    int first,
    int last,
    String text, {
    String? topic,
    int? chatId,
    List<_invvmr0o.ChatImage>? images,
    List<_ib9qcymk.MessageChip>? chips,
    String? sendId,
    _isp1h15t.DraftPlace? box,
    _iffmoq93.FilesNoted? noted,
  }) => caller.callServerEndpoint<_imjp6pcz.ChatThread>(
    'files',
    'note',
    {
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
    },
  );

  /// Saves your [changes] to the Markdown file at [path] of [worktree],
  /// made on [opened], its text as you opened it (S408; docs.md, A
  /// Markdown file in Files): it's written in that folder, a change whose
  /// lines its agent changed since left out, and the chat working there is
  /// told. Returns the changes that saved and those that didn't. An agent's
  /// process is refused (§20, Only the app speaks for you).
  _ida.Future<_i7ja8knw.MarkdownSaved> save(
    int projectId,
    String worktree,
    String path,
    String opened,
    List<_is8424n4.MarkdownChange> changes,
  ) => caller.callServerEndpoint<_i7ja8knw.MarkdownSaved>(
    'files',
    'save',
    {
      'projectId': projectId,
      'worktree': worktree,
      'path': path,
      'opened': opened,
      'changes': changes,
    },
  );

  /// The page the server draws of the Markdown file at [path] of
  /// [worktree] as it stands (S433; docs.md, A Markdown file in Files), as
  /// a page's version draws its file: its HTML, its letters as `pages.kit`
  /// has them, by whether the app [hasLetters] of its own (A633). A file
  /// that isn't Markdown is refused, as [save] refuses it.
  _ida.Future<String> page(
    int projectId,
    String worktree,
    String path, {
    bool? hasLetters,
  }) => caller.callServerEndpoint<String>(
    'files',
    'page',
    {
      'projectId': projectId,
      'worktree': worktree,
      'path': path,
      'hasLetters': hasLetters,
    },
  );

  /// The bytes of the file at [path] of [worktree], which a page [page]
  /// draws loads by a relative address, as an image beside it (S433), as
  /// `pages.file` gives a page's version's; its type is its
  /// path's. A path out of [worktree], through `..` or a link, is refused.
  _ida.Future<_idt.ByteData> pageFile(
    int projectId,
    String worktree,
    String path,
  ) => caller.callServerEndpoint<_idt.ByteData>(
    'files',
    'pageFile',
    {
      'projectId': projectId,
      'worktree': worktree,
      'path': path,
    },
  );

  /// The part from byte [first] to byte [last] of the file [pageFile]
  /// gives, as `pages.filePart` gives a page's version's (L557).
  _ida.Future<_iawcasvs.PageFilePart> pageFilePart(
    int projectId,
    String worktree,
    String path,
    int? first,
    int? last,
  ) => caller.callServerEndpoint<_iawcasvs.PageFilePart>(
    'files',
    'pageFilePart',
    {
      'projectId': projectId,
      'worktree': worktree,
      'path': path,
      'first': first,
      'last': last,
    },
  );

  /// The file a link to [address] leads to, as it's written in the Markdown
  /// file at [from] of [worktree] (A731; docs.md, *A Markdown file in Files*),
  /// its `%20` and its `#` in it, as `reviews.linked` finds one in a review,
  /// but as the worktree stands now. Null for one on the web, or out of the
  /// worktree, for one Files doesn't read, for a folder, and where two files
  /// would do.
  _ida.Future<_i0vh5s7w.FilesLinked?> linked(
    int projectId,
    String worktree,
    String from,
    String address,
  ) => caller.callServerEndpoint<_i0vh5s7w.FilesLinked?>(
    'files',
    'linked',
    {
      'projectId': projectId,
      'worktree': worktree,
      'from': from,
      'address': address,
    },
  );

  /// The threads on lines of [worktree]'s files, each chat's, for Files'
  /// margin: a snapshot, then each change to one, a new one included.
  _ida.Stream<_ijywb9rf.ThreadEvent> notes(
    int projectId,
    String worktree,
  ) =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_ijywb9rf.ThreadEvent>,
        _ijywb9rf.ThreadEvent
      >(
        'files',
        'notes',
        {
          'projectId': projectId,
          'worktree': worktree,
        },
        {},
      );
}

/// The issues of a project's repository on GitHub (S569; github.md, *Pull
/// requests, Collaborators*): an issue a PR closes at a glance, read as
/// your gh login, and your reply to it, kept as a draft until Post sends
/// it, as Post alone writes to GitHub (AGENTS.md, *GitHub*); and its open
/// issues, as its Issues view lists them, from the server's copy of them
/// (S579; github.md, *Issues*), Find over it, and Start, which gives one
/// to a chat. Errors are [AgentException]s.
///
/// **An issue's repository** (S709): [watch], [reply], [discardReply],
/// [replyFromBox], [postSheet], [post], [open], [seen], [setDraft] and
/// [askDraft] take its `owner/name`, as the row of what you haven't posted
/// names it (`unposted.watch`), so one of a repository the project left, by
/// your pick of the other, still opens, posts and goes. With none, it's the
/// repository the project reads now.
///
/// **A PR's Conversation** takes the same calls by the PR's number, as GitHub
/// numbers both alike (A784): [watch], [reply], [discardReply],
/// [replyFromBox], [postSheet], [post] and [setDraft]. A note there is its
/// review's (`pages.note`, `reviews.draftOnLines`), never an issue's page's.
/// {@category Endpoint}
class EndpointIssues extends _isc.EndpointRef {
  EndpointIssues(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'issues';

  /// Project [projectId]'s issue [number] at a glance: as GitHub has it,
  /// its head, its opening post and its comments, from the server's copy at
  /// once where that holds it, read again behind it, then every minute and as
  /// the PRs' lanes find it moved (S986), with your reply
  /// waiting for Post, then again each time either moves. It ends once the
  /// project reads another repository on GitHub (S673), whose issue
  /// [number] it is when opened again. A project with no repository on
  /// GitHub, or a first read GitHub refused, is an error on the stream.
  /// Given its [repository], it stays on that one's, and doesn't end as the
  /// project moves.
  _ida.Stream<_i23mpq5z.IssueGlance> watch(
    int projectId,
    int number, {
    String? repository,
  }) =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_i23mpq5z.IssueGlance>,
        _i23mpq5z.IssueGlance
      >(
        'issues',
        'watch',
        {
          'projectId': projectId,
          'number': number,
          'repository': repository,
        },
        {},
      );

  /// Keeps [words] as your reply to project [projectId]'s issue [number],
  /// its one draft, for every device: in place of one that stands, as your edit
  /// of it, or with [joins] under it, a blank line between, as another comment
  /// (A620), which adds nothing sent again, as after an answer that was lost.
  /// An app from before A620 says neither, and its words take the place.
  /// Nothing reaches GitHub until Post. Blank words are refused. An agent's
  /// process is refused.
  /// Taken, it empties what it was written in (A784): the issue's own box, of
  /// the draft it [takes], by its number, one written since on another device
  /// staying; or the [box] that edits the reply where it waits (S748;
  /// `drafts.set`). From an app before A784, which names neither, both stay, for
  /// it to clear itself.
  /// It answers [words] as they were kept, as GitHub gets them, without what
  /// they joined: [post] is asked by them (A804). Never null: an app reads so a
  /// server from before, which answers nothing.
  _ida.Future<String?> reply(
    int projectId,
    int number,
    String words, {
    String? repository,
    bool? joins,
    _isp1h15t.DraftPlace? box,
    int? takes,
  }) => caller.callServerEndpoint<String?>(
    'issues',
    'reply',
    {
      'projectId': projectId,
      'number': number,
      'words': words,
      'repository': repository,
      'joins': joins,
      'box': box,
      'takes': takes,
    },
  );

  /// The words left on the Reply side of project [projectId]'s issue
  /// [number]'s box become your reply to it, its one draft, and leave the
  /// box (S709): what Post's sheet then reads, for an unposted row whose
  /// words are still in the box ([UnpostedRow.inBox]). With none there and a
  /// reply waiting, that one stays; with neither, it's refused. An agent's
  /// process is refused.
  _ida.Future<void> replyFromBox(
    int projectId,
    int number, {
    String? repository,
  }) => caller.callServerEndpoint<void>(
    'issues',
    'replyFromBox',
    {
      'projectId': projectId,
      'number': number,
      'repository': repository,
    },
  );

  /// Discards your reply to project [projectId]'s issue [number]: it never
  /// reaches GitHub. An agent's process is refused.
  _ida.Future<void> discardReply(
    int projectId,
    int number, {
    String? repository,
  }) => caller.callServerEndpoint<void>(
    'issues',
    'discardReply',
    {
      'projectId': projectId,
      'number': number,
      'repository': repository,
    },
  );

  /// Post's sheet for your reply to project [projectId]'s issue [number],
  /// read again as it opens: as whom it's sent, to which repository, whom
  /// GitHub notifies, the issue's author and those who commented, never
  /// you, and its words. With no reply waiting, it's refused.
  _ida.Future<_i4rzoxbm.IssuePostSheet> postSheet(
    int projectId,
    int number, {
    String? repository,
  }) => caller.callServerEndpoint<_i4rzoxbm.IssuePostSheet>(
    'issues',
    'postSheet',
    {
      'projectId': projectId,
      'number': number,
      'repository': repository,
    },
  );

  /// Post, on your click on its sheet: your reply to project [projectId]'s
  /// issue [number] goes to GitHub as your comment on it, once, while it
  /// reads [words], the sheet's; then no draft stands, and the issue's
  /// glance reads it among its comments. One GitHub refuses, or whose
  /// words moved since the sheet read them, stays your draft, refused in
  /// GitHub's words or the server's. An agent's process is refused.
  _ida.Future<void> post(
    int projectId,
    int number,
    String words, {
    String? repository,
  }) => caller.callServerEndpoint<void>(
    'issues',
    'post',
    {
      'projectId': projectId,
      'number': number,
      'words': words,
      'repository': repository,
    },
  );

  /// Project [projectId]'s open issues: a snapshot of the server's copy,
  /// with each tab's look, then each row as it changes, comes or goes, a
  /// look as a device moves one, and a reach as each read of GitHub ends.
  /// It reads GitHub as it opens and while it's open, as the PRs are read
  /// (github.md, *Reads and refresh*). With GitHub out of reach, the copy
  /// streams as it is, after a restart too. A project with no repository
  /// on GitHub, or none you can read, is an error on the stream, as the
  /// PRs'.
  _ida.Stream<_ige1axim.IssuesEvent> watchOpen(int projectId) =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_ige1axim.IssuesEvent>,
        _ige1axim.IssuesEvent
      >(
        'issues',
        'watchOpen',
        {'projectId': projectId},
        {},
      );

  /// You left [tab] of project [projectId]'s Issues view, having been shown
  /// what came up to [upTo], the latest `othersAt` among the rows it showed:
  /// its look moves there, never back, for every device
  /// ([IssuesEventKind.looked]). An agent's process is refused.
  _ida.Future<void> lookedAt(
    int projectId,
    _ilailpt1.IssueTab tab,
    DateTime upTo,
  ) => caller.callServerEndpoint<void>(
    'issues',
    'lookedAt',
    {
      'projectId': projectId,
      'tab': tab,
      'upTo': upTo,
    },
  );

  /// Find, in [tab] of project [projectId]'s Issues view, as [findAll] looks
  /// for [words], for an app built before S1020: the tab's issues alone, the
  /// latest first, each with where it matched as that app can draw it, since it
  /// leaves out one matched somewhere it doesn't know. Who answered goes as
  /// their comment; who it's assigned to, a pull request and a chat go as its
  /// title, for which its row says nothing.
  _ida.Future<List<_i5nt18m8.IssueFound>> find(
    int projectId,
    _ilailpt1.IssueTab tab,
    String words,
  ) => caller.callServerEndpoint<List<_i5nt18m8.IssueFound>>(
    'issues',
    'find',
    {
      'projectId': projectId,
      'tab': tab,
      'words': words,
    },
  );

  /// Find, in [tab] of project [projectId]'s Issues view (S1020): the issues of
  /// the copy that hold each of [words] by itself, whatever its case or its
  /// accents, those in quotes as they stand: in their number, title, author,
  /// labels, text and comments, who answered, who they're assigned to, the
  /// numbers of the open pull requests that close them, and the names of the
  /// chats on them. Each says where it matched that its row doesn't show: in the
  /// one text that holds all of those words, or else where the first of them is;
  /// beside them, those that match in the other tabs.
  _ida.Future<_itclc23i.IssuesFound> findAll(
    int projectId,
    _ilailpt1.IssueTab tab,
    String words,
  ) => caller.callServerEndpoint<_itclc23i.IssuesFound>(
    'issues',
    'findAll',
    {
      'projectId': projectId,
      'tab': tab,
      'words': words,
    },
  );

  /// Start, given to one of the project's chats: chat [chatId] gets one
  /// message as yours, [ask] as the box has it, then the issue's number,
  /// its address and its text as it stands, and the issue is linked to
  /// that chat. Your notes on the issue's page go with it (S591), and the
  /// page is that chat's. Nothing is written on GitHub. An issue already
  /// linked to another chat is refused (`invalid`, naming that chat). With
  /// the app's [sendId] for it, its message goes once: the same Start again
  /// answers as the first did. The skills, commands and files you picked in
  /// [ask], its [chips], reach that chat's agent in its own form, as a
  /// message's do (S757); an app built before S757 names none, and its words
  /// go as they are. An agent's process is refused.
  /// Taken, it empties the [box] it was written in (S748; `drafts.set`).
  _ida.Future<void> giveTo(
    int projectId,
    int number,
    int chatId,
    String ask, {
    List<_ib9qcymk.MessageChip>? chips,
    String? sendId,
    _isp1h15t.DraftPlace? box,
  }) => caller.callServerEndpoint<void>(
    'issues',
    'giveTo',
    {
      'projectId': projectId,
      'number': number,
      'chatId': chatId,
      'ask': ask,
      'chips': chips,
      'sendId': sendId,
      'box': box,
    },
  );

  /// Start on New coordinator: launches [request] as `agents.launch` takes
  /// it, its role, agent, model and effort as the card picked them, with
  /// [LaunchRequest.task] holding the box's ask, and [LaunchRequest.chips]
  /// what you picked in it (S757). The server sets the folder
  /// (the project's), the name (the issue's title) and the task (the
  /// message [giveTo] sends, made from that ask), and links the issue to
  /// the new chat. The new chat comes on `chats.watch`, and the row's
  /// `chatId` on [watchOpen]. An agent's process is refused.
  ///
  /// With an [element], it starts with your first note on the issue (S591),
  /// as [noteTo] takes one: [text] on [element] and [words], with [images],
  /// [chips] and [draft]. The chat, its link and the note are kept
  /// together, or none is. With the app's [sendId] for it, it starts once,
  /// and the new chat's row carries that id, as `agents.launch`'s does: the
  /// same Start again starts nothing.
  /// Taken, it empties the [box] it was written in (S748; `drafts.set`), and the
  /// issue's own of the draft its note [takes], as [noteTo]'s.
  _ida.Future<void> startCoordinator(
    int projectId,
    int number,
    _i0ppx3sh.LaunchRequest request, {
    String? element,
    String? text,
    _ix4mayzx.QuotedWords? words,
    List<_invvmr0o.ChatImage>? images,
    List<_ib9qcymk.MessageChip>? chips,
    bool? draft,
    String? sendId,
    _isp1h15t.DraftPlace? box,
    int? takes,
  }) => caller.callServerEndpoint<void>(
    'issues',
    'startCoordinator',
    {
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
    },
  );

  /// Undo of [giveTo], [noteTo] or [startCoordinator]: the issue is linked
  /// to no chat, its page is held by none (S591), and the message stays
  /// sent. A coordinator [startCoordinator] started for it is stopped and
  /// its chat deleted, with the first note it started with. An agent's
  /// process is refused.
  _ida.Future<void> takeBack(
    int projectId,
    int number,
  ) => caller.callServerEndpoint<void>(
    'issues',
    'takeBack',
    {
      'projectId': projectId,
      'number': number,
    },
  );

  /// Project [projectId]'s issue [number]'s page (S591; github.md, *An
  /// issue, opened*), its kind [PageKind.issue]: the one it has, or a new
  /// one, held by no chat, its `chatId` 0, until Start or [noteTo] gives
  /// the issue to one. Its notes, writes and thread are `pages`' own calls'.
  /// An agent's process is refused.
  _ida.Future<_i2vynv2w.Page> open(
    int projectId,
    int number, {
    String? repository,
  }) => caller.callServerEndpoint<_i2vynv2w.Page>(
    'issues',
    'open',
    {
      'projectId': projectId,
      'number': number,
      'repository': repository,
    },
  );

  /// Your first note on project [projectId]'s issue [number], and chat
  /// [chatId], which answers it (S591): [text] on [element], `post`,
  /// `comment-<GitHub's id>` or `issue`, on the [words] you selected in it,
  /// kept on the issue's page, and the issue given to that chat as [giveTo]
  /// gives it, the note in its message. With [draft], it's Draft reply, as
  /// [askDraft]'s. With the app's [sendId] for it, it's taken once. Refused
  /// (`invalid`) once a chat holds the page: `pages.note` takes it then.
  /// Returns the note's entry. An agent's process is refused.
  /// Taken, it empties the [box] it was written in (S748; `drafts.set`), and one
  /// on the whole issue the issue's own, of the draft it [takes], as
  /// `pages.note` says.
  _ida.Future<_ie1o6zhp.PageEntry> noteTo(
    int projectId,
    int number,
    int chatId,
    String element,
    String text, {
    _ix4mayzx.QuotedWords? words,
    List<_invvmr0o.ChatImage>? images,
    List<_ib9qcymk.MessageChip>? chips,
    bool? draft,
    String? sendId,
    _isp1h15t.DraftPlace? box,
    int? takes,
  }) => caller.callServerEndpoint<_ie1o6zhp.PageEntry>(
    'issues',
    'noteTo',
    {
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
    },
  );

  /// Draft reply on project [projectId]'s issue [number] (S591): asks its
  /// agent for your reply on GitHub, with your [text], which may be blank,
  /// in note [note]'s thread, or, with none, in a new note on the whole
  /// issue. What it drafts is the glance's `reply`, in place of one that
  /// waits, which the ask names: there's never a second. Its [chips] go as
  /// a page's note's do (S757). With the app's [sendId] for it, it's taken
  /// once. Returns its entry. An agent's process is refused.
  /// Taken, it empties the [box] it was written in (S748; `drafts.set`).
  /// One in a new note empties the issue's own box of the draft it [takes], but
  /// where it [keepsDraft], as `pages.note` says.
  _ida.Future<_ie1o6zhp.PageEntry> askDraft(
    int projectId,
    int number,
    String? note,
    String text, {
    List<_ib9qcymk.MessageChip>? chips,
    String? repository,
    String? sendId,
    _isp1h15t.DraftPlace? box,
    bool? keepsDraft,
    int? takes,
  }) => caller.callServerEndpoint<_ie1o6zhp.PageEntry>(
    'issues',
    'askDraft',
    {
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
    },
  );

  /// You've read project [projectId]'s issue [number] up to [upTo], its
  /// post's id or a comment's (S591): its glance's `seenUpTo` moves there,
  /// never back, for every device. An agent's process is refused.
  _ida.Future<void> seen(
    int projectId,
    int number,
    int upTo, {
    String? repository,
  }) => caller.callServerEndpoint<void>(
    'issues',
    'seen',
    {
      'projectId': projectId,
      'number': number,
      'upTo': upTo,
      'repository': repository,
    },
  );

  /// Replaces the words in project [projectId]'s issue [number]'s box with
  /// [text] (S591), as `chats.setDraft` does a chat's: kept for every
  /// device and through a restart, the last write winning, empty text
  /// clearing it. [note] says their side: true for the box's Note, to your
  /// agent, false for its Comment, on GitHub. Its [images], [chips] and
  /// [extra] are as `chat.setDraft` takes them (S748), and [typedAgo],
  /// [typedOver] and [write] too. Returns the draft stored, numbered, which each glance is
  /// told, or the one that stands. An agent's process is refused.
  _ida.Future<_igtg7tjd.ChatDraft> setDraft(
    int projectId,
    int number,
    String text, {
    bool? note,
    String? repository,
    List<_i5ew5i9o.DraftImage>? images,
    List<_ib9qcymk.MessageChip>? chips,
    String? extra,
    Duration? typedAgo,
    int? typedOver,
    _iwav2lzb.DraftWrite? write,
  }) => caller.callServerEndpoint<_igtg7tjd.ChatDraft>(
    'issues',
    'setDraft',
    {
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
    },
  );
}

/// A project's open pull requests, as its PRs view lists them in their
/// Collaborators and Community lanes (S556; github.md, *PR lanes and a
/// project's PRs*), read from GitHub as your gh login; and what you do to one
/// there, by your click alone (S1006; review.md, *A pull request's own actions
/// stand where each shows*). Errors are [AgentException]s.
/// {@category Endpoint}
class EndpointPullRequests extends _isc.EndpointRef {
  EndpointPullRequests(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'pullRequests';

  /// Project [projectId]'s open PRs: a snapshot of the rows the server's
  /// copy holds, kept over a restart, then each row as it changes, comes or
  /// goes, read from GitHub as the view opens and every minute while it's
  /// open, `read` once the first reading ends, and a reach as each read
  /// does: whether it reached GitHub, and when the copy last matched it. A
  /// project with no repository on GitHub, or a GitHub that refused the
  /// first read with no copy yet, is an error on the stream.
  _ida.Stream<_ihf7niqy.PullRequestEvent> watch(int projectId) =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_ihf7niqy.PullRequestEvent>,
        _ihf7niqy.PullRequestEvent
      >(
        'pullRequests',
        'watch',
        {'projectId': projectId},
        {},
      );

  /// Pins project [projectId]'s open PR [number] after those pinned, or
  /// with [pinned] false unpins it, for every device. An agent's process
  /// is refused.
  _ida.Future<void> pin(
    int projectId,
    int number,
    bool pinned,
  ) => caller.callServerEndpoint<void>(
    'pullRequests',
    'pin',
    {
      'projectId': projectId,
      'number': number,
      'pinned': pinned,
    },
  );

  /// Ignores project [projectId]'s open PR [number], or with [ignored] false
  /// brings it back, for every device: its row says so, its pin gone, until
  /// your review is asked for again on GitHub, of you or of a team you're in.
  /// An agent's process is refused.
  _ida.Future<void> ignore(
    int projectId,
    int number,
    bool ignored,
  ) => caller.callServerEndpoint<void>(
    'pullRequests',
    'ignore',
    {
      'projectId': projectId,
      'number': number,
      'ignored': ignored,
    },
  );

  /// Does [act] to the pull request at [on] on GitHub, as you (S1006): its
  /// draft marked ready, or it's turned back into one, it's closed, or opened
  /// again. A close's [word] goes first, as your comment: where GitHub doesn't
  /// take it, nothing is closed. Returns how it stands then, which its review
  /// and its project's list are told too: a closed one leaves the list, and
  /// closes its review as its close on GitHub does; one opened again brings
  /// both back. One that stands so already is done.
  ///
  /// It fails with [AgentException]: `notFound` for no such review or project,
  /// or a pull request GitHub doesn't find; `invalid` for a review of no PR, a
  /// project with no repository there, an [act] GitHub doesn't let you do, or
  /// isn't one of these; `failed` with GitHub's
  /// own words for what it refused, and for one it didn't answer; and
  /// `unavailable` with GitHub off on this server. An agent's process is
  /// refused before GitHub is asked anything.
  _ida.Future<_ia8ok8mc.PullRequestStanding> act(
    _ifea1c7n.PullRequestPlace on,
    _ixju5tl7.PullRequestAct act, {
    String? word,
  }) => caller.callServerEndpoint<_ia8ok8mc.PullRequestStanding>(
    'pullRequests',
    'act',
    {
      'on': on,
      'act': act,
      'word': word,
    },
  );

  /// Asks [people], by their GitHub logins, and [teams], by their slugs, for
  /// their review of the pull request at [on], as you (S1006): someone who
  /// reviewed it already is asked again. Who was asked stays asked. Returns,
  /// tells and fails as [act] does. An agent's process is refused.
  _ida.Future<_ia8ok8mc.PullRequestStanding> ask(
    _ifea1c7n.PullRequestPlace on,
    List<String> people,
    List<String> teams,
  ) => caller.callServerEndpoint<_ia8ok8mc.PullRequestStanding>(
    'pullRequests',
    'ask',
    {
      'on': on,
      'people': people,
      'teams': teams,
    },
  );

  /// Takes back the ask for a review of the pull request at [on] from
  /// [people] and [teams], named as [ask] takes them (S1006). Returns, tells
  /// and fails as [act] does. An agent's process is refused.
  _ida.Future<_ia8ok8mc.PullRequestStanding> takeBack(
    _ifea1c7n.PullRequestPlace on,
    List<String> people,
    List<String> teams,
  ) => caller.callServerEndpoint<_ia8ok8mc.PullRequestStanding>(
    'pullRequests',
    'takeBack',
    {
      'on': on,
      'people': people,
      'teams': teams,
    },
  );

  /// Whose review of the pull request at [on] you can ask for (S1006): with
  /// [find] blank, whom GitHub suggests, by who changed or commented on its
  /// files before; else who its words find among those with access to its
  /// repository, then its organization's teams, 20 of each at most. Its author
  /// is never among them. Read from GitHub as you ask. Fails as [act] does.
  /// An agent's process is refused.
  _ida.Future<List<_ij8jmunr.PullRequestPerson>> people(
    _ifea1c7n.PullRequestPlace on,
    String find,
  ) => caller.callServerEndpoint<List<_ij8jmunr.PullRequestPerson>>(
    'pullRequests',
    'people',
    {
      'on': on,
      'find': find,
    },
  );

  /// Project [projectId]'s Collaborators list (A385's sheet): the list
  /// whole, its members from GitHub and those you added, then again as a
  /// login comes, goes or moves.
  _ida.Stream<_iimy00r3.CollaboratorsEvent> collaborators(int projectId) =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_iimy00r3.CollaboratorsEvent>,
        _iimy00r3.CollaboratorsEvent
      >(
        'pullRequests',
        'collaborators',
        {'projectId': projectId},
        {},
      );

  /// Adds [login] to project [projectId]'s Collaborators list, under Added
  /// by you, for every device. An agent's process is refused.
  _ida.Future<void> addCollaborator(
    int projectId,
    String login,
  ) => caller.callServerEndpoint<void>(
    'pullRequests',
    'addCollaborator',
    {
      'projectId': projectId,
      'login': login,
    },
  );

  /// Takes [login] off project [projectId]'s Collaborators list, a member
  /// from GitHub's or one you added, for every device. An agent's process
  /// is refused.
  _ida.Future<void> removeCollaborator(
    int projectId,
    String login,
  ) => caller.callServerEndpoint<void>(
    'pullRequests',
    'removeCollaborator',
    {
      'projectId': projectId,
      'login': login,
    },
  );
}

/// What you haven't posted on GitHub (S709; github.md, *What you haven't
/// posted*): your reviews and your replies to issues that wait here for
/// Post, as a project's Unposted tab lists them. Nothing here writes to
/// GitHub. Errors are [AgentException]s.
/// {@category Endpoint}
class EndpointUnposted extends _isc.EndpointRef {
  EndpointUnposted(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'unposted';

  /// What waits in project [projectId], of every repository it holds words
  /// for: a snapshot with a row for each PR and each issue that holds
  /// something of yours to post, then each row as it changes, comes or
  /// goes. With no project, every project's. It reads what's kept here, with
  /// no call to GitHub. An unknown project is an error on the stream.
  _ida.Stream<_it8cem5w.UnpostedEvent> watch(int? projectId) =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_it8cem5w.UnpostedEvent>,
        _it8cem5w.UnpostedEvent
      >(
        'unposted',
        'watch',
        {'projectId': projectId},
        {},
      );

  /// Delete: takes away all that's kept here of row [key], for every device:
  /// a review's comments, replies and summary, or a reply, on its card and
  /// in its box. A review begun on GitHub is left as it is, and its row
  /// stays; one with nothing kept here is refused. Returns what [restore]
  /// takes. An agent's process is refused.
  _ida.Future<String> drop(String key) => caller.callServerEndpoint<String>(
    'unposted',
    'drop',
    {'key': key},
  );

  /// Delete, where you wrote it (A670): takes the draft in note [note]'s
  /// thread of PR review [pageId] alone, for every device. Returns what
  /// [restore] takes. One posted or deleted meanwhile is refused. An agent's
  /// process is refused.
  _ida.Future<String> dropDraft(
    int pageId,
    String note,
  ) => caller.callServerEndpoint<String>(
    'unposted',
    'dropDraft',
    {
      'pageId': pageId,
      'note': note,
    },
  );

  /// Delete, on an issue's card (A670): takes your reply to project
  /// [projectId]'s issue [number] alone, the words in its box as they are.
  /// The issue is [repository]'s, or, with none, of the one the project
  /// reads. Returns what [restore] takes. One posted or deleted meanwhile is
  /// refused. An agent's process is refused.
  _ida.Future<String> dropReply(
    int projectId,
    int number, {
    String? repository,
  }) => caller.callServerEndpoint<String>(
    'unposted',
    'dropReply',
    {
      'projectId': projectId,
      'number': number,
      'repository': repository,
    },
  );

  /// Undo of the [drop], [dropDraft] or [dropReply] that returned [dropped]:
  /// each draft back as it stood, its words, its pictures, its author and its
  /// time, whether or not the server started again since (A670). Asked twice,
  /// it brings back one. Where something newer was written meanwhile, that
  /// stays. An agent's process is refused.
  _ida.Future<void> restore(String dropped) => caller.callServerEndpoint<void>(
    'unposted',
    'restore',
    {'dropped': dropped},
  );
}

/// The machine and each vendor's remaining (SPEC §23), for the status bar
/// and the Machine and Providers panels.
/// {@category Endpoint}
class EndpointMachine extends _isc.EndpointRef {
  EndpointMachine(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'machine';

  /// The whole machine now, then at each change: Windows' CPU, RAM and C:,
  /// WSL's use, who holds the memory and the CPU (S143), the machine's
  /// head, and each vendor's windows.
  _ida.Stream<_i29enhan.MachineEvent> watch() =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_i29enhan.MachineEvent>,
        _i29enhan.MachineEvent
      >(
        'machine',
        'watch',
        {},
        {},
      );

  /// Starts hc's core when none answers (S232; startup.md, The server
  /// starts hc's default core), as the foot's "start it" asks, for the
  /// owner alone: hc's own start of its default core, in your login shell
  /// with a clean environment, where your systemd user manager answers. A
  /// core that answers is left as it is. Returns once one answers, as
  /// [watch]'s `coreAnswers` then tells.
  ///
  /// Throws [AgentException] `unauthorized` for an agent's process, and
  /// `unavailable` when no core was started, in its words.
  _ida.Future<void> startCore() => caller.callServerEndpoint<void>(
    'machine',
    'startCore',
    {},
  );

  /// Adds [what] to this machine with its maker's own installer (S580;
  /// startup.md, The first minutes), hc or an agent's own program, by its
  /// name as [watch]'s `missing` names it, or tries again after one failed,
  /// for the owner alone, from the computer's app: as you, in your login
  /// shell, with no sudo, one at a time. Returns as its installer starts;
  /// [watch]'s `adding` tells the rest, and `missing` loses it once it's
  /// found, with no restart.
  ///
  /// Throws [AgentException]: `unauthorized` for an agent's process and a
  /// phone's app; `invalid`, in words, for anything else, one here
  /// already, one with no installer for this system, and while another
  /// add runs.
  _ida.Future<void> add(String what) => caller.callServerEndpoint<void>(
    'machine',
    'add',
    {'what': what},
  );

  /// Starts [agent]'s own sign-in (S580; startup.md, The first minutes:
  /// "you sign in with your own plan"), the login it keeps for itself, by
  /// its program's own login in a terminal no view shows, for the owner
  /// alone, from the computer's app: [way] names its kind of account, one
  /// of [watch]'s `signInWays` for an agent with more than one. Returns
  /// the address of its maker's page, for the app to open in your
  /// browser; null when the agent opened it itself, as Codex does on a
  /// Mac. [watch]'s `signingIn` says it waits, and `signedOut` loses the
  /// agent once its login reads in. Ruddr reads, copies and logs no
  /// credential of it.
  ///
  /// Throws [AgentException]: `unauthorized` for an agent's process and a
  /// phone's app; `invalid`, in words, for an agent Ruddr can't sign in so,
  /// one not here, one signed in already, a way it doesn't take or none
  /// for one with more than one, and while another sign-in waits;
  /// `unavailable` while hc isn't connected, and when no page came, in
  /// words that name the command to run in a terminal of yours.
  _ida.Future<String?> signInAgent(
    _ik4xnqtv.AgentKind agent, {
    String? way,
  }) => caller.callServerEndpoint<String?>(
    'machine',
    'signInAgent',
    {
      'agent': agent,
      'way': way,
    },
  );

  /// Stops the agent's own sign-in under way (S580; [signInAgent]), as its
  /// Cancel does, for the owner alone, from the computer's app: its
  /// terminal stopped, and no file of its left. Nothing when none waits.
  ///
  /// Throws [AgentException] `unauthorized` for an agent's process and a
  /// phone's app.
  _ida.Future<void> cancelAgentSignIn() => caller.callServerEndpoint<void>(
    'machine',
    'cancelAgentSignIn',
    {},
  );

  /// Looks again for the agents' own programs on this machine (S864;
  /// startup.md, The first minutes), as the app asks while its first minutes
  /// stand on an agent, and as New chat opens: one you installed yourself, or
  /// removed, is told at once, in [watch]'s `missing` and in the agents each
  /// list holds. It asks for a few files, and starts none of them. Returns
  /// once it looked.
  _ida.Future<void> lookForAgents() => caller.callServerEndpoint<void>(
    'machine',
    'lookForAgents',
    {},
  );

  /// Asks [agent] again now whether its own login is in (S864), as Try again
  /// does where it didn't say: [watch]'s `signIns` then tells. Returns once
  /// it answered, or couldn't.
  _ida.Future<void> readAgentSignIn(_ik4xnqtv.AgentKind agent) =>
      caller.callServerEndpoint<void>(
        'machine',
        'readAgentSignIn',
        {'agent': agent},
      );

  /// Names this PC [name] as a phone calls it (S448; phone.md, On your own
  /// Wi-Fi), for the owner alone, in the settings file; an empty one goes
  /// back to its own name, its host's. [watch]'s `name` tells it. Returns
  /// its name now.
  ///
  /// Throws [AgentException] `unauthorized` for an agent's process, and
  /// `unavailable` when the settings file can't keep it.
  _ida.Future<String?> rename(String name) =>
      caller.callServerEndpoint<String?>(
        'machine',
        'rename',
        {'name': name},
      );

  /// Picks when this computer is kept awake (S892; machine.md, Awake while
  /// your agents work), for the owner alone, from any app of theirs, kept in
  /// the settings file. Returns once it's kept; [watch]'s `awake` tells it.
  ///
  /// Throws [AgentException] `unauthorized` for an agent's process, `invalid`
  /// for a pick this server doesn't know, and `unavailable` when the settings
  /// file can't keep it.
  _ida.Future<void> setAwakePick(_i0od3208.AwakePick pick) =>
      caller.callServerEndpoint<void>(
        'machine',
        'setAwakePick',
        {'pick': pick},
      );

  /// What the app of a computer that Ruddr's server can't hold awake itself,
  /// as Windows around its WSL, says of its own hold (S892): one at once, as
  /// [watch]'s `awake.wanted` has it, and one at each change, for as long as
  /// the app is there. The end of [says], as the app quits or falls, lets go
  /// for it alone: another one, up already as this one is replaced, holds on
  /// by its own. Gives one true as it hears the first word, and nothing after
  /// it, open for as long as [says] is, so that the app opens it again as its
  /// other streams.
  ///
  /// Throws [AgentException] `unauthorized` for an agent's process and a
  /// phone's app.
  _ida.Stream<bool> awakeHeld(_ida.Stream<_iyzx61f5.AwakeHeld> says) =>
      caller.callStreamingServerEndpoint<_ida.Stream<bool>, bool>(
        'machine',
        'awakeHeld',
        {},
        {'says': says},
      );

  /// Says that this computer goes to sleep now (S892; loading.md, Your
  /// computer asleep), as its system tells its app: each phone hears it, on
  /// [watch] and by a push. Returns once that word is out, within 2 s at
  /// most, what couldn't leave by then left; the computer never waits for a
  /// phone's answer.
  ///
  /// Throws [AgentException] `unauthorized` for an agent's process and a
  /// phone's app.
  _ida.Future<void> goesToSleep() => caller.callServerEndpoint<void>(
    'machine',
    'goesToSleep',
    {},
  );

  /// Says that this computer woke, or didn't sleep after [goesToSleep]
  /// (S892): [watch] goes on with its readings. The server finds it out by
  /// itself too, some seconds later.
  ///
  /// Throws [AgentException] `unauthorized` for an agent's process and a
  /// phone's app.
  _ida.Future<void> wokeUp() => caller.callServerEndpoint<void>(
    'machine',
    'wokeUp',
    {},
  );

  /// Restarts the server from the Mac app's binary, as an app newer than
  /// the server it carries asks once as it starts (S309; AppRestart), for
  /// the owner alone: the server the app carries stops as a planned stop
  /// does, [watch] telling it's restarting, and its LaunchAgent starts it
  /// again from the app's binary. Returns whether it restarts: any other
  /// server, whose binary isn't the app's, keeps running.
  ///
  /// Throws [AgentException] `unauthorized` for an agent's process.
  _ida.Future<bool> restart() => caller.callServerEndpoint<bool>(
    'machine',
    'restart',
    {},
  );

  /// Where the disk goes, by project (S144): the last reading, first, with
  /// a walk at once when there's none or it's over ten minutes old, as
  /// when Disk opens; then each new reading.
  _ida.Stream<_i4my6try.DiskEvent> watchDisk() =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_i4my6try.DiskEvent>,
        _i4my6try.DiskEvent
      >(
        'machine',
        'watchDisk',
        {},
        {},
      );

  /// Measures the disk now, as ↻ asks: the reading comes on [watchDisk].
  _ida.Future<void> measureDisk() => caller.callServerEndpoint<void>(
    'machine',
    'measureDisk',
    {},
  );

  /// Starts the PowerShell loop that reads Windows' figures again once it
  /// stopped (S270; platform.md, Windows with WSL), as the machine bar's
  /// start asks: [watch]'s `windowsStopped` goes, and its figures come with
  /// its lines. One that couldn't run, as with Windows' drive missing when
  /// the server started, is looked for again first (S287); while it still
  /// can't run, `windowsStopped` says why. A loop that runs is left as it
  /// is.
  _ida.Future<void> startLoop() => caller.callServerEndpoint<void>(
    'machine',
    'startLoop',
    {},
  );

  /// Reads each vendor's account now, as Providers opens (S145): what it
  /// reads comes through [watch]. Returns once both are read or failed.
  _ida.Future<void> readProviders() => caller.callServerEndpoint<void>(
    'machine',
    'readProviders',
    {},
  );

  /// Adds Claude's subscription [name] (S203; subscriptions.md, Add a
  /// subscription), of [token], what `claude setup-token` printed as you
  /// signed in as its account, for the owner alone: checked by one turn
  /// of Haiku's under it, kept by the server alone, never sent back, and
  /// given to the chats that run on it as their processes start, on
  /// [plan] (S222). None leaves its plan unset, as an app from before
  /// S222 adds one, and the server asks it once a chat on it reads its
  /// windows. Providers tells it through [watch].
  ///
  /// Returns what it kept, its id, its name and its plan, within 15 s,
  /// less than a call waits (S779): with no answer of Claude's by then,
  /// it's kept unconfirmed, since when in `unconfirmedSince`, and Claude is
  /// asked on. The same call again meanwhile adds nothing more, and is
  /// answered as the first.
  ///
  /// Throws [AgentException] `unauthorized` for an agent's process, and
  /// `invalid` for no name, Main's or one taken, no token, or a token
  /// Claude refused, with its status.
  _ida.Future<_iru4i79k.ProviderSubscription> keepSubscription(
    String name,
    String token, {
    _i3i4jac7.SubscriptionPlan? plan,
  }) => caller.callServerEndpoint<_iru4i79k.ProviderSubscription>(
    'machine',
    'keepSubscription',
    {
      'name': name,
      'token': token,
      'plan': plan,
    },
  );

  /// [keepSubscription], telling nothing of what it kept: kept as the last
  /// release's app calls it, as the wire only grows (startup.md).
  _ida.Future<void> addSubscription(
    String name,
    String token, {
    _i3i4jac7.SubscriptionPlan? plan,
  }) => caller.callServerEndpoint<void>(
    'machine',
    'addSubscription',
    {
      'name': name,
      'token': token,
      'plan': plan,
    },
  );

  /// Signs a new subscription of [agent]'s in from Ruddr (S351;
  /// subscriptions.md, One machine for every agent, and Grok's
  /// subscriptions), for the owner alone: for an agent whose subscriptions
  /// are login files, as Grok's, its login (`grok login --device-auth`)
  /// runs in a terminal of the server's, its variable (`GROK_AUTH_PATH`)
  /// naming a new login file in a folder of its own, readable by you
  /// alone. This streams that terminal as `agents.sizedTerminal` streams a
  /// chat's, sized by [view] and typed into from it: its size, its output,
  /// and its end once its program ends.
  ///
  /// The sign-in ends when its program ends, as once you signed in, or
  /// when the stream is cancelled, as its view closing does: its terminal
  /// is stopped, and the subscription is kept, with its file, once its
  /// program reads the file logged in (`grok whoami`), named by the
  /// account it reads, its email (S411; grok-subs/p2 A). The stream ends
  /// then, done once it's kept, and with [AgentException] `invalid` when
  /// it didn't sign in, or signed in as an account kept already: nothing
  /// is kept, and no file stays.
  ///
  /// Fails before any terminal opens with [AgentException]: `unauthorized`
  /// for an agent's process; `invalid` for an agent Ruddr can't sign in,
  /// or one signing in already; `unavailable` while hc isn't connected.
  _ida.Stream<_i5kpgm5v.TerminalEvent> signInSubscription(
    _ik4xnqtv.AgentKind agent,
    _ida.Stream<_iq66cojg.TerminalView> view,
  ) =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_i5kpgm5v.TerminalEvent>,
        _i5kpgm5v.TerminalEvent
      >(
        'machine',
        'signInSubscription',
        {'agent': agent},
        {'view': view},
      );

  /// Sets Claude's subscription [id]'s plan to [plan] (S222), as its row
  /// changes it, for the owner alone: the server's question of its plan,
  /// if one is open, is withdrawn. Main's plan is its login's, and no row
  /// sets it. Providers tells it through [watch].
  ///
  /// Throws [AgentException] `unauthorized` for an agent's process, and
  /// `notFound` for no such subscription.
  _ida.Future<void> setSubscriptionPlan(
    int id,
    _i3i4jac7.SubscriptionPlan plan,
  ) => caller.callServerEndpoint<void>(
    'machine',
    'setSubscriptionPlan',
    {
      'id': id,
      'plan': plan,
    },
  );

  /// Removes subscription [id] (S203), whichever agent's (S319), for the
  /// owner alone: its credential goes, a token, or a login file, signed
  /// out first (S411), with its folder; its chats launch on Main from
  /// their next launch, and those running keep their process until then.
  ///
  /// One Claude refused after it was added (S779;
  /// ProviderReading.refusedSubscriptions) is gone already, and Providers
  /// stops telling it.
  ///
  /// Throws [AgentException] `unauthorized` for an agent's process, and
  /// `notFound` for no such subscription.
  _ida.Future<void> removeSubscription(int id) =>
      caller.callServerEndpoint<void>(
        'machine',
        'removeSubscription',
        {'id': id},
      );

  /// Reset now (S145, S180; machine.md, Providers): has [agent] use one of
  /// its account's resets, as Codex can (AgentCan.resets), for the owner
  /// alone, then reads the account again, as [watch] then tells.
  ///
  /// Throws [AgentException] `unauthorized` for an agent's process,
  /// `invalid` when the account holds no reset or has no window to reset,
  /// so none was used, or the agent has no resets, and `unavailable` when
  /// its program fails.
  _ida.Future<void> resetUsage(_ik4xnqtv.AgentKind agent) =>
      caller.callServerEndpoint<void>(
        'machine',
        'resetUsage',
        {'agent': agent},
      );
}

/// What the server is, by name, for an app that looks for it on this
/// machine's ports (A121): the server that names itself `ruddr` is Ruddr's,
/// and another one on a port of them is never taken for it. It requires no
/// login (S446): [identify] takes no token and reads nothing, and
/// [savings] takes none from your own account on this machine.
/// {@category Endpoint}
class EndpointRuddr extends _isc.EndpointRef {
  EndpointRuddr(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'ruddr';

  /// The server's name, `ruddr`, as the app's `answersAsRuddr` reads it.
  _ida.Future<String> identify() => caller.callServerEndpoint<String>(
    'ruddr',
    'identify',
    {},
  );

  /// `ruddr savings`: how often you opened where things stand over the
  /// last [days] days, today's included, per day and per chat, the items
  /// each open read, and the context a question to the agent would have
  /// had it read again (S87). Read-only, for you and an agent alike: from
  /// your own account on this machine (HereKey) it takes no token, as from
  /// your terminal; from elsewhere, a paired app's or an agent's (S446).
  ///
  /// Errors are [AgentException]s: `unauthorized` for a call from
  /// elsewhere with neither token, `invalid` for [days] outside 1 to 366,
  /// the year the log keeps.
  _ida.Future<String> savings(int days) => caller.callServerEndpoint<String>(
    'ruddr',
    'savings',
    {'days': days},
  );
}

/// The pages (SPEC §25; decisions.md, A page in the app): the agents' CLI
/// opens and publishes them and answers and resolves your notes, each call
/// carrying the calling agent's token, from its RUDDR_TOKEN, and acting in
/// that chat's project; your notes reach it typed in, as lines of a
/// `<ruddr-watch>` message (S157). The app follows the pages, reads their
/// versions, files and threads, and writes your notes and what you've
/// seen and read. Errors are [AgentException]s; a token of no live chat is
/// `unauthorized`.
/// {@category Endpoint}
class EndpointPages extends _isc.EndpointRef {
  EndpointPages(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'pages';

  /// `ruddr page open`: puts the page at [file], an absolute path in the
  /// caller's folder, on its chat under [topic]. Returns the CLI's line, as
  /// `decisions · page · v1`.
  _ida.Future<String> open(
    String token,
    String file,
    String topic,
  ) => caller.callServerEndpoint<String>(
    'pages',
    'open',
    {
      'token': token,
      'file': file,
      'topic': topic,
    },
  );

  /// `ruddr page new`: writes `<topic>.html` in the caller's folder from
  /// the kit's template, the kit's base baked in ahead of its live link
  /// (S208). Returns the CLI's line: the file's path.
  _ida.Future<String> create(
    String token,
    String topic,
  ) => caller.callServerEndpoint<String>(
    'pages',
    'create',
    {
      'token': token,
      'topic': topic,
    },
  );

  /// `ruddr page shot` (L305): shoots the state at [address],
  /// `#<section>-<state>`, of the caller's project's page on [topic], or of
  /// the [file] it names, an absolute path in its repository: its drawing,
  /// or the element at [on] in its section, alone at the size and theme of
  /// the app's capture at [capture], an absolute path, as its record beside
  /// it says, written as PNG to [out], an absolute path, else beside the
  /// capture. Returns the CLI's line: the shot's path, its state, size and
  /// theme, and where they came from.
  _ida.Future<String> shot(
    String token,
    String address,
    String capture, {
    String? topic,
    String? file,
    String? on,
    String? out,
  }) => caller.callServerEndpoint<String>(
    'pages',
    'shot',
    {
      'token': token,
      'address': address,
      'capture': capture,
      'topic': topic,
      'file': file,
      'on': on,
      'out': out,
    },
  );

  /// The kit a page links live at [kitAddress] (S208), which the app
  /// answers that address with wherever it shows a page. An app that
  /// [hasLetters] of its own for it says so (A633); one from before that
  /// finds them at Google, until 1.1.0 is the oldest app left
  /// ([withGooglesLetters]).
  _ida.Future<String> kit({bool? hasLetters}) =>
      caller.callServerEndpoint<String>(
        'pages',
        'kit',
        {'hasLetters': hasLetters},
      );

  /// `ruddr page publish`: the next version of the caller's page on
  /// [topic], resolving the notes it [answers]. Returns the CLI's line, as
  /// `decisions · v2 · resolved n3 · opened p9`.
  _ida.Future<String> publish(
    String token,
    String topic,
    List<String> answers,
  ) => caller.callServerEndpoint<String>(
    'pages',
    'publish',
    {
      'token': token,
      'topic': topic,
      'answers': answers,
    },
  );

  /// `ruddr page publish --decision` (S181): publishes as [publish] does,
  /// with [decision], its question's Markdown, opened in the same write:
  /// both or neither. The question waits for you, of [several] choices or
  /// one, pinned to the page at [pageAt], on [pageOn] and from [fromNote],
  /// as `decision open`'s are. A call of its own, so a publish with no
  /// question sends what it always has. Returns the CLI's line, as
  /// `decisions · v2 · resolved n3 · opened p9`.
  _ida.Future<String> publishWithDecision(
    String token,
    String topic,
    List<String> answers,
    String decision, {
    bool? several,
    String? pageAt,
    String? pageOn,
    String? fromNote,
  }) => caller.callServerEndpoint<String>(
    'pages',
    'publishWithDecision',
    {
      'token': token,
      'topic': topic,
      'answers': answers,
      'decision': decision,
      'several': several,
      'pageAt': pageAt,
      'pageOn': pageOn,
      'fromNote': fromNote,
    },
  );

  /// `ruddr page drop`: takes the caller's chat's page on [topic], opened
  /// by mistake, off its chat, and withdraws its open questions (S83).
  /// Returns the CLI's line, as `picker-r2 · dropped · withdrew p1 p2`.
  _ida.Future<String> drop(
    String token,
    String topic,
  ) => caller.callServerEndpoint<String>(
    'pages',
    'drop',
    {
      'token': token,
      'topic': topic,
    },
  );

  /// `ruddr note reply`: answers [note], as `decisions/n3`, in its thread
  /// with [markdown]. Returns the reply's id, as `decisions/n4`.
  _ida.Future<String> reply(
    String token,
    String note,
    String markdown,
  ) => caller.callServerEndpoint<String>(
    'pages',
    'reply',
    {
      'token': token,
      'note': note,
      'markdown': markdown,
    },
  );

  /// `ruddr note draft`: drafts your reply for GitHub in [note]'s thread,
  /// as `pr-rocket-sled-7/n3`, with [markdown], on a PR's review (S258),
  /// which only your Post review sends. Returns the draft's full id. On an
  /// issue's note, as `issue-harbor-5/n3`, it's your one reply on the issue
  /// (S591), which only your Post reply sends. Returns the note's full id.
  _ida.Future<String> draft(
    String token,
    String note,
    String markdown,
  ) => caller.callServerEndpoint<String>(
    'pages',
    'draft',
    {
      'token': token,
      'note': note,
      'markdown': markdown,
    },
  );

  /// `ruddr note open`: opens the caller's own note on its review [topic]
  /// (S333), [markdown], on [on]: a file's lines, as
  /// `lib/picker.dart:58-60`, at the commit [at] names, the review's head
  /// with none, or `review` for the review itself. Returns its full id, as
  /// `review-picker/n5`.
  _ida.Future<String> openNote(
    String token,
    String topic,
    String on,
    String markdown, {
    String? at,
  }) => caller.callServerEndpoint<String>(
    'pages',
    'openNote',
    {
      'token': token,
      'topic': topic,
      'on': on,
      'markdown': markdown,
      'at': at,
    },
  );

  /// `ruddr note show`: [note]'s thread, on the caller's page, review or
  /// decision, as `pr-rocket-sled-7/n3` or `shell/p8/n1` (S979): what it's on,
  /// each message with whose it is and when, and its draft for GitHub as it
  /// stands, with the agent's own from before your edit.
  _ida.Future<String> showNote(
    String token,
    String note,
  ) => caller.callServerEndpoint<String>(
    'pages',
    'showNote',
    {
      'token': token,
      'note': note,
    },
  );

  /// `ruddr note ls`: the threads of the caller's page or review on [topic],
  /// a line each (S979): what each is on, whose turn it is and its draft.
  _ida.Future<String> listNotes(
    String token,
    String topic,
  ) => caller.callServerEndpoint<String>(
    'pages',
    'listNotes',
    {
      'token': token,
      'topic': topic,
    },
  );

  /// `ruddr note resolve`: resolves [note], as `decisions/n3`, with no
  /// change. Returns the CLI's line, as `decisions/n3 · resolved`.
  _ida.Future<String> resolve(
    String token,
    String note,
  ) => caller.callServerEndpoint<String>(
    'pages',
    'resolve',
    {
      'token': token,
      'note': note,
    },
  );

  /// Resolves your [note], as `n3`, on page [pageId], from its card's head
  /// in the app (L117): the resolve its agent's [resolve] makes, marked
  /// yours, so that its thread reads resolved until you write in it again.
  /// Returns its entry. An agent's process is refused (§20, Only the app
  /// speaks for you).
  ///
  /// With [sendId], the app's id for it, it's taken once and its entry
  /// carries it (S714): a Resolve of an id taken before closes nothing more
  /// and is answered with that entry, though you wrote in the thread again
  /// since; an app built before S714 calls without.
  _ida.Future<_ie1o6zhp.PageEntry> resolveNote(
    int pageId,
    String note, {
    String? sendId,
  }) => caller.callServerEndpoint<_ie1o6zhp.PageEntry>(
    'pages',
    'resolveNote',
    {
      'pageId': pageId,
      'note': note,
      'sendId': sendId,
    },
  );

  /// Every page's pointer row, then each change. With [holdsNone], as an
  /// app since S567 sends it, a review no chat holds is among them, its
  /// `chatId` 0; an app before it is sent none. With [issues], as an app
  /// since S591 sends it, so are the issues' pages ([PageKind.issue]).
  _ida.Stream<_i74ft74r.PageEvent> watch({
    bool? holdsNone,
    bool? issues,
  }) =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_i74ft74r.PageEvent>,
        _i74ft74r.PageEvent
      >(
        'pages',
        'watch',
        {
          'holdsNone': holdsNone,
          'issues': issues,
        },
        {},
      );

  /// The bytes of image [imageId] of a note on page [pageId] (S567),
  /// wherever they're kept: with the chat that holds it, or the review's
  /// own while no chat does; `notFound` for none.
  _ida.Future<_idt.ByteData> image(
    int pageId,
    String imageId,
  ) => caller.callServerEndpoint<_idt.ByteData>(
    'pages',
    'image',
    {
      'pageId': pageId,
      'imageId': imageId,
    },
  );

  /// Page [pageId], its row's id: a snapshot of version [version], else its
  /// latest, with its files and its thread; then each new entry of the
  /// thread and each version published.
  _ida.Stream<_immulhsm.PageViewEvent> get(
    int pageId,
    int? version,
  ) =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_immulhsm.PageViewEvent>,
        _immulhsm.PageViewEvent
      >(
        'pages',
        'get',
        {
          'pageId': pageId,
          'version': version,
        },
        {},
      );

  /// The bytes of [path], one of the files version [version] of page
  /// [pageId] keeps, its letters as [kit] has them, by whether the app
  /// [hasLetters] of its own (A633).
  _ida.Future<_idt.ByteData> file(
    int pageId,
    int version,
    String path, {
    bool? hasLetters,
  }) => caller.callServerEndpoint<_idt.ByteData>(
    'pages',
    'file',
    {
      'pageId': pageId,
      'version': version,
      'path': path,
      'hasLetters': hasLetters,
    },
  );

  /// The part from byte [first] to byte [last] of the file [file] gives,
  /// or to its end with no [last], or its [last] bytes with no [first]
  /// (L557), for a video a page plays on from where you click: at most
  /// 1 MiB, the rest asked again from there; null for a page drawn as it's
  /// asked for, which comes whole.
  _ida.Future<_iawcasvs.PageFilePart?> filePart(
    int pageId,
    int version,
    String path,
    int? first,
    int? last,
  ) => caller.callServerEndpoint<_iawcasvs.PageFilePart?>(
    'pages',
    'filePart',
    {
      'pageId': pageId,
      'version': version,
      'path': path,
      'first': first,
      'last': last,
    },
  );

  /// Version [version] of page [pageId] pictured in the app's [dark] or
  /// light theme, its top at 1,280 by 800 as WebP (S93): taken as the
  /// version was opened or published, or now for a version from before,
  /// so it may take some seconds; null for one that can't be pictured.
  _ida.Future<_idt.ByteData?> picture(
    int pageId,
    int version,
    bool dark,
  ) => caller.callServerEndpoint<_idt.ByteData?>(
    'pages',
    'picture',
    {
      'pageId': pageId,
      'version': version,
      'dark': dark,
    },
  );

  /// The style your lists of pages take on the [phone] or the desktop
  /// (S93): the one you left them in, a list until you choose another.
  _ida.Future<_i2mgvgpu.PagesStyle> style(bool phone) =>
      caller.callServerEndpoint<_i2mgvgpu.PagesStyle>(
        'pages',
        'style',
        {'phone': phone},
      );

  /// Keeps [style] as the one your lists of pages take on the [phone] or
  /// the desktop (S93), through a restart.
  _ida.Future<void> setStyle(
    bool phone,
    _i2mgvgpu.PagesStyle style,
  ) => caller.callServerEndpoint<void>(
    'pages',
    'setStyle',
    {
      'phone': phone,
      'style': style,
    },
  );

  /// A block of a Markdown page drawn again as the page draws it (S408;
  /// docs.md, Read, Edit, Markdown): [markdown], the page's whole file with
  /// your changes, and of it what your block's lines, [from] to [to], from
  /// 1, became, naming their lines: each block starting among them; a list
  /// among them whole, but for an [item] you edited, a list's item at any
  /// depth (S423), whose list stands as its items, as where a list or an
  /// item starts before them or goes on past them; null for none there.
  /// For a block closed after an edit to stand in its place, as an app from
  /// before A758 asks, 1.0.0 the oldest: one since types in the page itself.
  _ida.Future<String?> block(
    String markdown,
    int from,
    int to,
    bool item,
  ) => caller.callServerEndpoint<String?>(
    'pages',
    'block',
    {
      'markdown': markdown,
      'from': from,
      'to': to,
      'item': item,
    },
  );

  /// Saves your [changes] to page [pageId]'s Markdown file, made on its
  /// version [version], as Save does where you read it (S408): its file
  /// written once as the page's next version, a change whose lines its
  /// agent changed since left out, and its chat's agent told. Returns the
  /// version, and the changes that saved and those that didn't. An agent's
  /// process is refused (§20, Only the app speaks for you).
  _ida.Future<_i7ja8knw.MarkdownSaved> save(
    int pageId,
    int version,
    List<_is8424n4.MarkdownChange> changes,
  ) => caller.callServerEndpoint<_i7ja8knw.MarkdownSaved>(
    'pages',
    'save',
    {
      'pageId': pageId,
      'version': version,
      'changes': changes,
    },
  );

  /// Your note on page [pageId]'s element: the one [path] finds on
  /// [version], the version you saw, showing [element], at the page's
  /// [address] with its state, null for none; your [text], with its
  /// [images], kept with the page's chat's, as a message's are (S84); an
  /// app built before S84 calls without them. Its [chips], the skills and
  /// files you picked in [text], reach the page's agent in its own form
  /// (S230). On the [words] you selected in the element (S409; docs.md, A
  /// note on words), its agent's line quotes them; null for the whole
  /// element, as an app built before S409 calls. Returns its entry. With
  /// [sendId], the app's id for it, it's taken once (S491): a call of an id
  /// taken before writes nothing, and is answered with that one's entry, as
  /// a chat's send is (S301); an app built before S491 calls without. An
  /// agent's process is refused (§20, Only the app speaks for you).
  /// Taken, it empties the [box] it was written in (S748; `drafts.set`).
  /// One on a whole issue empties that issue's own box, but where it
  /// [keepsDraft], as one that waited for the server does (A622): you may have
  /// written there since. An app built before A622 never says so. Else it
  /// [takes] the draft of that number, as the device that sent it knew the box,
  /// and one written since on another stays (S832); from an app before that, the
  /// one that stands. One on a PR's review itself that [takes] a draft is from
  /// the box at the foot of its PR's Conversation, and takes that one (A784).
  _ida.Future<_ie1o6zhp.PageEntry> note(
    int pageId,
    int version,
    String path,
    String element,
    String? address,
    String text, {
    List<_invvmr0o.ChatImage>? images,
    List<_ib9qcymk.MessageChip>? chips,
    _ix4mayzx.QuotedWords? words,
    String? sendId,
    _isp1h15t.DraftPlace? box,
    bool? keepsDraft,
    int? takes,
  }) => caller.callServerEndpoint<_ie1o6zhp.PageEntry>(
    'pages',
    'note',
    {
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
    },
  );

  /// Your [text] in [note]'s thread on page [pageId], with its [images]
  /// (S84), its [chips] (S230) and its [sendId] (S491), as [note] takes
  /// them. Returns its entry. An agent's process is refused (§20, Only the
  /// app speaks for you).
  /// Taken, it empties the [box] it was written in (S748; `drafts.set`).
  _ida.Future<_ie1o6zhp.PageEntry> write(
    int pageId,
    String note,
    String text, {
    List<_invvmr0o.ChatImage>? images,
    List<_ib9qcymk.MessageChip>? chips,
    String? sendId,
    _isp1h15t.DraftPlace? box,
  }) => caller.callServerEndpoint<_ie1o6zhp.PageEntry>(
    'pages',
    'write',
    {
      'pageId': pageId,
      'note': note,
      'text': text,
      'images': images,
      'chips': chips,
      'sendId': sendId,
      'box': box,
    },
  );

  /// Sets how your notes on page [pageId] and its questions reach its
  /// agent (S81): [notes] together keeps them until [sendNotes]; at once
  /// sends what waits. An agent's process is refused (§20, Only the app
  /// speaks for you).
  _ida.Future<void> setNotes(
    int pageId,
    _i8wvsg95.PageNotes notes,
  ) => caller.callServerEndpoint<void>(
    'pages',
    'setNotes',
    {
      'pageId': pageId,
      'notes': notes,
    },
  );

  /// Keeps [line] as what goes after your notes on page [pageId], a review's
  /// or an issue's, as they go to an agent with an ask (A675), in the place of
  /// the server's own: empty, none goes. Every device's row has it
  /// ([Page.notesLine]). An agent's process is refused (§20, Only the app
  /// speaks for you).
  _ida.Future<void> setNotesLine(
    int pageId,
    String line,
  ) => caller.callServerEndpoint<void>(
    'pages',
    'setNotesLine',
    {
      'pageId': pageId,
      'line': line,
    },
  );

  /// Send notes (S81): what waits of your notes on page [pageId] and its
  /// questions reaches its agent, in one `<ruddr-watch>` line. An agent's
  /// process is refused (§20, Only the app speaks for you).
  _ida.Future<void> sendNotes(int pageId) => caller.callServerEndpoint<void>(
    'pages',
    'sendNotes',
    {'pageId': pageId},
  );

  /// Deletes [note], a note or a write of yours on page [pageId], as `n3`,
  /// while it waits to be sent (S81); a note's writes go with it. An
  /// agent's process is refused (§20, Only the app speaks for you).
  _ida.Future<void> delete(
    int pageId,
    String note,
  ) => caller.callServerEndpoint<void>(
    'pages',
    'delete',
    {
      'pageId': pageId,
      'note': note,
    },
  );

  /// Edits [note], a note or a write of yours on page [pageId], as `n3`,
  /// while it waits to be sent (S136): its words [text], its [images] and
  /// the skills and files you picked in it, its [chips] (S230), in place of
  /// the ones it had. Returns the edit's entry. With [sendId], the app's id
  /// for it, it's taken once (S497): a call of an id taken before changes
  /// nothing, and is answered with the edit that one made, as
  /// [this.note]'s is (S491); an app built before S497 calls without. An
  /// agent's process is refused (§20, Only the app speaks for you).
  /// Taken, it empties the [box] it was written in (S748; `drafts.set`).
  _ida.Future<_ie1o6zhp.PageEntry> edit(
    int pageId,
    String note,
    String text, {
    List<_invvmr0o.ChatImage>? images,
    List<_ib9qcymk.MessageChip>? chips,
    String? sendId,
    _isp1h15t.DraftPlace? box,
  }) => caller.callServerEndpoint<_ie1o6zhp.PageEntry>(
    'pages',
    'edit',
    {
      'pageId': pageId,
      'note': note,
      'text': text,
      'images': images,
      'chips': chips,
      'sendId': sendId,
      'box': box,
    },
  );

  /// Clears page [pageId]'s mark for a reply you haven't seen, and with
  /// [version], the version you looked at, keeps the newest you have, never
  /// moved back. With [upTo], the number of the latest entry of its threads
  /// the app had drawn, as 5 for `n5`, 0 for none, its agent's word that came
  /// since keeps the mark (S830).
  _ida.Future<void> seen(
    int pageId, {
    int? version,
    int? upTo,
  }) => caller.callServerEndpoint<void>(
    'pages',
    'seen',
    {
      'pageId': pageId,
      'version': version,
      'upTo': upTo,
    },
  );

  /// Reads the replies in [note]'s thread on page [pageId], as `n3`, once
  /// its card shows whole, for every device; the page's own mark stays for
  /// [seen]. With [upTo], the number of the latest reply it had drawn, as 5
  /// for `n5`, one that came since is unread still (S830).
  _ida.Future<void> read(
    int pageId,
    String note, {
    int? upTo,
  }) => caller.callServerEndpoint<void>(
    'pages',
    'read',
    {
      'pageId': pageId,
      'note': note,
      'upTo': upTo,
    },
  );
}

/// Pairing the apps that answer as you (S269; platform.md, *Answering as
/// you*): each gets its own token here, which every call to the server
/// carries (S446). Its watch and a claim with a code take none, and from your
/// own account on this machine alone ([HereKey]) the open claim, a claim in
/// another's place and a reset take none either. Errors are [AgentException]s.
/// {@category Endpoint}
class EndpointPairing extends _isc.EndpointRef {
  EndpointPairing(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'pairing';

  /// Pairs the app on [platform] that calls: with [code], one a paired app
  /// made, as Pair a phone's QR carries; with none, the first on this
  /// machine to claim while no app holds the open claim. Returns its token,
  /// this once, for it to keep in its own keychain and send with each call.
  /// One through the Wi-Fi listener is limited (S448; Pairing.claim), and
  /// is never the open claim, which the listener refuses.
  ///
  /// Anywhere's keys go both ways with it (S477; anywhere.md, How the two
  /// meet): a phone names [endpointId], its own EndpointId, which its
  /// pairing keeps, and its [model] (S574), as it's listed by on your
  /// desktop; a desktop names neither. The answer names the server's
  /// EndpointId, which a phone checks against its QR's; none where the
  /// server holds no key. With them, where Anywhere's endpoint stands as
  /// the claim is made (S610; Pairing.anywhereAt): its home relay and its
  /// direct addresses, which a phone dials first from another network; none
  /// while it isn't bound.
  ///
  /// The app names a [secret] of its own, one for each claim, which it sends
  /// again each time it asks that claim again (A537): asked again before any
  /// call came with the token, its answer lost on the way, it's given a token
  /// again, the code it named spent or not.
  ///
  /// Throws [AgentException] `unauthorized` for a claim with no code from
  /// elsewhere, the tailnet's included, or from another account of this
  /// computer.
  _ida.Future<_iblvfvhk.PairingToken> claimWithKeys(
    _iqu4gab7.DevicePlatform platform,
    String? code, {
    String? endpointId,
    String? model,
    String? secret,
  }) => caller.callServerEndpoint<_iblvfvhk.PairingToken>(
    'pairing',
    'claimWithKeys',
    {
      'platform': platform,
      'code': code,
      'endpointId': endpointId,
      'model': model,
      'secret': secret,
    },
  );

  /// Pairs the desktop app on [platform] that calls in the place of the one
  /// that holds the open claim (A537; platform.md, *Answering as you*), as
  /// your click on Pair this app asks: the pairing from before ends, its app
  /// told so first, and every other app stays paired, your phones among
  /// them. Its [secret] is a claim's, as [claimWithKeys] takes one, by which
  /// an answer that's lost is asked for again. Returns its token, as
  /// [claimWithKeys] does.
  ///
  /// Throws [AgentException] `unauthorized` for one from elsewhere, the
  /// tailnet's included, or from another account of this computer, and for an
  /// app that isn't a desktop's.
  _ida.Future<_iblvfvhk.PairingToken> claimInstead(
    _iqu4gab7.DevicePlatform platform, {
    String? secret,
  }) => caller.callServerEndpoint<_iblvfvhk.PairingToken>(
    'pairing',
    'claimInstead',
    {
      'platform': platform,
      'secret': secret,
    },
  );

  /// A paired app's Pair a phone panel, while it's open (S448; phone.md,
  /// On your own Wi-Fi): a code that pairs one device within 5 minutes, as
  /// `8Q3-M7T`, with what its QR carries besides the addresses: when the
  /// code ends, the Wi-Fi listener's port and key, the machine's name, and
  /// the server's EndpointId (S477); then one in place of each that ends;
  /// once a phone claims the one shown,
  /// `paired` with what it runs on, and the stream ends. Cancelling it
  /// ends the code shown at once, and so does the end of the app's own
  /// pairing. Yours alone.
  ///
  /// Throws [AgentException] `unauthorized` for a call that carries no
  /// paired app's token.
  _ida.Stream<_idxo8lgz.PhonePairingEvent> pairPhone() =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_idxo8lgz.PhonePairingEvent>,
        _idxo8lgz.PhonePairingEvent
      >(
        'pairing',
        'pairPhone',
        {},
        {},
      );

  /// Clears every pairing (`ruddr pairing reset`, in your own terminal):
  /// each app paired is refused in your voice, its streams closed, until it
  /// pairs again; the open claim is free, so your app claims it at once,
  /// and your phone pairs again by Pair a phone's QR. Prints the line the
  /// command prints.
  ///
  /// Throws [AgentException] `unauthorized` for one from elsewhere, the
  /// tailnet's included, or from another account of this computer, that
  /// carries no paired app's token.
  _ida.Future<String> reset() => caller.callServerEndpoint<String>(
    'pairing',
    'reset',
    {},
  );

  /// Every phone paired (S574; phone.md, On your own Wi-Fi), for Pair a
  /// phone's panel on your desktop: with its model and whether it's here
  /// now, or when it last was, then again as that changes, until the app
  /// itself is unpaired, as by a reset.
  ///
  /// Throws [AgentException] `unauthorized` for any but your desktop's app,
  /// a paired phone's among them.
  _ida.Stream<_iy0s4goz.PairedPhonesEvent> phones() =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_iy0s4goz.PairedPhonesEvent>,
        _iy0s4goz.PairedPhonesEvent
      >(
        'pairing',
        'phones',
        {},
        {},
      );

  /// Unpairs the phone [phones] lists as [phone] (S574; unpair/p1 B): it's
  /// refused in your voice, its streams closed, until it pairs again; every
  /// other app stays paired. One gone already changes nothing.
  ///
  /// Throws [AgentException] `unauthorized` for any but your desktop's app,
  /// a paired phone's among them.
  _ida.Future<void> unpair(int phone) => caller.callServerEndpoint<void>(
    'pairing',
    'unpair',
    {'phone': phone},
  );

  /// Unpairs the app that calls, itself alone (S574), as a phone's Unpair…
  /// does: as [unpair] does a phone.
  ///
  /// Throws [AgentException] `unauthorized` for a call that carries no
  /// paired app's token.
  _ida.Future<void> leave() => caller.callServerEndpoint<void>(
    'pairing',
    'leave',
    {},
  );

  /// Where the calling app stands with the pairing, then again each time
  /// that changes: a phone names [pushTarget], its FCM token, and its
  /// [model] (S574). A paired app is here now while it holds this open.
  ///
  /// With [byKey], it claims by the key of its server's account (S956). One
  /// that doesn't, as from before the key, is never told that the open claim
  /// is free where the claim asks for the key: it would ask for it again and
  /// again. It's told that it can be paired by your click instead, whose
  /// refusal tells you to update it.
  _ida.Stream<_iqrc1nbe.PairingState> watch(
    String? pushTarget, {
    String? model,
    bool? byKey,
  }) =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_iqrc1nbe.PairingState>,
        _iqrc1nbe.PairingState
      >(
        'pairing',
        'watch',
        {
          'pushTarget': pushTarget,
          'model': model,
          'byKey': byKey,
        },
        {},
      );
}

/// Your notes on a project (SPEC §19; shell.md, Notes stay plain): a title
/// and some text; and the flags its agents left, each a note naming its
/// chat (S150; flags.md). Errors are [AgentException]s.
/// {@category Endpoint}
class EndpointNotes extends _isc.EndpointRef {
  EndpointNotes(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'notes';

  /// Project [projectId]'s notes, the last updated first.
  _ida.Future<List<_i0459iad.NoteView>> list(int projectId) =>
      caller.callServerEndpoint<List<_i0459iad.NoteView>>(
        'notes',
        'list',
        {'projectId': projectId},
      );

  /// Saves [note] whole, new or over the one with its id, a UUID v4 the app
  /// made, for an app before A608; the last save wins. An app since says only
  /// what changed ([setTitle], [setWords], [addPicture], [takePicture]). A
  /// note deleted since is refused as `gone`. Its
  /// new [images] go with it (L114), one for each empty id it names, as a
  /// message's do (S72); an app built before L114 calls without them. The
  /// skills and files you picked in it are kept as [NoteView.chips], which
  /// the message it's sent to an agent in takes (S757).
  /// Saved, it empties the [box] it was written in (S748; `drafts.set`).
  _ida.Future<_i0459iad.NoteView> save(
    _i0459iad.NoteView note, {
    List<_invvmr0o.ChatImage>? images,
    _isp1h15t.DraftPlace? box,
  }) => caller.callServerEndpoint<_i0459iad.NoteView>(
    'notes',
    'save',
    {
      'note': note,
      'images': images,
      'box': box,
    },
  );

  /// Writes note [id]'s [title], and nothing else of it (A608); saved, it
  /// empties the [box] it was written in, as [save] does. A note that isn't
  /// there yet, whose id is a UUID v4 the app made, starts in project
  /// [projectId], which is read for that alone. What a device held while it
  /// couldn't reach the server says how long ago you typed it, [typedAgo], and
  /// over which revision of the note ([NoteView.rev]), [typedOver]: one typed
  /// after it on another device stays (A589). [write] says which of the
  /// device's own writes it is, as `drafts.set` takes it. Returns the note as it
  /// stands; a
  /// note deleted since is refused as `gone`.
  _ida.Future<_i0459iad.NoteView> setTitle(
    String id,
    int projectId,
    String title, {
    _isp1h15t.DraftPlace? box,
    Duration? typedAgo,
    int? typedOver,
    _iwav2lzb.DraftWrite? write,
  }) => caller.callServerEndpoint<_i0459iad.NoteView>(
    'notes',
    'setTitle',
    {
      'id': id,
      'projectId': projectId,
      'title': title,
      'box': box,
      'typedAgo': typedAgo,
      'typedOver': typedOver,
      'write': write,
    },
  );

  /// Writes note [id]'s [words], with none of its pictures' tokens in them, and
  /// the [chips] picked there, where they stand in them, as [setTitle] writes
  /// its title (A608). [places] says where the app shows each of the note's
  /// pictures in them: one it doesn't name stands where it did while the words
  /// before it are the same, else after them all, and one named that the note
  /// no longer has stays out of it.
  _ida.Future<_i0459iad.NoteView> setWords(
    String id,
    int projectId,
    String words, {
    List<_iz38zo9x.NotePlace>? places,
    List<_ib9qcymk.MessageChip>? chips,
    _isp1h15t.DraftPlace? box,
    Duration? typedAgo,
    int? typedOver,
    _iwav2lzb.DraftWrite? write,
  }) => caller.callServerEndpoint<_i0459iad.NoteView>(
    'notes',
    'setWords',
    {
      'id': id,
      'projectId': projectId,
      'words': words,
      'places': places,
      'chips': chips,
      'box': box,
      'typedAgo': typedAgo,
      'typedOver': typedOver,
      'write': write,
    },
  );

  /// Puts [image], as a message carries one, in note [id] (A608), [after] the
  /// words that stood before it in its box, or after them all once they
  /// changed; it touches no word. [placement] is the app's id for it: a
  /// picture that's there already, as one that goes again, changes nothing.
  /// A note that isn't there yet starts with it in project [projectId].
  /// Returns the note as it stands; a note deleted since is refused as `gone`.
  _ida.Future<_i0459iad.NoteView> addPicture(
    String id,
    int projectId,
    String placement,
    _invvmr0o.ChatImage image, {
    required String after,
    _isp1h15t.DraftPlace? box,
  }) => caller.callServerEndpoint<_i0459iad.NoteView>(
    'notes',
    'addPicture',
    {
      'id': id,
      'projectId': projectId,
      'placement': placement,
      'image': image,
      'after': after,
      'box': box,
    },
  );

  /// Takes the picture [placement] out of note [id] ([NoteView.placements];
  /// A608); nothing for one that isn't there. Returns the note as it stands; a
  /// note deleted since is refused as `gone`.
  _ida.Future<_i0459iad.NoteView> takePicture(
    String id,
    String placement,
  ) => caller.callServerEndpoint<_i0459iad.NoteView>(
    'notes',
    'takePicture',
    {
      'id': id,
      'placement': placement,
    },
  );

  /// Deletes note [id]; its id is never used again. A flag's goes out of
  /// its chat's state too (S150).
  _ida.Future<void> delete(String id) => caller.callServerEndpoint<void>(
    'notes',
    'delete',
    {'id': id},
  );

  /// Moves note [id] to project [projectId] (S501), as it stands: its id,
  /// title, words, pictures, author and time kept. `projects.watch` tells
  /// both projects, with their notes' counts and when that was
  /// (`notesMovedAt`), as it tells a note's own project of each change of it.
  /// A move to the project it's in already answers with the note, so a move
  /// sent again moves it once.
  /// `notFound` for no such note or project; `gone` for a note deleted.
  _ida.Future<_i0459iad.NoteView> move(
    String id,
    int projectId,
  ) => caller.callServerEndpoint<_i0459iad.NoteView>(
    'notes',
    'move',
    {
      'id': id,
      'projectId': projectId,
    },
  );

  /// Post as an issue (S150; github.md, What Post sends): posts [title] and
  /// [body] as a new issue of note [noteId]'s project's repository on
  /// GitHub, as your gh login, then deletes the note, a flag's out of its
  /// chat's state too; one with a picture stays instead, the issue's page
  /// after its words, as GitHub takes none (A618), and so does one the app
  /// says [holdsPictures] that aren't here yet. Returns the issue's number
  /// and page, and whether its note stays. A project with
  /// no repository on GitHub is refused as `invalid`, and GitHub's refusal
  /// is `failed`, the note kept. With [sendId], the app's id for it, it's
  /// posted once (S714): a call of an id that made its issue is answered
  /// with that one, its note gone, and posts nothing; an app built before
  /// S714 calls without. An agent's process is refused (§20, Only the app
  /// speaks for you).
  _ida.Future<_i85zhc66.PostedIssue> postIssue(
    String noteId,
    String title,
    String body, {
    String? sendId,
    bool? holdsPictures,
  }) => caller.callServerEndpoint<_i85zhc66.PostedIssue>(
    'notes',
    'postIssue',
    {
      'noteId': noteId,
      'title': title,
      'body': body,
      'sendId': sendId,
      'holdsPictures': holdsPictures,
    },
  );

  /// The bytes of note [noteId]'s image [imageId], as its `images` names
  /// it (L114): from the note's own folder, since a note has no chat for
  /// `chat.image` to read it from; `notFound` for one that isn't there.
  _ida.Future<_idt.ByteData> image(
    String noteId,
    String imageId,
  ) => caller.callServerEndpoint<_idt.ByteData>(
    'notes',
    'image',
    {
      'noteId': noteId,
      'imageId': imageId,
    },
  );
}

/// The projects (SPEC §19): the rail's Projects view lists them, and New
/// project makes one with its name and its colour (S106; agents.md, A
/// project of your own). Errors are [AgentException]s.
/// {@category Endpoint}
class EndpointProjects extends _isc.EndpointRef {
  EndpointProjects(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'projects';

  /// Every project, in the order they were made, each with its notes'
  /// count.
  _ida.Future<List<_ijf67sg8.ProjectView>> list() =>
      caller.callServerEndpoint<List<_ijf67sg8.ProjectView>>(
        'projects',
        'list',
        {},
      );

  /// Project [projectId]'s artifacts (S113; pages/p2 A): every one its chats'
  /// records tell, as each chat's Pages lists them, each naming its chat, the
  /// newest first, for the project's Pages and for the fold of the project's
  /// others under a chat's Pages. None for a project with no chat. At once,
  /// from what the server keeps, then each chat's as they change (S171): as
  /// its record tells a new one or another version, as it joins the project or
  /// leaves it, and as it's deleted. Nothing for a line that tells none. With
  /// [cards], its pages and their questions come as its Pages reads them
  /// (S1007), then what moved of each, as `chats.watchModels`' do (S527); an
  /// app from before names none.
  _ida.Stream<_inw4y115.ArtifactsEvent> watchArtifacts(
    int projectId, {
    bool? cards,
  }) =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_inw4y115.ArtifactsEvent>,
        _inw4y115.ArtifactsEvent
      >(
        'projects',
        'watchArtifacts',
        {
          'projectId': projectId,
          'cards': cards,
        },
        {},
      );

  /// [words] as GitHub gets them in a post for project [projectId] (L645),
  /// for the box that writes them and for what shows them before Post: each
  /// file picked in them, `#` and its whole path, as code by its path from
  /// its project's top, another project's after that project's name, and
  /// one in no project by its own name alone; each chat mentioned in them,
  /// `@` and its number, by its name alone; anything else as it is.
  _ida.Future<String> gitHubWords(
    int projectId,
    String words,
  ) => caller.callServerEndpoint<String>(
    'projects',
    'gitHubWords',
    {
      'projectId': projectId,
      'words': words,
    },
  );

  /// Your home folder on the server's computer, in each way its paths are
  /// written there (L649): `/home/you`, or `/Users/you` on a Mac, and under
  /// WSL Windows' `C:\Users\you` and `/mnt/c/Users/you` too.
  _ida.Future<List<String>> homeFolders() =>
      caller.callServerEndpoint<List<String>>(
        'projects',
        'homeFolders',
        {},
      );

  /// Project [projectId]'s numbers, as its views show them in the rail
  /// (S621): how many of its pages, of its decisions and of its work's rows
  /// wait on you, and whether one of its terminals printed, at once, then
  /// again each time one changes, with none of the lists they count.
  _ida.Stream<_ikwsxkc8.ProjectNumbersEvent> watchNumbers(int projectId) =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_ikwsxkc8.ProjectNumbersEvent>,
        _ikwsxkc8.ProjectNumbersEvent
      >(
        'projects',
        'watchNumbers',
        {'projectId': projectId},
        {},
      );

  /// Every project, in the order they were made, then each one made and
  /// each colour picked, on every device at once (S106).
  _ida.Stream<_iwurw57w.ProjectEvent> watch() =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_iwurw57w.ProjectEvent>,
        _iwurw57w.ProjectEvent
      >(
        'projects',
        'watch',
        {},
        {},
      );

  /// New project: the project of [folder], absolute or under `~`, before
  /// any agent runs there, named [name], its folder's when blank, in
  /// [color], `#rrggbb`, or none. A folder a project holds already, or a
  /// worktree or a clone of its repository, answers that project as it
  /// is. A folder that isn't there is made first with [makeFolder], as you
  /// confirmed it (L243), and refused without it, as an app from before
  /// sends none. An agent's process is refused (§20, Only the app speaks
  /// for you).
  _ida.Future<_ijf67sg8.ProjectView> make(
    String folder,
    String name, {
    String? color,
    bool? makeFolder,
  }) => caller.callServerEndpoint<_ijf67sg8.ProjectView>(
    'projects',
    'make',
    {
      'folder': folder,
      'name': name,
      'color': color,
      'makeFolder': makeFolder,
    },
  );

  /// Gives project [projectId] [color], `#rrggbb`, every avatar of its
  /// agents redrawn in it, and answers it as it is now. An agent's process
  /// is refused (§20, Only the app speaks for you).
  _ida.Future<_ijf67sg8.ProjectView> setColor(
    int projectId,
    String color,
  ) => caller.callServerEndpoint<_ijf67sg8.ProjectView>(
    'projects',
    'setColor',
    {
      'projectId': projectId,
      'color': color,
    },
  );

  /// Project [projectId]'s two repositories as its door opens (S673;
  /// github.md, Which repository a project reads): its [GitHubFork]'s
  /// source, then its fork, each with how many PRs it has open, read from
  /// GitHub now. None for a project with no [GitHubFork]. A count GitHub
  /// can't give now is null, and the door still opens.
  _ida.Future<List<_ijg61yu9.RepositoryPulls>> openPulls(int projectId) =>
      caller.callServerEndpoint<List<_ijg61yu9.RepositoryPulls>>(
        'projects',
        'openPulls',
        {'projectId': projectId},
      );

  /// Reads [repository], `owner/name`, for project [projectId] from now
  /// on, one of its [GitHubFork]'s two (S673: a click on the other one):
  /// kept with the project on every device, over the rule, until you pick
  /// again or its folder loses that remote. Answers the project as it is
  /// now, and [watch] tells it on every device, as its PRs' watches move to
  /// it. A repository that isn't one of the two is refused, and so is an
  /// agent's process (§20, Only the app speaks for you).
  _ida.Future<_ijf67sg8.ProjectView> pickGitHub(
    int projectId,
    String repository,
  ) => caller.callServerEndpoint<_ijf67sg8.ProjectView>(
    'projects',
    'pickGitHub',
    {
      'projectId': projectId,
      'repository': repository,
    },
  );

  /// Renames project [projectId] to [name], its folder's new name in the
  /// same parent, its agents pausing while it moves and resuming there as
  /// they ran (S129; agents.md, Rename), and answers it as the rename
  /// ends; [watch] tells its `renaming` meanwhile. A name that isn't a
  /// folder's, or is taken, is refused before anything moves, and a step
  /// that fails takes back what moved. An agent's process is refused (§20,
  /// Only the app speaks for you).
  _ida.Future<_ijf67sg8.ProjectView> rename(
    int projectId,
    String name,
  ) => caller.callServerEndpoint<_ijf67sg8.ProjectView>(
    'projects',
    'rename',
    {
      'projectId': projectId,
      'name': name,
    },
  );

  /// Archives project [projectId] with its chats (S837; agents.md, A project
  /// you're done with): each as its own Archive does, its agent pausing at its
  /// turn's end. [watch] tells it with its `archivedAt`. One archived already
  /// stays so. Refused while a chat of it is on its way, or it's being
  /// renamed. An agent's process is refused (§20, Only the app speaks for
  /// you).
  _ida.Future<void> archive(int projectId) => caller.callServerEndpoint<void>(
    'projects',
    'archive',
    {'projectId': projectId},
  );

  /// Reopens project [projectId] (S837), with the chats its [archive] put
  /// away, each as its own Reopen has it; one archived before it stays so.
  /// Answers once they're back. An agent's process is refused, as by
  /// [archive].
  _ida.Future<void> reopen(int projectId) => caller.callServerEndpoint<void>(
    'projects',
    'reopen',
    {'projectId': projectId},
  );

  /// What goes with project [projectId] as it's deleted (S837), for its
  /// question: its chats, their members aside, decisions, pages and notes,
  /// counted.
  _ida.Future<_iwoa0we3.ProjectDeletion> deletion(int projectId) =>
      caller.callServerEndpoint<_iwoa0we3.ProjectDeletion>(
        'projects',
        'deletion',
        {'projectId': projectId},
      );

  /// Deletes project [projectId] (S837; agents.md, A project you're done
  /// with): Ruddr forgets it, with its chats, one at work stopped first, its
  /// decisions, pages, reviews, notes and drafts. No file of yours is
  /// touched, nor any agent's session. [watch] tells those left as a snapshot
  /// at once; this answers once all of it is gone. Refused, with nothing gone,
  /// as [archive] is, and so is an agent's process.
  _ida.Future<void> delete(int projectId) => caller.callServerEndpoint<void>(
    'projects',
    'delete',
    {'projectId': projectId},
  );

  /// How [folder], absolute or under `~`, fits project [projectId], its own
  /// gone (S837), as you type it or pick one: whether it's there, whether
  /// Ruddr knows it to be the same repository, what it asks you once where it
  /// isn't, and in words why it can't take it, as for another project's folder.
  _ida.Future<_i8d8879c.ProjectFit> folderFits(
    int projectId,
    String folder,
  ) => caller.callServerEndpoint<_i8d8879c.ProjectFit>(
    'projects',
    'folderFits',
    {
      'projectId': projectId,
      'folder': folder,
    },
  );

  /// Points project [projectId], whose folder you moved, at [folder], where it
  /// is now (S837), with your [yes], the [ProjectFit.holds] of what [folderFits]
  /// asked, where it did, its agents pausing and resuming there, and answers it as
  /// it ends, which [watch] tells too: not as `renaming` meanwhile, as nothing
  /// is renamed. Refused as by [folderFits], and a step that fails takes back
  /// what moved. An agent's process is refused (§20, Only the app speaks for
  /// you).
  _ida.Future<_ijf67sg8.ProjectView> pointAt(
    int projectId,
    String folder, {
    String? yes,
  }) => caller.callServerEndpoint<_ijf67sg8.ProjectView>(
    'projects',
    'pointAt',
    {
      'projectId': projectId,
      'folder': folder,
      'yes': yes,
    },
  );

  /// `ruddr project archive <project>` (S837): archives [project], by its name
  /// or its folder, as [archive] does. Returns the CLI's line, as
  /// `project 3 · archived`.
  _ida.Future<String> archiveByAgent(
    String token,
    String project,
  ) => caller.callServerEndpoint<String>(
    'projects',
    'archiveByAgent',
    {
      'token': token,
      'project': project,
    },
  );

  /// `ruddr project reopen <project>` (S837): reopens [project], as [reopen]
  /// does. Returns the CLI's line, as `project 3 · reopened`.
  _ida.Future<String> reopenByAgent(
    String token,
    String project,
  ) => caller.callServerEndpoint<String>(
    'projects',
    'reopenByAgent',
    {
      'token': token,
      'project': project,
    },
  );

  /// `ruddr project delete <project>` (S837): deletes [project], as [delete]
  /// does, but never the caller's own. Returns the CLI's line, as
  /// `project 3 · deleted`.
  _ida.Future<String> deleteByAgent(
    String token,
    String project,
  ) => caller.callServerEndpoint<String>(
    'projects',
    'deleteByAgent',
    {
      'token': token,
      'project': project,
    },
  );

  /// New project's folders: the repositories on this machine with no
  /// project yet, as Bring in finds them, each by its name and its folder.
  _ida.Future<List<_izorrmay.ProjectFolder>> folders() =>
      caller.callServerEndpoint<List<_izorrmay.ProjectFolder>>(
        'projects',
        'folders',
        {},
      );

  /// `ruddr project new <folder>`, your housekeeping on your ask (S358;
  /// SPEC §20): the project of [folder], named [name], its folder's when
  /// blank, as [make] makes it, a folder that isn't there refused. Returns
  /// the CLI's line, as `project 3 · made`.
  _ida.Future<String> makeByAgent(
    String token,
    String folder,
    String name,
  ) => caller.callServerEndpoint<String>(
    'projects',
    'makeByAgent',
    {
      'token': token,
      'folder': folder,
      'name': name,
    },
  );

  /// `ruddr project rename <project>` (S358): renames [project], by its
  /// name or its folder, to [name], as [rename] does, answering once the
  /// rename is under way. Returns the CLI's line, as
  /// `project 3 · renaming`.
  _ida.Future<String> renameByAgent(
    String token,
    String project,
    String name,
  ) => caller.callServerEndpoint<String>(
    'projects',
    'renameByAgent',
    {
      'token': token,
      'project': project,
      'name': name,
    },
  );

  /// `ruddr project colour <project> <colour>` (S358): gives [project]
  /// [colour], `#rrggbb`, as [setColor] does. Returns the CLI's line, as
  /// `project 3 · recoloured`.
  _ida.Future<String> colourByAgent(
    String token,
    String project,
    String colour,
  ) => caller.callServerEndpoint<String>(
    'projects',
    'colourByAgent',
    {
      'token': token,
      'project': project,
      'colour': colour,
    },
  );

  /// `ruddr project note <project>` (S358): a new note of yours on
  /// [project] from [markdown], its first line with words its title.
  /// Returns the CLI's line, as `project 3 · note written`.
  _ida.Future<String> noteByAgent(
    String token,
    String project,
    String markdown,
  ) => caller.callServerEndpoint<String>(
    'projects',
    'noteByAgent',
    {
      'token': token,
      'project': project,
      'markdown': markdown,
    },
  );

  /// The folder you typed or pasted, [typed], as this machine names it
  /// (L697): one as Windows names it, as the server reaches it in WSL; any
  /// other, and one it can't turn, as typed.
  _ida.Future<String> folderHere(String typed) =>
      caller.callServerEndpoint<String>(
        'projects',
        'folderHere',
        {'typed': typed},
      );

  /// Another folder…'s completion: the folders under what you've typed,
  /// absolute or under `~`, at most a few dozen, hidden ones only once
  /// their dot is typed.
  _ida.Future<List<String>> complete(String typed) =>
      caller.callServerEndpoint<List<String>>(
        'projects',
        'complete',
        {'typed': typed},
      );
}

/// The reviews (S115; SPEC §27; review.md, Built in Ruddr): each a page of
/// its chat, of the review kind, its notes the page's (`pages.note`,
/// `write`, `setNotes`, `sendNotes`, `resolveNote`), answered with `ruddr
/// note reply`. The app opens one for a chat's branch, follows it, marks its
/// changes and says Seen; an agent opens one with `ruddr review open`,
/// its call carrying its token. Errors are [AgentException]s; a token of no
/// live chat is `unauthorized`.
/// {@category Endpoint}
class EndpointReviews extends _isc.EndpointRef {
  EndpointReviews(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'reviews';

  /// Opens the review of chat [chatId]'s work on it (S130), as its row in
  /// Code and its team's cards do: every folder holding changes of its own,
  /// or the one open, brought back. Returns its page. An
  /// agent's process is refused (§20, Only the app speaks for you).
  _ida.Future<_i2vynv2w.Page> open(int chatId) =>
      caller.callServerEndpoint<_i2vynv2w.Page>(
        'reviews',
        'open',
        {'chatId': chatId},
      );

  /// Reopen, on a closed review (S334; A218): review [pageId] open again,
  /// a PR's, a branch's or a local one's, as its agent's `ruddr review
  /// open` brings it back, on the chat that holds it; an open one stays as
  /// it is. Returns its page. A page that's no review is `notFound`; one
  /// no chat holds (S567) is `invalid`, as its PR's row opens it
  /// ([openPull]). An agent's process is refused (§20, Only the app speaks
  /// for you).
  _ida.Future<_i2vynv2w.Page> reopen(int pageId) =>
      caller.callServerEndpoint<_i2vynv2w.Page>(
        'reviews',
        'reopen',
        {'pageId': pageId},
      );

  /// A click on a PR's row (S567; github-prs/p3 A): opens project
  /// [projectId]'s review of its repository's PR #[number], the one it
  /// has, as it stands, else a new one held by no chat, yours alone,
  /// which starts nothing: once GitHub says what the PR is, its code read
  /// after, which [get] waits for (S712). Returns its page: its `chatId` 0
  /// while no chat holds it, else that chat's, which Ask an agent offers.
  /// An agent's process is refused (§20, Only the app speaks for you).
  _ida.Future<_i2vynv2w.Page> openPull(
    int projectId,
    int number,
  ) => caller.callServerEndpoint<_i2vynv2w.Page>(
    'reviews',
    'openPull',
    {
      'projectId': projectId,
      'number': number,
    },
  );

  /// The words in PR review [pageId]'s box, [ask], kept with it as its ask
  /// (S567), and every device following it told in its state. An agent's
  /// process is refused.
  _ida.Future<void> setAsk(
    int pageId,
    String ask,
  ) => caller.callServerEndpoint<void>(
    'reviews',
    'setAsk',
    {
      'pageId': pageId,
      'ask': ask,
    },
  );

  /// Ask an agent, to one of the project's chats (S567): gives PR review
  /// [pageId] to chat [chatId], which gets one message of yours: [ask],
  /// kept as [setAsk] keeps it, the PR's URL, your notes no agent was given
  /// with their images, then the line on changes when notes go. The review
  /// becomes that chat's page, and its later notes go there. Returns its
  /// page. With [keepAsk] false, as an ask about one of its checks sends
  /// it (S698), the review's own ask stays as it was; none given keeps
  /// [ask], as before. The skills, commands and files you picked in it, its
  /// [chips], reach that chat's agent in its own form, as a message's do
  /// (S757); an app built before S757 names none, and its words go as they
  /// are. One another chat holds is refused, as one review a PR. With
  /// [sendId], the app's id for it, it's given once (S714): a call of an id
  /// whose message went tells its chat nothing more, and answers with the
  /// page as it stands; an app built before S714 calls without. With [check],
  /// one of the PR's checks by its row's id ([ReviewChecksRow.id]), the
  /// message also names where that one's log is kept here, read from GitHub
  /// first where it wasn't (S970); an app from before names none. An agent's
  /// process is refused.
  /// Taken, it empties the [box] it was written in (S748; `drafts.set`).
  _ida.Future<_i2vynv2w.Page> giveTo(
    int pageId,
    int chatId,
    String ask, {
    bool? keepAsk,
    List<_ib9qcymk.MessageChip>? chips,
    String? sendId,
    _isp1h15t.DraftPlace? box,
    String? check,
  }) => caller.callServerEndpoint<_i2vynv2w.Page>(
    'reviews',
    'giveTo',
    {
      'pageId': pageId,
      'chatId': chatId,
      'ask': ask,
      'keepAsk': keepAsk,
      'chips': chips,
      'sendId': sendId,
      'box': box,
      'check': check,
    },
  );

  /// New reviewer's Start reviewer (S567): launches [request] as
  /// `agents.launch` takes it, the card's role, agent, model and effort,
  /// in PR review [pageId]'s project's folder, named after its PR, and
  /// gives it the review as [giveTo] does, [LaunchRequest.task] as the
  /// ask, its first message, with [LaunchRequest.chips] (S757), and
  /// [keepAsk] and [check] as it takes them. Returns the new
  /// chat's agent. With the app's [sendId] for it, it starts once (S591):
  /// the same start again answers as the first did. An agent's process is
  /// refused.
  /// Taken, it empties the [box] it was written in (S748; `drafts.set`).
  _ida.Future<_igaqg2b9.AgentView> startReviewer(
    int pageId,
    _i0ppx3sh.LaunchRequest request, {
    bool? keepAsk,
    String? sendId,
    _isp1h15t.DraftPlace? box,
    String? check,
  }) => caller.callServerEndpoint<_igaqg2b9.AgentView>(
    'reviews',
    'startReviewer',
    {
      'pageId': pageId,
      'request': request,
      'keepAsk': keepAsk,
      'sendId': sendId,
      'box': box,
      'check': check,
    },
  );

  /// Undo of [giveTo] or [startReviewer] (S567): PR review [pageId] is
  /// yours again, held by no chat, as it was before the give, its notes
  /// and marks kept, the message sent; a reviewer [startReviewer] started
  /// for it is stopped and deleted. Returns its page. An agent's process
  /// is refused.
  _ida.Future<_i2vynv2w.Page> takeBack(int pageId) =>
      caller.callServerEndpoint<_i2vynv2w.Page>(
        'reviews',
        'takeBack',
        {'pageId': pageId},
      );

  /// `ruddr review open [<PR URL>]`: opens the review of the PR at [url],
  /// or with none of the caller's work, on the caller's chat, and asks you
  /// to look at it (S130). With [branch] or [repo], `--branch <name>`,
  /// `--repo <path>`, of that local branch instead (S283), of the
  /// repository the CLI runs in, at [cwd], or of the one at [repo], or of
  /// the branch checked out there, against [base], `--base <ref>`, when
  /// given. Returns the CLI's line, as `review-picker · review`, a PR's
  /// once GitHub says what it is, or at once for one open already, its
  /// code read after (S712).
  _ida.Future<String> openFor(
    String token,
    String? url, {
    String? cwd,
    String? branch,
    String? repo,
    String? base,
  }) => caller.callServerEndpoint<String>(
    'reviews',
    'openFor',
    {
      'token': token,
      'url': url,
      'cwd': cwd,
      'branch': branch,
      'repo': repo,
      'base': base,
    },
  );

  /// `ruddr review close <topic>`: closes the caller's review on [topic],
  /// a branch's that's done, as a PR's closes with its PR (S291; review.md,
  /// A PR's review closes with its PR). Returns the CLI's line, as
  /// `review-picker · closed`.
  _ida.Future<String> closeFor(
    String token,
    String topic,
  ) => caller.callServerEndpoint<String>(
    'reviews',
    'closeFor',
    {
      'token': token,
      'topic': topic,
    },
  );

  /// Project [projectId]'s work, as Code's Work lists it (S130): a
  /// snapshot of its rows, a chat's work, a team's or a PR's review each,
  /// then each row as it changes or goes.
  _ida.Stream<_ir1gyqf1.WorkEvent> work(int projectId) =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_ir1gyqf1.WorkEvent>,
        _ir1gyqf1.WorkEvent
      >(
        'reviews',
        'work',
        {'projectId': projectId},
        {},
      );

  /// Review [pageId], its page's id: a snapshot of its files, changes and
  /// commits, with its state; then each new head, read again in place, and
  /// each move of its state. With [tellsOpened] true, as the app sends it
  /// since A199, following it isn't your open: the app tells that with
  /// [opened]. An older app sends none, and its follow is your open, as
  /// before (S130). With [readsMoves] true, as the app sends it since
  /// A462, its state is told whole in its snapshot and at each new head,
  /// and between them by what moved (S626; [ReviewEventKind.moved]); an
  /// older app sends none, and is told its state whole at every move. With
  /// [readsViewMoves] true too, as the app sends it since A475, its view is
  /// told whole in its snapshot alone, and each new head by what moved of
  /// its view and its state (S665; [ReviewEventKind.headMoved]); an app on
  /// A462 sends none, and is told each new head whole. With [readsSteps]
  /// true, it's told how far the review's code came, before its snapshot too
  /// (S875; [ReviewEventKind.coming]), and there what GitHub says of a PR; an
  /// app that sends none is told nothing before its snapshot.
  _ida.Stream<_ishh68tx.ReviewEvent> get(
    int pageId,
    bool? tellsOpened, {
    bool? readsMoves,
    bool? readsViewMoves,
    bool? readsSteps,
  }) =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_ishh68tx.ReviewEvent>,
        _ishh68tx.ReviewEvent
      >(
        'reviews',
        'get',
        {
          'pageId': pageId,
          'tellsOpened': tellsOpened,
          'readsMoves': readsMoves,
          'readsViewMoves': readsViewMoves,
          'readsSteps': readsSteps,
        },
        {},
      );

  /// Check [check] of PR review [pageId], by its row's id
  /// ([ReviewChecksRow.id]), as you open it (S970): whole first, with its
  /// steps, how its log stands, or another app's summary, and for one that
  /// failed or was cancelled the last lines of the step it ended at; then
  /// whole again each time it moves: its steps while it runs, read as its row
  /// is, its log as it ends, and how a check that failed stands on the base
  /// branch, once that's read. Its log is kept with the review until that
  /// closes, which ends the stream.
  ///
  /// It fails with [AgentException]: `notFound` for no such review; `invalid`
  /// for one of no PR, or a closed one; `failed` for a check GitHub doesn't let
  /// you read; `unavailable` for what another go may read.
  _ida.Stream<_ieqms5f6.ReviewCheckEvent> watchCheck(
    int pageId,
    String check,
  ) =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_ieqms5f6.ReviewCheckEvent>,
        _ieqms5f6.ReviewCheckEvent
      >(
        'reviews',
        'watchCheck',
        {
          'pageId': pageId,
          'check': check,
        },
        {},
      );

  /// Lines [from] to [to], from 1, of the log of check [check] of PR review
  /// [pageId], kept as [watchCheck] says (S970): those of them it has, from the
  /// first, a thousand and 100 KB of them at most, one at least. Fewer than it
  /// has, the rest is asked from where they end. `notFound` for a check with no
  /// log.
  _ida.Future<_i54ng5un.ReviewCheckLines> checkLines(
    int pageId,
    String check,
    int from,
    int to,
  ) => caller.callServerEndpoint<_i54ng5un.ReviewCheckLines>(
    'reviews',
    'checkLines',
    {
      'pageId': pageId,
      'check': check,
      'from': from,
      'to': to,
    },
  );

  /// The lines of the log of check [check] of PR review [pageId] that hold
  /// [words] (S970), as every Find reads them: each apart, in any order, and
  /// those in quotes as they stand, small or capital, with or without accents,
  /// and whatever their colours. The first 5000, by their numbers, and how many
  /// there are. `notFound` for a check with no log.
  _ida.Future<_imyojf2l.ReviewCheckFound> checkFind(
    int pageId,
    String check,
    String words,
  ) => caller.callServerEndpoint<_imyojf2l.ReviewCheckFound>(
    'reviews',
    'checkFind',
    {
      'pageId': pageId,
      'check': check,
      'words': words,
    },
  );

  /// The file that each of [paths] names, as the log of check [check] of PR
  /// review [pageId] writes them, in their order (S970): its path from the
  /// repository's top, at the commit the check ran on ([ReviewCheck.commit]),
  /// null for none, and where two would do. One below the folder GitHub's
  /// runner checks the repository out in is that path; `package:<name>/<path>`
  /// is that package's own `lib` file; any other is the one file whose path
  /// ends so, as a program names it from the folder it ran in. `unavailable`
  /// while the review's code isn't in.
  _ida.Future<List<String?>> checkFiles(
    int pageId,
    String check,
    List<String> paths,
  ) => caller.callServerEndpoint<List<String?>>(
    'reviews',
    'checkFiles',
    {
      'pageId': pageId,
      'check': check,
      'paths': paths,
    },
  );

  /// You opened review [pageId] (A199), as its pane shows it outside a
  /// chat's preview, and again as its agent asks while it shows: its
  /// agent's ask no longer waits on you, and its code is read again, after
  /// this, where its folders moved since (S736). An agent's process is
  /// refused.
  _ida.Future<void> opened(int pageId) => caller.callServerEndpoint<void>(
    'reviews',
    'opened',
    {'pageId': pageId},
  );

  /// You had GitHub's comments on PR review [pageId]'s lines in front of you,
  /// up to the one that came at [upTo], the newest the app had drawn (A763):
  /// one that came since is new to you still, on every device
  /// ([ReviewState.gitHubSeenAt]). Never moved back.
  _ida.Future<void> seenGitHub(
    int pageId,
    DateTime upTo,
  ) => caller.callServerEndpoint<void>(
    'reviews',
    'seenGitHub',
    {
      'pageId': pageId,
      'upTo': upTo,
    },
  );

  /// Marks [changes] of review [pageId] reviewed, or with [marked] false
  /// takes their marks back, by their ids. An agent's process is refused.
  _ida.Future<void> mark(
    int pageId,
    List<String> changes,
    bool marked,
  ) => caller.callServerEndpoint<void>(
    'reviews',
    'mark',
    {
      'pageId': pageId,
      'changes': changes,
      'marked': marked,
    },
  );

  /// Marks each change of the file at [path] in review [pageId], as [mark]
  /// does. An agent's process is refused.
  _ida.Future<void> markFile(
    int pageId,
    String path,
    bool marked,
  ) => caller.callServerEndpoint<void>(
    'reviews',
    'markFile',
    {
      'pageId': pageId,
      'path': path,
      'marked': marked,
    },
  );

  /// Marks each change of review [pageId] that commit [sha] wrote lines
  /// in, as [mark] does. An agent's process is refused.
  _ida.Future<void> markCommit(
    int pageId,
    String sha,
    bool marked,
  ) => caller.callServerEndpoint<void>(
    'reviews',
    'markCommit',
    {
      'pageId': pageId,
      'sha': sha,
      'marked': marked,
    },
  );

  /// Marks the calls [calls] of the test file at [path] in review [pageId]
  /// reviewed, by their keys, each with every call it holds, or with
  /// [marked] false takes their marks back (S518; review.md, *Tests as
  /// sentences*): each call's parts of the review's changes
  /// ([ReviewTestCall.parts]), a change running across calls marked once
  /// each of its parts is. An agent's process is refused.
  _ida.Future<void> markTests(
    int pageId,
    String path,
    List<String> calls,
    bool marked,
  ) => caller.callServerEndpoint<void>(
    'reviews',
    'markTests',
    {
      'pageId': pageId,
      'path': path,
      'calls': calls,
      'marked': marked,
    },
  );

  /// Try again, on what of review [pageId]'s code couldn't be prepared: its
  /// folder ([ReviewComing.whyNoFolder]; S933), or its packages
  /// ([ReviewComing.failed]; L725), those alone. What the review shows stays
  /// meanwhile, and how it goes comes as `coming` does. Nothing for a review
  /// with neither, or whose last try still goes. An agent's
  /// process is refused.
  _ida.Future<void> prepareAgain(int pageId) => caller.callServerEndpoint<void>(
    'reviews',
    'prepareAgain',
    {'pageId': pageId},
  );

  /// Prepare, on review [pageId] of a pull request from somebody you don't work
  /// with ([ReviewComing.waitsFor]; S961): its code may be run from then on, by
  /// `pub get` and the languages' servers, its later commits' too. How it goes
  /// comes as `coming` does, on every device. Nothing for a review that waits
  /// for no word of yours. An agent's process is refused.
  _ida.Future<void> prepare(int pageId) => caller.callServerEndpoint<void>(
    'reviews',
    'prepare',
    {'pageId': pageId},
  );

  /// Review [pageId]'s tests as sentences (S518; review.md, *Tests as
  /// sentences*): each test file a language's reader reads, its calls at
  /// the head and those it removed, each with its kind of change, its
  /// sentence, its words changed, its expects, its lines and its parts of
  /// the review's changes, and what the file adds and changes. None for a
  /// review whose files no reader reads, which shows no Tests.
  _ida.Future<_iyn979yo.ReviewTests> tests(int pageId) =>
      caller.callServerEndpoint<_iyn979yo.ReviewTests>(
        'reviews',
        'tests',
        {'pageId': pageId},
      );

  /// What commit [commit] of review [pageId], by its key or its sha, alone
  /// changed, from its first parent (S200): Only its changes, and its
  /// files' diffs as History opens them, each line with its numbers at both
  /// ends; with [path], that file alone, its lines read even when
  /// generated.
  _ida.Future<_iepkvpn3.ReviewCommitDiff> commitDiff(
    int pageId,
    String commit, {
    String? path,
  }) => caller.callServerEndpoint<_iepkvpn3.ReviewCommitDiff>(
    'reviews',
    'commitDiff',
    {
      'pageId': pageId,
      'commit': commit,
      'path': path,
    },
  );

  /// Seen: review [pageId]'s head is the one you last looked at, so the
  /// commits since your review start after it. With [folder], a folder's
  /// key, as a review a unit scopes sees it (S459), that folder's alone.
  /// With [heads], the head the app had drawn of each of its folders and
  /// units, by its key, its uncommitted one where it has one, what came since
  /// is new still, and never moved back (S830); an app from before says none.
  _ida.Future<void> seen(
    int pageId, {
    String? folder,
    Map<String, String>? heads,
  }) => caller.callServerEndpoint<void>(
    'reviews',
    'seen',
    {
      'pageId': pageId,
      'folder': folder,
      'heads': heads,
    },
  );

  /// Where what's at [start] of line [line], from 1, of the file at [path]
  /// is defined in review [pageId], at its [side], as its language's
  /// server says (S116): none for a file of no language. With [ahead],
  /// it's read ahead, as Ctrl+hover reads it (S172): a newer read-ahead of
  /// the review gives up this one, which answers none.
  _ida.Future<List<_icxckvz5.ReviewPlace>> definition(
    int pageId,
    String path,
    _i959two0.ReviewSide side,
    int line,
    int start, {
    bool? ahead,
  }) => caller.callServerEndpoint<List<_icxckvz5.ReviewPlace>>(
    'reviews',
    'definition',
    {
      'pageId': pageId,
      'path': path,
      'side': side,
      'line': line,
      'start': start,
      'ahead': ahead,
    },
  );

  /// Where what's declared at [start] of line [line], from 1, of the file
  /// at [path] is used in review [pageId], at its [side], its declaration
  /// left out (S162): none for a file of no language, or a generated one.
  _ida.Future<List<_icxckvz5.ReviewPlace>> usages(
    int pageId,
    String path,
    _i959two0.ReviewSide side,
    int line,
    int start,
  ) => caller.callServerEndpoint<List<_icxckvz5.ReviewPlace>>(
    'reviews',
    'usages',
    {
      'pageId': pageId,
      'path': path,
      'side': side,
      'line': line,
      'start': start,
    },
  );

  /// Where the class or the method at [start] of line [line], from 1, of
  /// the file at [path] is implemented in review [pageId], at its [side]
  /// (S162), as [usages] says.
  _ida.Future<List<_icxckvz5.ReviewPlace>> implementations(
    int pageId,
    String path,
    _i959two0.ReviewSide side,
    int line,
    int start,
  ) => caller.callServerEndpoint<List<_icxckvz5.ReviewPlace>>(
    'reviews',
    'implementations',
    {
      'pageId': pageId,
      'path': path,
      'side': side,
      'line': line,
      'start': start,
    },
  );

  /// The places of the symbol at [start] of line [line], from 1, of the
  /// file at [path] in review [pageId], at its [side] (S198): in that
  /// file, each with how it's used there, read or written, as its
  /// language's server marks them; none for a file of no language, or a
  /// generated one. With [ahead], the key your device gives its
  /// read-aheads, any it keeps while it runs, it's read ahead as the
  /// cursor moves: a newer one with that key gives up this one, which
  /// answers none; another device's never does (SPEC §12.5).
  _ida.Future<List<_i7wgx76o.ReviewSymbolPlace>> places(
    int pageId,
    String path,
    _i959two0.ReviewSide side,
    int line,
    int start, {
    String? ahead,
  }) => caller.callServerEndpoint<List<_i7wgx76o.ReviewSymbolPlace>>(
    'reviews',
    'places',
    {
      'pageId': pageId,
      'path': path,
      'side': side,
      'line': line,
      'start': start,
      'ahead': ahead,
    },
  );

  /// The symbols of review [pageId]'s repositories whose names match
  /// [words], at its head, the closest first (S198; Go to), as the
  /// language servers running for its folders find them: none started for
  /// it. With [ahead], your device's key, it's read ahead as you type, as
  /// [places] says. With [folder], a folder's key, as a review a unit
  /// scopes asks (S459), that folder's alone, the most counting its own.
  _ida.Future<List<_i7xydf8l.ReviewFoundSymbol>> symbolsNamed(
    int pageId,
    String words, {
    String? ahead,
    String? folder,
  }) => caller.callServerEndpoint<List<_i7xydf8l.ReviewFoundSymbol>>(
    'reviews',
    'symbolsNamed',
    {
      'pageId': pageId,
      'words': words,
      'ahead': ahead,
      'folder': folder,
    },
  );

  /// What the language server of the file at [path] says of what's at
  /// [start] of its line [line], from 1, at review [pageId]'s [side], as
  /// Markdown (S116); null for nothing. With [ahead], it's read ahead, as
  /// [definition] says. With [commit], by its key or its sha, of the file
  /// as that commit changed it, as History opens it (S440): at its first
  /// parent for its base, a removed line's, and at itself for its head.
  _ida.Future<String?> hover(
    int pageId,
    String path,
    _i959two0.ReviewSide side,
    int line,
    int start, {
    bool? ahead,
    String? commit,
  }) => caller.callServerEndpoint<String?>(
    'reviews',
    'hover',
    {
      'pageId': pageId,
      'path': path,
      'side': side,
      'line': line,
      'start': start,
      'ahead': ahead,
      'commit': commit,
    },
  );

  /// The changes of the file at [path] in review [pageId], with their
  /// lines and the commits that wrote them, read for that file alone as it
  /// shows, or as its fold opens (S224; review.md, Code first): the
  /// review's view carries none of them. With [bare] (S517), their lines at
  /// once, never waiting for the blame that gives their commits, which
  /// [changeCommits] reads after; an app built before S517 calls without,
  /// its lines waiting for their commits. Null when its folder moved as it
  /// was read, asked again at its new head.
  _ida.Future<_igkzfo51.ReviewChanges?> changes(
    int pageId,
    String path, {
    bool? bare,
  }) => caller.callServerEndpoint<_igkzfo51.ReviewChanges?>(
    'reviews',
    'changes',
    {
      'pageId': pageId,
      'path': path,
      'bare': bare,
    },
  );

  /// The commits that wrote the changes of the file at [path] in review
  /// [pageId], each change's and each of its lines' (S517; review.md, Code
  /// first), as a device asks them once its lines came bare ([changes]):
  /// from the blame a commit's lens reads ([commitChanges]). Null when its
  /// folder moved as it was read, asked again at its new head.
  _ida.Future<_ipelo58l.ReviewChangeCommits?> changeCommits(
    int pageId,
    String path,
  ) => caller.callServerEndpoint<_ipelo58l.ReviewChangeCommits?>(
    'reviews',
    'changeCommits',
    {
      'pageId': pageId,
      'path': path,
    },
  );

  /// The lenses of [commits] of review [pageId], by their keys or shas, as
  /// a commit's row shows or its card opens (S224): the ids of the
  /// changes each wrote lines in, from the blame of its files alone, then
  /// told to every device in the review's state, its rows counted. Those
  /// the review doesn't hold, and those whose folder moved as they were
  /// read, are left out.
  _ida.Future<List<_ia1qi03c.ReviewCommitChanges>> commitChanges(
    int pageId,
    List<String> commits,
  ) => caller.callServerEndpoint<List<_ia1qi03c.ReviewCommitChanges>>(
    'reviews',
    'commitChanges',
    {
      'pageId': pageId,
      'commits': commits,
    },
  );

  /// The lines [from] to [to], from 1, of the file at [path], from review
  /// [pageId]'s repository's top, at its [side], as git holds it there
  /// (S117): those folded between two changes, or around a definition.
  /// A range past the file's end is cut there. With their tokens when its
  /// language has a server, and the base and head they were read at.
  _ida.Future<_iysc3k2w.ReviewLines> lines(
    int pageId,
    String path,
    _i959two0.ReviewSide side,
    int from,
    int to,
  ) => caller.callServerEndpoint<_iysc3k2w.ReviewLines>(
    'reviews',
    'lines',
    {
      'pageId': pageId,
      'path': path,
      'side': side,
      'from': from,
      'to': to,
    },
  );

  /// The texts of [blobs] in review [pageId] (S172), as its files name them
  /// at their ends ([ReviewFile.oldBlob], [ReviewFile.newBlob]), so a
  /// device shows a file's lines before their colours come: those the
  /// review holds now, in the order asked, each read from git once, then
  /// from memory, and never waiting for a language server. Any other, as
  /// an older head's, is left out. With [commit], by its key or its sha,
  /// those at its first parent and at itself instead, as its files in
  /// History name them ([ReviewCommitDiff.files]; S410).
  _ida.Future<List<_i0jico3z.ReviewText>> texts(
    int pageId,
    List<String> blobs, {
    String? commit,
  }) => caller.callServerEndpoint<List<_i0jico3z.ReviewText>>(
    'reviews',
    'texts',
    {
      'pageId': pageId,
      'blobs': blobs,
      'commit': commit,
    },
  );

  /// The file a link to [address] leads to, as it's written in the Markdown file at
  /// [from] of review [pageId] (S946; review.md, *A Markdown file reads as its
  /// page*), both as the review names its files. It's looked for in the repository
  /// as it was at [at], the commit of the end shown: a folder's
  /// [ReviewFolderView.base], or its uncommitted commit, else its head; in History,
  /// a commit's sha, or its first parent's. [address] is as the file has it, its
  /// `%20` and its `#` in it. Null for one on the web, or out of the repository,
  /// for a folder, and where two files would do.
  _ida.Future<_i0jr5m0z.ReviewLinked?> linked(
    int pageId,
    String from,
    String at,
    String address,
  ) => caller.callServerEndpoint<_i0jr5m0z.ReviewLinked?>(
    'reviews',
    'linked',
    {
      'pageId': pageId,
      'from': from,
      'at': at,
      'address': address,
    },
  );

  /// The picture at [address], as [linked] takes its arguments (S946). [has] is
  /// the blob of one whose bytes the caller holds, such as the other end's:
  /// they're left out where the picture is that one.
  _ida.Future<_i7u2c00s.ReviewPicture?> picture(
    int pageId,
    String from,
    String at,
    String address, {
    String? has,
  }) => caller.callServerEndpoint<_i7u2c00s.ReviewPicture?>(
    'reviews',
    'picture',
    {
      'pageId': pageId,
      'from': from,
      'at': at,
      'address': address,
      'has': has,
    },
  );

  /// The code of the file at [path] in review [pageId] (S161): every line's
  /// tokens at each end, from one read of each (S410), each change's
  /// enclosing symbol, and the symbols it declares at each end, with the
  /// parts its server lacks (S198), read by its language's server as a
  /// device shows the file, and kept by its blobs, so one shown again is
  /// read from memory. With [commit], by its key or its sha, the file as
  /// that commit changed it, at its first parent and at itself, as History
  /// opens it (S410). Null for a binary or generated file, one of no
  /// language, or one its server can't read now.
  _ida.Future<_itlfgrmt.ReviewCode?> code(
    int pageId,
    String path, {
    String? commit,
  }) => caller.callServerEndpoint<_itlfgrmt.ReviewCode?>(
    'reviews',
    'code',
    {
      'pageId': pageId,
      'path': path,
      'commit': commit,
    },
  );

  /// The blame of the file at [path] in review [pageId], at its folder's
  /// head (S199): each line's commit, who wrote it, when, and its
  /// subject, a line Ruddr's team landed naming its units, and one not
  /// committed yet as such; null when its folder moved as it was read,
  /// asked again at its new head. No lines for a file git can't blame
  /// there. With [commit], by its key or its sha, at that commit, as
  /// History opens its file (S440): each line's commit as of it, never
  /// null.
  _ida.Future<_ir2uhvnn.ReviewBlame?> blame(
    int pageId,
    String path, {
    String? commit,
  }) => caller.callServerEndpoint<_ir2uhvnn.ReviewBlame?>(
    'reviews',
    'blame',
    {
      'pageId': pageId,
      'path': path,
      'commit': commit,
    },
  );

  /// Your [text] in GitHub's thread [thread] of PR review [pageId], by its
  /// first comment's id, with its [images] and [chips] as `pages.note`
  /// takes them (S258): your first there begins a note of its own, quoting
  /// its comments for the agent; with [draft], it's Draft comment, asking
  /// the agent for your reply, which [text] may leave blank. Returns its
  /// entry. With [sendId], the app's id for it, it's taken once (S491): a
  /// call of an id taken before writes nothing, and is answered with that
  /// one's entry, as a chat's send is (S301); an app built before S491
  /// calls without. An agent's process is refused (§20, Only the app
  /// speaks for you).
  /// Taken, it empties the [box] it was written in (S748; `drafts.set`).
  _ida.Future<_ie1o6zhp.PageEntry> noteOnGitHub(
    int pageId,
    int thread,
    String text,
    bool draft, {
    List<_invvmr0o.ChatImage>? images,
    List<_ib9qcymk.MessageChip>? chips,
    String? sendId,
    _isp1h15t.DraftPlace? box,
  }) => caller.callServerEndpoint<_ie1o6zhp.PageEntry>(
    'reviews',
    'noteOnGitHub',
    {
      'pageId': pageId,
      'thread': thread,
      'text': text,
      'draft': draft,
      'images': images,
      'chips': chips,
      'sendId': sendId,
      'box': box,
    },
  );

  /// Draft comment in note [note]'s thread of PR review [pageId] (S258):
  /// your [text], which may be blank, asking the agent for your reply on
  /// GitHub, in a thread on lines, one of GitHub's, or your review's
  /// summary's, with its [chips] as a page's note has them (S757). Returns
  /// its entry. With [sendId], the app's id for it, it's
  /// taken once (S491), as [noteOnGitHub]'s is. An agent's process is
  /// refused.
  /// Taken, it empties the [box] it was written in (S748; `drafts.set`).
  _ida.Future<_ie1o6zhp.PageEntry> askDraft(
    int pageId,
    String note,
    String text, {
    List<_ib9qcymk.MessageChip>? chips,
    String? sendId,
    _isp1h15t.DraftPlace? box,
  }) => caller.callServerEndpoint<_ie1o6zhp.PageEntry>(
    'reviews',
    'askDraft',
    {
      'pageId': pageId,
      'note': note,
      'text': text,
      'chips': chips,
      'sendId': sendId,
      'box': box,
    },
  );

  /// Draft comment on your review of PR review [pageId] (S258): your
  /// [text], which may be blank, asking the agent for its summary, with its
  /// [chips] as a page's note has them (S757). Returns its entry. With
  /// [sendId], the app's id for it, it's taken once (S714): a call of an id
  /// taken before writes nothing, and is answered with the entry that one
  /// made; an app built before S714 calls without. An agent's process is
  /// refused.
  /// Taken, it empties the [box] it was written in (S748; `drafts.set`).
  _ida.Future<_ie1o6zhp.PageEntry> askSummary(
    int pageId,
    String text, {
    List<_ib9qcymk.MessageChip>? chips,
    String? sendId,
    _isp1h15t.DraftPlace? box,
  }) => caller.callServerEndpoint<_ie1o6zhp.PageEntry>(
    'reviews',
    'askSummary',
    {
      'pageId': pageId,
      'text': text,
      'chips': chips,
      'sendId': sendId,
      'box': box,
    },
  );

  /// Your edit of the draft in note [note]'s thread of PR review [pageId]
  /// (S258): [text] in its place. Your comment on the note's lines comes so too
  /// (A786): it [adds] your new words alone, which go under the draft that stands
  /// there as it's taken, a blank line between, and [text] is both as you saw
  /// them, for a server from before that. Returns its entry. With [sendId], the
  /// app's id for it, it's taken once (S497): a call of an id taken before
  /// changes nothing, and is answered with the draft that one made, as
  /// [noteOnGitHub]'s is; an app built before S497 calls without. An
  /// agent's process is refused.
  /// Taken, it empties the [box] it was written in (S748; `drafts.set`).
  _ida.Future<_ie1o6zhp.PageEntry> editDraft(
    int pageId,
    String note,
    String text, {
    String? sendId,
    _isp1h15t.DraftPlace? box,
    String? adds,
  }) => caller.callServerEndpoint<_ie1o6zhp.PageEntry>(
    'reviews',
    'editDraft',
    {
      'pageId': pageId,
      'note': note,
      'text': text,
      'sendId': sendId,
      'box': box,
      'adds': adds,
    },
  );

  /// Comment in GitHub's thread [thread] of PR review [pageId], by its
  /// first comment's id (S492; gh-reply/p1 A): your [text] as the thread's
  /// draft, yours, which Post review sends with your review: with [joins]
  /// under one that stands, a blank line between (A620), or in its place, as
  /// from an app before that. Its agent hears nothing of it. Returns the draft's
  /// entry. With [sendId], the app's id for it, it's taken once, as
  /// [editDraft]'s is (S497): a call of an id taken before changes
  /// nothing, and is answered with the draft that one made. An agent's
  /// process is refused (§20, Only the app speaks for you).
  /// Taken, it empties the [box] it was written in (S748; `drafts.set`).
  _ida.Future<_ie1o6zhp.PageEntry> commentOnGitHub(
    int pageId,
    int thread,
    String text, {
    String? sendId,
    _isp1h15t.DraftPlace? box,
    bool? joins,
  }) => caller.callServerEndpoint<_ie1o6zhp.PageEntry>(
    'reviews',
    'commentOnGitHub',
    {
      'pageId': pageId,
      'thread': thread,
      'text': text,
      'sendId': sendId,
      'box': box,
      'joins': joins,
    },
  );

  /// Start a review, or Add review comment once one waits (S516; review.md,
  /// A note's card): your [text] as your comment on GitHub on [path], a
  /// file's lines at the commit [address] names, the review's head when
  /// null, as `pages.note` takes them, of PR review [pageId], drafted into
  /// your review, which Post review sends. It stands as the lines' thread,
  /// Pending, yours to edit or discard, and its agent hears nothing of it.
  /// Returns the draft's entry. With [sendId], the app's id for it, it's
  /// taken once, as [commentOnGitHub]'s is. An agent's process is refused.
  /// Taken, it empties the [box] it was written in (S748; `drafts.set`).
  _ida.Future<_ie1o6zhp.PageEntry> commentOnLines(
    int pageId,
    String path,
    String? address,
    String text, {
    String? sendId,
    _isp1h15t.DraftPlace? box,
  }) => caller.callServerEndpoint<_ie1o6zhp.PageEntry>(
    'reviews',
    'commentOnLines',
    {
      'pageId': pageId,
      'path': path,
      'address': address,
      'text': text,
      'sendId': sendId,
      'box': box,
    },
  );

  /// Add single comment (S516; review.md, A note's card): your [text] as
  /// your comment on GitHub on [path]'s lines of PR review [pageId] at
  /// [address], as [commentOnLines] takes them, posted now, alone, as one
  /// review comment: the click is its Post, after a Post under way. Its
  /// thread on GitHub comes with the review's next read. Returns its
  /// draft's entry, its `posted` entry after it in the page's thread; a
  /// draft GitHub refused, or didn't answer for, stays one, the call
  /// failing in GitHub's words. With [sendId], the app's id for it, it's
  /// taken once: sent again, it posts nothing. An agent's process is
  /// refused.
  /// Taken, it empties the [box] it was written in (S748; `drafts.set`).
  _ida.Future<_ie1o6zhp.PageEntry> commentOnLinesNow(
    int pageId,
    String path,
    String? address,
    String text, {
    String? sendId,
    _isp1h15t.DraftPlace? box,
  }) => caller.callServerEndpoint<_ie1o6zhp.PageEntry>(
    'reviews',
    'commentOnLinesNow',
    {
      'pageId': pageId,
      'path': path,
      'address': address,
      'text': text,
      'sendId': sendId,
      'box': box,
    },
  );

  /// Draft comment from a new note's card (S516; review.md, A note's
  /// card): your note on [path]'s lines of PR review [pageId] at
  /// [address], as [commentOnLines] takes them, with its [images] and
  /// [chips] as `pages.note` takes them, asking its agent for your comment
  /// on GitHub there, which [text] may leave blank. Its agent's draft
  /// stands as the lines' draft until Post review. Returns its entry. With
  /// [sendId], the app's id for it, it's taken once (S491). An agent's
  /// process is refused.
  /// Taken, it empties the [box] it was written in (S748; `drafts.set`).
  ///
  /// On the review itself, `review` for [path] and no [address], it's Draft
  /// reply from the box at the foot of its PR's Conversation (A784): its agent
  /// drafts your comment there, which waits for Post reply, and it [takes] that
  /// box's draft of that number, as `pages.note` takes an issue's.
  _ida.Future<_ie1o6zhp.PageEntry> draftOnLines(
    int pageId,
    String path,
    String? address,
    String text, {
    List<_invvmr0o.ChatImage>? images,
    List<_ib9qcymk.MessageChip>? chips,
    String? sendId,
    _isp1h15t.DraftPlace? box,
    int? takes,
  }) => caller.callServerEndpoint<_ie1o6zhp.PageEntry>(
    'reviews',
    'draftOnLines',
    {
      'pageId': pageId,
      'path': path,
      'address': address,
      'text': text,
      'images': images,
      'chips': chips,
      'sendId': sendId,
      'box': box,
      'takes': takes,
    },
  );

  /// What review [pageId]'s GitHub threads' boxes write, [box] Note or
  /// Comment, as their switch sets it (S492; gh-reply/p1 A): the review
  /// keeps it, and every device following it is told its state. An
  /// agent's process is refused.
  _ida.Future<void> setBox(
    int pageId,
    _ib6ck6wh.ReviewBox box,
  ) => caller.callServerEndpoint<void>(
    'reviews',
    'setBox',
    {
      'pageId': pageId,
      'box': box,
    },
  );

  /// Make it the draft on its agent's reply [answer], as `n4`, in PR review
  /// [pageId] (S304): its words become its thread's draft, drafted by the
  /// agent. Returns its entry. An agent's process is refused.
  _ida.Future<_ie1o6zhp.PageEntry> makeDraft(
    int pageId,
    String answer,
  ) => caller.callServerEndpoint<_ie1o6zhp.PageEntry>(
    'reviews',
    'makeDraft',
    {
      'pageId': pageId,
      'answer': answer,
    },
  );

  /// Resolve on GitHub's thread [thread] of PR review [pageId], by its
  /// first comment's id (S304): resolved here, GitHub's thread left as it
  /// is, no agent told. Returns the resolve's entry. An agent's process is
  /// refused.
  ///
  /// With [sendId], the app's id for it, it's taken once and its entry
  /// carries it, as a page's Resolve is (S714; `pages.resolveNote`).
  _ida.Future<_ie1o6zhp.PageEntry> resolveHere(
    int pageId,
    int thread, {
    String? sendId,
  }) => caller.callServerEndpoint<_ie1o6zhp.PageEntry>(
    'reviews',
    'resolveHere',
    {
      'pageId': pageId,
      'thread': thread,
      'sendId': sendId,
    },
  );

  /// ✓ on GitHub's thread [thread] of PR review [pageId], by its first
  /// comment's id, or with [resolved] false its opening again, on GitHub, as
  /// you, with no comment (S1006; review.md, *✓ on a GitHub thread resolves it
  /// on GitHub too*). Your talk with your agent in it is resolved with it
  /// here, and opens again with it; no agent is told. Returns the thread as it
  /// stands then, which the review's devices are told too. One that stands so
  /// on GitHub already is done.
  ///
  /// With [onGitHubAlone], only the one on GitHub moves, and your talk stands
  /// as it does (A787): for a thread you had resolved here alone before, whose
  /// ✓ and its Undo leave it resolved here.
  ///
  /// An app from before it calls [resolveHere], which stays here alone, and so
  /// does this one for a thread GitHub doesn't let you resolve
  /// ([ReviewGitHubThread.canMove]).
  ///
  /// It fails with [AgentException]: `notFound` for no such review, or no
  /// such thread as last read; `invalid` for a review of no PR; `failed` with
  /// GitHub's own words for what it refused, and for one it didn't answer; and
  /// `unavailable` with GitHub off on this server. An agent's process is
  /// refused before GitHub is asked anything.
  _ida.Future<_ibrtnyrs.ReviewGitHubThread> resolveThread(
    int pageId,
    int thread,
    bool resolved, {
    bool? onGitHubAlone,
  }) => caller.callServerEndpoint<_ibrtnyrs.ReviewGitHubThread>(
    'reviews',
    'resolveThread',
    {
      'pageId': pageId,
      'thread': thread,
      'resolved': resolved,
      'onGitHubAlone': onGitHubAlone,
    },
  );

  /// Your discard of the draft in note [note]'s thread of PR review
  /// [pageId] (S258): it never reaches GitHub. Returns its entry. An
  /// agent's process is refused.
  _ida.Future<_ie1o6zhp.PageEntry> discardDraft(
    int pageId,
    String note,
  ) => caller.callServerEndpoint<_ie1o6zhp.PageEntry>(
    'reviews',
    'discardDraft',
    {
      'pageId': pageId,
      'note': note,
    },
  );

  /// Post's sheet of PR review [pageId] (S258; github.md, Post shows what
  /// leaves), read again from GitHub as it opens: what it sends, in order,
  /// as whom, who GitHub notifies, and its stamp for [post]. An agent's
  /// process is refused.
  _ida.Future<_i3r5dunm.ReviewPostSheet> postSheet(int pageId) =>
      caller.callServerEndpoint<_i3r5dunm.ReviewPostSheet>(
        'reviews',
        'postSheet',
        {'pageId': pageId},
      );

  /// Post review of PR review [pageId] (S258; github.md, What Post sends),
  /// on your click on its sheet, with your [verdict] and [summary]: its
  /// sheet read again, nothing sent when it moved since [stamp]. Returns
  /// what it sent. An agent's process is refused.
  /// Posted, it empties the [box] its summary was written in (S748;
  /// `drafts.set`).
  _ida.Future<_iwiefbt8.ReviewPosted> post(
    int pageId,
    _icv3t28p.ReviewVerdict verdict,
    String summary,
    String stamp, {
    _isp1h15t.DraftPlace? box,
  }) => caller.callServerEndpoint<_iwiefbt8.ReviewPosted>(
    'reviews',
    'post',
    {
      'pageId': pageId,
      'verdict': verdict,
      'summary': summary,
      'stamp': stamp,
      'box': box,
    },
  );
}

/// The roles a new chat can start in, for New chat's role chip (SPEC §19),
/// and Roles and teams (S101; agents.md, Templates): roles and team
/// templates in two places, a project's own, in its repository, and yours
/// everywhere, in Ruddr's folder. A call given a project reads that
/// project's own first, its own taking the place of yours of the same name.
/// {@category Endpoint}
class EndpointRoles extends _isc.EndpointRef {
  EndpointRoles(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'roles';

  /// Every role, by name, read now, each model by its name as a chat's card
  /// shows it (S98; ModelLists.nameOf): yours, and with [projectId] that
  /// project's own too, the one of yours each replaces marked so.
  _ida.Future<List<_ikkvequ9.AgentRole>> list({int? projectId}) =>
      caller.callServerEndpoint<List<_ikkvequ9.AgentRole>>(
        'roles',
        'list',
        {'projectId': projectId},
      );

  /// Tells when to read [list], [role] and [teams] again (A569): at first,
  /// then each time the file of a role or a team template of yours, or with
  /// [projectId] of that project's own, was written, came or went, whoever
  /// wrote it.
  _ida.Stream<_igwf4506.RolesEvent> watch({int? projectId}) =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_igwf4506.RolesEvent>,
        _igwf4506.RolesEvent
      >(
        'roles',
        'watch',
        {'projectId': projectId},
        {},
      );

  /// Role [name] of [place], its body whole, as Roles and teams edits it;
  /// [projectId] names the project for its own.
  _ida.Future<_i0b319y5.RoleTemplate> role(
    String name,
    _i6uio0ia.TemplatePlace place, {
    int? projectId,
  }) => caller.callServerEndpoint<_i0b319y5.RoleTemplate>(
    'roles',
    'role',
    {
      'name': name,
      'place': place,
      'projectId': projectId,
    },
  );

  /// Writes [template] where its role's place says, a new role or one
  /// changed; its instructions reach who runs in the role at their next
  /// launch. Returns it as its file holds it now. One read before its file
  /// changed is refused, `changed`, and nothing is written (A569).
  _ida.Future<_i0b319y5.RoleTemplate> save(
    _i0b319y5.RoleTemplate template, {
    int? projectId,
  }) => caller.callServerEndpoint<_i0b319y5.RoleTemplate>(
    'roles',
    'save',
    {
      'template': template,
      'projectId': projectId,
    },
  );

  /// Moves role [name] of project [projectId] from [from] to [to], its
  /// file with it (agents.md, A role: the chip that moves it).
  _ida.Future<_i0b319y5.RoleTemplate> move(
    String name,
    _i6uio0ia.TemplatePlace from,
    _i6uio0ia.TemplatePlace to,
    int projectId,
  ) => caller.callServerEndpoint<_i0b319y5.RoleTemplate>(
    'roles',
    'move',
    {
      'name': name,
      'from': from,
      'to': to,
      'projectId': projectId,
    },
  );

  /// Every team template, by name, as [list] lists the roles, each agent's
  /// model by its name as [list] gives a role's (S109), by the list of the
  /// agent it runs on, its own or its role's; its file kept as it is.
  _ida.Future<List<_iw9hxjwp.TeamTemplate>> teams({int? projectId}) =>
      caller.callServerEndpoint<List<_iw9hxjwp.TeamTemplate>>(
        'roles',
        'teams',
        {'projectId': projectId},
      );

  /// Writes [template] where its place says, as it comes. Returns it as
  /// its file holds it now, each model by its name, as [teams] gives it.
  /// One read before its file changed is refused, as [save] refuses a role.
  _ida.Future<_iw9hxjwp.TeamTemplate> saveTeam(
    _iw9hxjwp.TeamTemplate template, {
    int? projectId,
  }) => caller.callServerEndpoint<_iw9hxjwp.TeamTemplate>(
    'roles',
    'saveTeam',
    {
      'template': template,
      'projectId': projectId,
    },
  );

  /// Moves team template [name] of project [projectId] from [from] to
  /// [to], its file with it; returns it, each model by its name, as
  /// [teams] gives it.
  _ida.Future<_iw9hxjwp.TeamTemplate> moveTeam(
    String name,
    _i6uio0ia.TemplatePlace from,
    _i6uio0ia.TemplatePlace to,
    int projectId,
  ) => caller.callServerEndpoint<_iw9hxjwp.TeamTemplate>(
    'roles',
    'moveTeam',
    {
      'name': name,
      'from': from,
      'to': to,
      'projectId': projectId,
    },
  );

  /// Save as a template (S101; agents.md, A chat's menu): writes coordinator
  /// chat [coordinatorChatId]'s team as template [name] in [place], its
  /// project's own or yours: its coordinator's role and what it runs on,
  /// and each member that hasn't ended, with a role, by its name, its role
  /// and what it runs on. Returns it as its file holds it now, each model
  /// by its name, as [teams] gives it.
  _ida.Future<_iw9hxjwp.TeamTemplate> saveTeamFrom(
    int coordinatorChatId,
    String name,
    _i6uio0ia.TemplatePlace place,
  ) => caller.callServerEndpoint<_iw9hxjwp.TeamTemplate>(
    'roles',
    'saveTeamFrom',
    {
      'coordinatorChatId': coordinatorChatId,
      'name': name,
      'place': place,
    },
  );
}

/// The routines agents set (S682; routines.md): the app follows a
/// project's, and those that go with a chat, switches one off and on, and
/// deletes it, with its Undo; the agents' CLI, `ruddr routine`, sets,
/// lists, switches and drops its own chat's, each call carrying the calling
/// agent's token, from its RUDDR_TOKEN, and returning the CLI's lines.
/// Nothing in the app sets one. Errors are [AgentException]s; a token of no
/// live chat is `unauthorized`.
/// {@category Endpoint}
class EndpointRoutines extends _isc.EndpointRef {
  EndpointRoutines(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'routines';

  /// Project [projectId]'s routines, those of the chats in no project for
  /// none: all of them first, then each that changed ([Routines.watch]).
  _ida.Stream<_inof49xz.RoutinesEvent> watch(int? projectId) =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_inof49xz.RoutinesEvent>,
        _inof49xz.RoutinesEvent
      >(
        'routines',
        'watch',
        {'projectId': projectId},
        {},
      );

  /// The routines that go with chat [chatId] as it's deleted, its members'
  /// and an archived one's too: all of them first, then each that changed
  /// ([Routines.watchWith]; S745).
  _ida.Stream<_inof49xz.RoutinesEvent> watchWith(int chatId) =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_inof49xz.RoutinesEvent>,
        _inof49xz.RoutinesEvent
      >(
        'routines',
        'watchWith',
        {'chatId': chatId},
        {},
      );

  /// Its switch: turns routine [id] on, from its next time on, or off
  /// ([Routines.setActive]). Yours alone.
  _ida.Future<void> setActive(
    int id,
    bool active,
  ) => caller.callServerEndpoint<void>(
    'routines',
    'setActive',
    {
      'id': id,
      'active': active,
    },
  );

  /// Deletes routine [id] ([Routines.delete]). Yours alone.
  _ida.Future<void> delete(int id) => caller.callServerEndpoint<void>(
    'routines',
    'delete',
    {'id': id},
  );

  /// Undo of its Delete: routine [id] as it was ([Routines.undelete]).
  /// Yours alone.
  _ida.Future<void> undelete(int id) => caller.callServerEndpoint<void>(
    'routines',
    'undelete',
    {'id': id},
  );

  /// `ruddr routine set <name> --cron "<cron>"` ([Routines.set]), each run
  /// starting its chat fresh first with [startsFresh], its `--fresh`
  /// (S705); null, as a CLI before it sends none, for one that goes on.
  _ida.Future<String> set(
    String token,
    String name,
    String cron,
    String instructions, {
    bool? startsFresh,
  }) => caller.callServerEndpoint<String>(
    'routines',
    'set',
    {
      'token': token,
      'name': name,
      'cron': cron,
      'instructions': instructions,
      'startsFresh': startsFresh,
    },
  );

  /// `ruddr routine ls` ([Routines.list]).
  _ida.Future<String> list(String token) => caller.callServerEndpoint<String>(
    'routines',
    'list',
    {'token': token},
  );

  /// `ruddr routine on <name>` and `off <name>` ([Routines.turn]).
  _ida.Future<String> turn(
    String token,
    String name,
    bool on,
  ) => caller.callServerEndpoint<String>(
    'routines',
    'turn',
    {
      'token': token,
      'name': name,
      'on': on,
    },
  );

  /// `ruddr routine drop <name>` ([Routines.drop]).
  _ida.Future<String> drop(
    String token,
    String name,
  ) => caller.callServerEndpoint<String>(
    'routines',
    'drop',
    {
      'token': token,
      'name': name,
    },
  );
}

/// `ruddr rows` (S372; checks.md, 1 · A settled rule stays open until it's
/// built): the settled rules of the caller's team's project as rows. Each
/// call carries the calling agent's token, from its RUDDR_TOKEN, and
/// returns the CLI's line. Errors are [AgentException]s, as [RuleRows]
/// says.
/// {@category Endpoint}
class EndpointRows extends _isc.EndpointRef {
  EndpointRows(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'rows';

  /// `ruddr rows add <doc>`, its table [table] piped in ([RuleRows.add]).
  _ida.Future<String> add(
    String token,
    String doc,
    String table,
  ) => caller.callServerEndpoint<String>(
    'rows',
    'add',
    {
      'token': token,
      'doc': doc,
      'table': table,
    },
  );

  /// `ruddr rows mark <row> <status>`, its evidence [evidence] piped in
  /// ([RuleRows.mark]).
  _ida.Future<String> mark(
    String token,
    String row,
    String status,
    String evidence,
  ) => caller.callServerEndpoint<String>(
    'rows',
    'mark',
    {
      'token': token,
      'row': row,
      'status': status,
      'evidence': evidence,
    },
  );

  /// `ruddr rows ls [<doc>]` ([RuleRows.list]).
  _ida.Future<String> list(
    String token,
    String? doc,
  ) => caller.callServerEndpoint<String>(
    'rows',
    'list',
    {
      'token': token,
      'doc': doc,
    },
  );
}

/// Your star for Ruddr on GitHub (S642; stars.md): whether the app may ask
/// you for it, the star itself, and the ask's end. A star is the one write
/// to GitHub as you outside Post (stars.md, What it writes).
/// {@category Endpoint}
class EndpointStar extends _isc.EndpointRef {
  EndpointStar(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'star';

  /// Whether Ruddr asks you for a star now, then again at each change.
  _ida.Stream<_ikzj2txl.StarAsk> watch() =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_ikzj2txl.StarAsk>,
        _ikzj2txl.StarAsk
      >(
        'star',
        'watch',
        {},
        {},
      );

  /// Stars Ruddr as the login this machine's `gh` has, by your click: what
  /// came of it. Starred once, it's never asked again.
  ///
  /// Throws [AgentException] `unavailable` while GitHub can't be reached or
  /// its rate limit holds the call: nothing went, and the ask stands.
  _ida.Future<_irnju2ps.StarOutcome> give() =>
      caller.callServerEndpoint<_irnju2ps.StarOutcome>(
        'star',
        'give',
        {},
      );

  /// Ends the ask for good, by its card's ✕ or once its button opened
  /// Ruddr's page on GitHub: kept by the server, so a reinstalled app
  /// doesn't ask again.
  _ida.Future<void> close() => caller.callServerEndpoint<void>(
    'star',
    'close',
    {},
  );
}

/// The chats' state (quiet.md, The state; design page 8; SPEC §20): the
/// agents' CLI writes its items, sets and drops its blocks, answers your
/// questions on them and reads it back, each call carrying the calling
/// agent's token, from its RUDDR_TOKEN, and acting in that chat; the app
/// follows a chat's state, asks on its blocks and marks what it showed
/// you. Errors are [AgentException]s; a token of no live chat is
/// `unauthorized`. Since round 3 (S367; state-r3/p1 A), a team's chat's
/// agent writes its headline alone, Ruddr its items from its units: its
/// `setBlock` of any other block, `item`, `next`, `done` and `drop` are
/// `invalid`, saying so.
/// {@category Endpoint}
class EndpointState extends _isc.EndpointRef {
  EndpointState(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'state';

  /// `ruddr state set`: a new version of the caller's block [block] from
  /// [markdown], its first line the block's new line; a first write names
  /// its [title], and [who] replaces the members on it. Returns the CLI's
  /// line, as `s24 · v5`.
  _ida.Future<String> setBlock(
    String token,
    String block,
    String? title,
    List<String>? who,
    String markdown,
  ) => caller.callServerEndpoint<String>(
    'state',
    'setBlock',
    {
      'token': token,
      'block': block,
      'title': title,
      'who': who,
      'markdown': markdown,
    },
  );

  /// `ruddr state item`: a new version of the caller's item [block] from
  /// [markdown], in progress: a [kind] feature or fix named [title], with
  /// no steps or stage; [who] replaces the members on it, and it waits on
  /// decision [waits], as `sync/p3`. A later write leaves out what stays.
  /// Returns the CLI's line, as `conflict · v6`.
  _ida.Future<String> item(
    String token,
    String block,
    _iiiwo13z.StateItemKind? kind,
    String? title,
    List<String>? who,
    String? waits,
    String markdown,
  ) => caller.callServerEndpoint<String>(
    'state',
    'item',
    {
      'token': token,
      'block': block,
      'kind': kind,
      'title': title,
      'who': who,
      'waits': waits,
      'markdown': markdown,
    },
  );

  /// `ruddr state done`: moves the caller's feature or fix [block] to done
  /// with its last [line]. Returns the CLI's line, as `retry · done`.
  _ida.Future<String> done(
    String token,
    String block,
    String line,
  ) => caller.callServerEndpoint<String>(
    'state',
    'done',
    {
      'token': token,
      'block': block,
      'line': line,
    },
  );

  /// `ruddr state next`: puts the caller's item [block] up next, a [kind]
  /// feature or fix named [title], with its [line]. Returns the CLI's
  /// line, as `schema · next`.
  _ida.Future<String> next(
    String token,
    String block,
    _iiiwo13z.StateItemKind kind,
    String title,
    String line,
  ) => caller.callServerEndpoint<String>(
    'state',
    'next',
    {
      'token': token,
      'block': block,
      'kind': kind,
      'title': title,
      'line': line,
    },
  );

  /// `ruddr state fact`: sets the caller's fact [block] of the routine,
  /// its [label] and its [value]. Returns the CLI's line, as
  /// `release · v3`.
  _ida.Future<String> fact(
    String token,
    String block,
    String label,
    String value,
  ) => caller.callServerEndpoint<String>(
    'state',
    'fact',
    {
      'token': token,
      'block': block,
      'label': label,
      'value': value,
    },
  );

  /// `ruddr state flag`: flags nothing since round 3 (S367; state-r3/p4
  /// A), and says flags are retired, as an `invalid` [AgentException].
  _ida.Future<String> flag(
    String token,
    String block,
    String title,
    String line,
  ) => caller.callServerEndpoint<String>(
    'state',
    'flag',
    {
      'token': token,
      'block': block,
      'title': title,
      'line': line,
    },
  );

  /// `ruddr state drop`: drops the caller's block [block] with its last
  /// [line], under Done until you clear it; a fact or a flag goes out of
  /// the panel, and needs no [line]. Returns the CLI's line, as
  /// `s24 · dropped`.
  _ida.Future<String> drop(
    String token,
    String block,
    String? line,
  ) => caller.callServerEndpoint<String>(
    'state',
    'drop',
    {
      'token': token,
      'block': block,
      'line': line,
    },
  );

  /// `ruddr state show`: the caller's chat's state, printed back.
  _ida.Future<String> show(String token) => caller.callServerEndpoint<String>(
    'state',
    'show',
    {'token': token},
  );

  /// `ruddr state reply`: answers question [question], as q1, on the
  /// caller's block [block] with [markdown]. Returns the CLI's line, as
  /// `s24 · q2`.
  _ida.Future<String> reply(
    String token,
    String block,
    String question,
    String markdown,
  ) => caller.callServerEndpoint<String>(
    'state',
    'reply',
    {
      'token': token,
      'block': block,
      'question': question,
      'markdown': markdown,
    },
  );

  /// Your question [text] on chat [chatId]'s block [block], typed into its
  /// agent; [watch] tells the block with it. Its [images] are kept with
  /// the chat's, as a note's are (S192); an app built before S192 calls
  /// without them. Its [chips] reach its agent in that agent's own form
  /// (S757); an app built before S757 calls without them, and its words go
  /// as they are. Returns the entry. With [sendId], the app's id for it,
  /// it's taken once (S497): a call of an id taken before writes nothing,
  /// and is answered with that one's entry, as a note's is (S491); an app
  /// built before S497 calls without. An agent's process is refused (§20,
  /// Only the app speaks for you).
  /// Taken, it empties the [box] it was written in (S748; `drafts.set`).
  _ida.Future<_iyz7kafe.StateEntry> ask(
    int chatId,
    String block,
    String text, {
    List<_invvmr0o.ChatImage>? images,
    List<_ib9qcymk.MessageChip>? chips,
    String? sendId,
    _isp1h15t.DraftPlace? box,
  }) => caller.callServerEndpoint<_iyz7kafe.StateEntry>(
    'state',
    'ask',
    {
      'chatId': chatId,
      'block': block,
      'text': text,
      'images': images,
      'chips': chips,
      'sendId': sendId,
      'box': box,
    },
  );

  /// Chat [chatId]'s state: a snapshot of its items, each with what
  /// changed on it since you read it, and of when you last read it whole,
  /// then each item changed or read, each one gone and each move of the
  /// mark. Each item as a chat's model holds it, [block] reading one
  /// whole (S193).
  _ida.Stream<_ieslcmdk.StateEvent> watch(int chatId) =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_ieslcmdk.StateEvent>,
        _ieslcmdk.StateEvent
      >(
        'state',
        'watch',
        {'chatId': chatId},
        {},
      );

  /// Chat [chatId]'s block [block] whole (S154): every line and its
  /// thread, read as the State panel opens it; a chat's model holds its
  /// newest line alone. `notFound` for no such block.
  _ida.Future<_igmdkhzp.StateBlockView> block(
    int chatId,
    String block,
  ) => caller.callServerEndpoint<_igmdkhzp.StateBlockView>(
    'state',
    'block',
    {
      'chatId': chatId,
      'block': block,
    },
  );

  /// The units of the last week that chat [chatId]'s state left out, for an
  /// app that takes the recent ones alone (S924; `chats.watchModels`,
  /// `recentUnits`): each with its steps, as its state's are, in the order
  /// they were added. Asked as the State panel opens, where the state says
  /// there are any ([ChatState.earlierUnits]). One the state held may be
  /// among them, its day over since; none for a chat with no team.
  _ida.Future<List<_i2ftf95l.StateUnit>> earlierUnits(int chatId) =>
      caller.callServerEndpoint<List<_i2ftf95l.StateUnit>>(
        'state',
        'earlierUnits',
        {'chatId': chatId},
      );

  /// Mark all read: marks chat [chatId]'s state read up to [at], the time
  /// of the newest version the app showed you, as [watch] gave it, on every
  /// device; never moved back. With [opened], an app's call from before
  /// S102 as the state opens or the chat's first shows in it, it's also a
  /// time you opened it (S87; `ruddr savings`); an app built before
  /// [opened] calls without it, and logs no open. Without it, the items
  /// it reads count in the chat's latest open ([StateEndpoint.opened]).
  _ida.Future<void> seen(
    int chatId,
    DateTime at, {
    bool? opened,
  }) => caller.callServerEndpoint<void>(
    'state',
    'seen',
    {
      'chatId': chatId,
      'at': at,
      'opened': opened,
    },
  );

  /// Chat [chatId]'s state opened, as its panel opens (S102; state.md,
  /// Reading what's new): a time you opened it (S87; `ruddr savings`),
  /// which reads nothing; the items you read after it, by ✓, a rest, a
  /// click or Mark all read, count as read in it until the next.
  _ida.Future<void> opened(int chatId) => caller.callServerEndpoint<void>(
    'state',
    'opened',
    {'chatId': chatId},
  );

  /// Reads chat [chatId]'s item [block] up to [version], the version the
  /// app showed you, by ✓ on its row, a rest on it or a click on it, on
  /// every device; never moved back. One done and read in a chat with no
  /// team leaves the list, its history kept (S367): a second read marks
  /// nothing more. Errors are [AgentException]s: `notFound` for no such
  /// item, or a [version] it doesn't have.
  _ida.Future<void> read(
    int chatId,
    String block,
    int version,
  ) => caller.callServerEndpoint<void>(
    'state',
    'read',
    {
      'chatId': chatId,
      'block': block,
      'version': version,
    },
  );

  /// You closed chat [chatId]'s State panel at [at], on this device (S367;
  /// state.md, Today and Next: a dashed line marks it, on either device):
  /// kept for every device, never moved back, and told to [watch]'s
  /// watchers as it moves.
  _ida.Future<void> closed(
    int chatId,
    DateTime at,
  ) => caller.callServerEndpoint<void>(
    'state',
    'closed',
    {
      'chatId': chatId,
      'at': at,
    },
  );
}

/// The agents' CLI, `ruddr agent` and `ruddr worktree` (SPEC §20): each
/// call carries the calling agent's token, from its RUDDR_TOKEN, and acts
/// in that chat's team. Errors are [AgentException]s; a token of no live
/// chat is `unauthorized`.
/// {@category Endpoint}
class EndpointTeam extends _isc.EndpointRef {
  EndpointTeam(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'team';

  /// Starts a member in [role] with [task] as its first message, named
  /// [name] or after the role, in the worktree of [worktree] if given, on
  /// [model] and [effort] if given, else its role's (L351). Returns the
  /// CLI's line, its name and its chat ([startedLine]), or that it waits, as
  /// all is paused ([startWaitsLine]; S696), and what it runs on where its
  /// role's agent isn't here (A652).
  _ida.Future<String> start(
    String token,
    String role,
    String? name,
    String? worktree,
    String task, {
    String? model,
    String? effort,
  }) => caller.callServerEndpoint<String>(
    'team',
    'start',
    {
      'token': token,
      'role': role,
      'name': name,
      'worktree': worktree,
      'task': task,
      'model': model,
      'effort': effort,
    },
  );

  /// `ruddr agent start` with `--session`, `--name`, and `--agent` (or
  /// `--codex`) or `--stop` when given: brings [sessionId], of [kind], in
  /// as a member of the caller's team, named [name] in [role] (S54).
  /// Returns the CLI's line, once hc runs its agent (S693), whose chat tells
  /// the rest: `starting <name>, chat <id>`,
  /// `<name> is in already, chat <id>` or `replayed <name>, chat <id>`; or,
  /// for a session that ran nowhere, that it's in at rest ([restsLine];
  /// S944).
  _ida.Future<String> bringIn(
    String token,
    String role,
    String name,
    String sessionId,
    _ik4xnqtv.AgentKind kind,
    bool stop,
  ) => caller.callServerEndpoint<String>(
    'team',
    'bringIn',
    {
      'token': token,
      'role': role,
      'name': name,
      'sessionId': sessionId,
      'kind': kind,
      'stop': stop,
    },
  );

  /// `ruddr agent found` (S565): what the caller's project's Bring in
  /// shows, its sessions by repository (TeamService.foundOf). Returns the
  /// CLI's lines ([foundLines]).
  _ida.Future<String> found(String token) => caller.callServerEndpoint<String>(
    'team',
    'found',
    {'token': token},
  );

  /// `ruddr agent bring` (S565): brings [sessionId], one the caller's
  /// project's Bring in lists, in as a chat of its own, the app's way,
  /// named [name] when given (TeamService.bringFound). Returns the CLI's
  /// line, how it's coming too ([broughtLine]).
  _ida.Future<String> bring(
    String token,
    String sessionId,
    String? name,
  ) => caller.callServerEndpoint<String>(
    'team',
    'bring',
    {
      'token': token,
      'sessionId': sessionId,
      'name': name,
    },
  );

  /// Types [text] into the agent of the team's [name], or of any chat by
  /// its number, as `chat:5` (S68), as from the caller. Returns the CLI's
  /// line, that name and its chat, and what the message waits for where
  /// nobody reads it yet ([sentLine]).
  _ida.Future<String> send(
    String token,
    String name,
    String text,
  ) => caller.callServerEndpoint<String>(
    'team',
    'send',
    {
      'token': token,
      'name': name,
      'text': text,
    },
  );

  /// `ruddr agent deny`: denies the caller's member [name]'s Allow?
  /// [approvalId] with [reason] (S55). Returns the CLI's line
  /// ([MemberAnswers.deny]).
  _ida.Future<String> deny(
    String token,
    String name,
    String approvalId,
    String reason,
  ) => caller.callServerEndpoint<String>(
    'team',
    'deny',
    {
      'token': token,
      'name': name,
      'approvalId': approvalId,
      'reason': reason,
    },
  );

  /// `ruddr agent forward`: puts the caller's member [name]'s Allow? or
  /// stop [item] in Needs you with [note] (S55). Returns the CLI's line
  /// ([MemberAnswers.forward]).
  _ida.Future<String> forward(
    String token,
    String name,
    String item,
    String note,
  ) => caller.callServerEndpoint<String>(
    'team',
    'forward',
    {
      'token': token,
      'name': name,
      'item': item,
      'note': note,
    },
  );

  /// The caller's team, and what each is doing: with each member's unit in
  /// hand, its queue and its context (S79; Units.withWork).
  _ida.Future<List<_iliqunfn.TeamMemberView>> list(String token) =>
      caller.callServerEndpoint<List<_iliqunfn.TeamMemberView>>(
        'team',
        'list',
        {'token': token},
      );

  /// `ruddr team check` (agents-cli/p1 2): after an edit of `team.yaml`
  /// or a role, each member's lane and reviewer as they read now, with
  /// where they come from; refused, naming each file it can't read
  /// (Units.checkTeam).
  _ida.Future<String> check(String token) => caller.callServerEndpoint<String>(
    'team',
    'check',
    {'token': token},
  );

  /// `ruddr agent peek`: the caller's member [name]'s last lines, as its
  /// terminal shows them now, under a line naming it, its state, its unit
  /// in hand and its shells running (L350; Units.peek), so no agent
  /// reaches into hc.
  _ida.Future<String> peek(
    String token,
    String name,
  ) => caller.callServerEndpoint<String>(
    'team',
    'peek',
    {
      'token': token,
      'name': name,
    },
  );

  /// Stops the caller's member [name]; false when it had ended.
  _ida.Future<bool> stop(
    String token,
    String name,
  ) => caller.callServerEndpoint<bool>(
    'team',
    'stop',
    {
      'token': token,
      'name': name,
    },
  );

  /// `ruddr agent detach`: makes the caller's member [name]'s chat a chat
  /// of its own, in its own folder's project (S67). Returns the CLI's
  /// line, as `detached review, chat 18`.
  _ida.Future<String> detach(
    String token,
    String name,
  ) => caller.callServerEndpoint<String>(
    'team',
    'detach',
    {
      'token': token,
      'name': name,
    },
  );

  /// `ruddr agent fresh`: starts the caller's member [name] fresh (S101),
  /// a new session in its chat from its role's instructions alone, its
  /// earlier session kept. Returns the CLI's line, as `started review
  /// fresh, chat 18`.
  _ida.Future<String> fresh(
    String token,
    String name,
  ) => caller.callServerEndpoint<String>(
    'team',
    'fresh',
    {
      'token': token,
      'name': name,
    },
  );

  /// `ruddr agent compact`: compacts the caller's member [name] at its
  /// turn's end, keeping [focus] (S165), what comes for it once its
  /// `/compact` is typed going in after (S296); no agent compacts itself
  /// (S175), so a member's call, or one with no [name], is refused.
  /// Returns the CLI's line, as `review compacts at its turn's end, chat
  /// 18` (TeamService.compact).
  _ida.Future<String> compact(
    String token,
    String? name,
    String focus,
  ) => caller.callServerEndpoint<String>(
    'team',
    'compact',
    {
      'token': token,
      'name': name,
      'focus': focus,
    },
  );

  /// `ruddr agent role`: gives the caller's member [name] [role] (S133),
  /// which its agent takes at its next idle moment, relaunched on its own
  /// session, model and effort. Returns the CLI's line, as `parser takes
  /// reviewer at its next idle moment, chat 18`.
  _ida.Future<String> role(
    String token,
    String name,
    String role,
  ) => caller.callServerEndpoint<String>(
    'team',
    'role',
    {
      'token': token,
      'name': name,
      'role': role,
    },
  );

  /// `ruddr agent pick`: has the caller's member [name] run on [model], by
  /// its name in its agent's list, at [effort], or at its own effort when
  /// that's left out (L213), as the owner's pick on its card does. Returns
  /// the CLI's line, as `reviewer runs on sol · xhigh from its next idle
  /// moment, chat 18`.
  _ida.Future<String> pick(
    String token,
    String name,
    String model,
    String? effort,
  ) => caller.callServerEndpoint<String>(
    'team',
    'pick',
    {
      'token': token,
      'name': name,
      'model': model,
      'effort': effort,
    },
  );

  /// `ruddr agent pick --subscription`: moves the caller's member [name]
  /// to [subscription], by its name as Machine lists it, at its next rest
  /// (S221), as the owner's pick on its card does. Returns the CLI's line,
  /// as `reviewer moves to Second at its next rest, chat 18`.
  _ida.Future<String> pickSubscription(
    String token,
    String name,
    String subscription,
  ) => caller.callServerEndpoint<String>(
    'team',
    'pickSubscription',
    {
      'token': token,
      'name': name,
      'subscription': subscription,
    },
  );

  /// `ruddr agent pick --subscription --pin`: moves the caller's member
  /// [name] to [subscription], as [pickSubscription] does, and pins it
  /// there (S777), as the owner's pin on its card does; one there already
  /// is only pinned. Returns the CLI's line, as `reviewer moves to Second
  /// at its next rest, pinned there, chat 18`, or `reviewer is pinned to
  /// Second, chat 18`.
  _ida.Future<String> pinSubscription(
    String token,
    String name,
    String subscription,
  ) => caller.callServerEndpoint<String>(
    'team',
    'pinSubscription',
    {
      'token': token,
      'name': name,
      'subscription': subscription,
    },
  );

  /// `ruddr agent pick --no-pin`: unpins the caller's member [name] from
  /// its subscription, moving nothing (S777). Returns the CLI's line, as
  /// `reviewer is unpinned from Second, chat 18`.
  _ida.Future<String> unpinSubscription(
    String token,
    String name,
  ) => caller.callServerEndpoint<String>(
    'team',
    'unpinSubscription',
    {
      'token': token,
      'name': name,
    },
  );

  /// `ruddr agent pick --agent`: moves the caller's member [name] to
  /// [agent], `codex`, with its next message, on [model] and [effort], each
  /// the server's choice when left out (S650), as the owner's pick on its
  /// card does. Returns the CLI's line, as `reviewer moves to Codex · sol ·
  /// high with its next message, chat 18`.
  _ida.Future<String> pickAgent(
    String token,
    String name,
    String agent,
    String? model,
    String? effort,
  ) => caller.callServerEndpoint<String>(
    'team',
    'pickAgent',
    {
      'token': token,
      'name': name,
      'agent': agent,
      'model': model,
      'effort': effort,
    },
  );

  /// The worktree of [branch] beside the caller's repository, made when
  /// missing. Returns its path.
  _ida.Future<String> addWorktree(
    String token,
    String branch,
  ) => caller.callServerEndpoint<String>(
    'team',
    'addWorktree',
    {
      'token': token,
      'branch': branch,
    },
  );
}

/// A chat's own terminals (S378; terminal.md, *A chat's own terminals*):
/// login shells of yours in hc, each its team's, listed with what hc
/// reports of them. Errors are [AgentException]s.
/// {@category Endpoint}
class EndpointTerminals extends _isc.EndpointRef {
  EndpointTerminals(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'terminals';

  /// Chat [chatId]'s terminals, its team's: a member's chat lists its
  /// coordinator's. All of them first, then all of them again each time
  /// that changes.
  _ida.Stream<_ixcjudou.TerminalsEvent> watch(int chatId) =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_ixcjudou.TerminalsEvent>,
        _ixcjudou.TerminalsEvent
      >(
        'terminals',
        'watch',
        {'chatId': chatId},
        {},
      );

  /// Project [projectId]'s terminals, every chat's of it, by chat, as
  /// [watch] gives a chat's: a chat with none has none listed.
  _ida.Stream<_ixcjudou.TerminalsEvent> watchProject(int projectId) =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_ixcjudou.TerminalsEvent>,
        _ixcjudou.TerminalsEvent
      >(
        'terminals',
        'watchProject',
        {'projectId': projectId},
        {},
      );

  /// Starts a terminal of yours from chat [chatId]: your login shell, its
  /// team's, in the team's chat's folder. Returns it as hc started it.
  /// Yours alone: an agent's process is refused (§20, Only the app speaks
  /// for you).
  _ida.Future<_izufifmg.ChatTerminal> open(int chatId) =>
      caller.callServerEndpoint<_izufifmg.ChatTerminal>(
        'terminals',
        'open',
        {'chatId': chatId},
      );

  /// The terminal of yours at [address], as `agents.sizedTerminal` streams
  /// an agent's: sized to the narrowest view open on it, typed into with
  /// the bytes [view] types, through that one sizer, and never narrow, as
  /// no reader watches it. One whose shell ended gives its last screen,
  /// then its end. Opening and closing it marks it seen, for every device.
  /// Only the app watches and types: an agent's process is refused.
  _ida.Stream<_i5kpgm5v.TerminalEvent> view(
    String address,
    _ida.Stream<_iq66cojg.TerminalView> view,
  ) =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_i5kpgm5v.TerminalEvent>,
        _i5kpgm5v.TerminalEvent
      >(
        'terminals',
        'view',
        {'address': address},
        {'view': view},
      );

  /// A tab's ×: stops the terminal of yours at [address] and removes it,
  /// or removes it once its shell ended. Yours alone: an agent's process
  /// is refused.
  _ida.Future<void> end(String address) => caller.callServerEndpoint<void>(
    'terminals',
    'end',
    {'address': address},
  );
}

/// A chat's threads (S94; docs/features/threads.md): the app follows a
/// chat's threads, reads their pages, starts them, writes in them, resolves
/// and reads them; the agents' CLI opens, answers and resolves its own
/// chat's, each call carrying the calling agent's token, from its
/// RUDDR_TOKEN. Errors are [AgentException]s; a token of no live chat is
/// `unauthorized`.
/// {@category Endpoint}
class EndpointThreads extends _isc.EndpointRef {
  EndpointThreads(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'threads';

  /// Chat [chatId]'s threads, in the order they were started, then each
  /// change to one, a new one included.
  _ida.Stream<_ijywb9rf.ThreadEvent> watch(int chatId) =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_ijywb9rf.ThreadEvent>,
        _ijywb9rf.ThreadEvent
      >(
        'threads',
        'watch',
        {'chatId': chatId},
        {},
      );

  /// The page of thread [threadId]'s messages ending at the cursor
  /// [before], or its newest, as `chat.page` reads a chat's: the message it
  /// started from, yours, the turns they started and its agent's messages,
  /// each item marked with it.
  _ida.Future<_iddko62d.ChatPage> page(
    int threadId,
    String? before,
  ) => caller.callServerEndpoint<_iddko62d.ChatPage>(
    'threads',
    'page',
    {
      'threadId': threadId,
      'before': before,
    },
  );

  /// Starts a thread in chat [chatId] with your [text] and its [images],
  /// sent to its agent tagged with it, the chat's draft kept: from the
  /// chat's message [fromItem], by its item's id, else from nothing;
  /// titled [topic], else by your first words. Returns the thread. An
  /// agent's process is refused (§20, Only the app speaks for you). Its
  /// [chips] reach the agent in its own form (S230), as a message's do.
  /// On the [words] you selected in [fromItem] (S409; docs.md, A note on
  /// words), the thread keeps them and its agent is told them; null for
  /// the whole message, as an app built before S409 calls. With the app's
  /// [sendId] for it, it starts once, through a restart (S629): a start of
  /// an id sent before returns its thread, and the thread carries the id,
  /// on every event of it.
  /// Taken, it empties the [box] it was written in (S748; `drafts.set`).
  _ida.Future<_imjp6pcz.ChatThread> start(
    int chatId,
    String text, {
    String? topic,
    String? fromItem,
    List<_invvmr0o.ChatImage>? images,
    List<_ib9qcymk.MessageChip>? chips,
    _ix4mayzx.QuotedWords? words,
    String? sendId,
    _isp1h15t.DraftPlace? box,
  }) => caller.callServerEndpoint<_imjp6pcz.ChatThread>(
    'threads',
    'start',
    {
      'chatId': chatId,
      'text': text,
      'topic': topic,
      'fromItem': fromItem,
      'images': images,
      'chips': chips,
      'words': words,
      'sendId': sendId,
      'box': box,
    },
  );

  /// Your [text] and its [images] in thread [threadId], sent to its agent
  /// tagged with it, the chat's draft kept; a resolved thread opens again.
  /// Returns the thread. An agent's process is refused (§20). Its [chips]
  /// reach the agent in its own form (S230), as a message's do. With the
  /// app's [sendId] for it, it's typed once, through a restart (S301): a
  /// write of an id sent before types nothing, and returns the thread.
  /// Taken, it empties the [box] it was written in (S748; `drafts.set`).
  _ida.Future<_imjp6pcz.ChatThread> write(
    int threadId,
    String text, {
    List<_invvmr0o.ChatImage>? images,
    List<_ib9qcymk.MessageChip>? chips,
    String? sendId,
    _isp1h15t.DraftPlace? box,
  }) => caller.callServerEndpoint<_imjp6pcz.ChatThread>(
    'threads',
    'write',
    {
      'threadId': threadId,
      'text': text,
      'images': images,
      'chips': chips,
      'sendId': sendId,
      'box': box,
    },
  );

  /// Resolves thread [threadId]. Returns it. An agent's process is refused
  /// (§20). With the app's [sendId] for it, it's taken once, through a
  /// restart (S629): sent again, it changes nothing, the thread opened
  /// again since or not, and returns the thread.
  _ida.Future<_imjp6pcz.ChatThread> resolve(
    int threadId, {
    String? sendId,
  }) => caller.callServerEndpoint<_imjp6pcz.ChatThread>(
    'threads',
    'resolve',
    {
      'threadId': threadId,
      'sendId': sendId,
    },
  );

  /// Your read of thread [threadId], once the app showed it whole: its
  /// agent's messages up to [upTo], its `agentAt` as the app had drawn it,
  /// are no longer unread, and one that came since is still (S830); with
  /// none, as an app from before says, up to its latest. Returns it.
  /// An agent's process is refused (§20).
  _ida.Future<_imjp6pcz.ChatThread> read(
    int threadId, {
    DateTime? upTo,
  }) => caller.callServerEndpoint<_imjp6pcz.ChatThread>(
    'threads',
    'read',
    {
      'threadId': threadId,
      'upTo': upTo,
    },
  );

  /// Your [title] for thread [threadId]; blank, its first message's first
  /// words again (L165). Its watchers are told; its number, which its tag
  /// and its agent's calls name it by, stays. Returns it. An agent's
  /// process is refused (§20).
  _ida.Future<_imjp6pcz.ChatThread> retitle(
    int threadId,
    String title,
  ) => caller.callServerEndpoint<_imjp6pcz.ChatThread>(
    'threads',
    'retitle',
    {
      'threadId': threadId,
      'title': title,
    },
  );

  /// `ruddr thread open`: starts a thread on [topic] in the caller's chat,
  /// its first message [markdown]. Returns the CLI's line, as
  /// `t4 · the release notes`.
  _ida.Future<String> open(
    String token,
    String topic,
    String markdown,
  ) => caller.callServerEndpoint<String>(
    'threads',
    'open',
    {
      'token': token,
      'topic': topic,
      'markdown': markdown,
    },
  );

  /// `ruddr thread reply`: [markdown] in the caller's chat's [thread], as
  /// `t4`, outside the turn your message there started. Returns the CLI's
  /// line, as `t4 · replied`.
  _ida.Future<String> reply(
    String token,
    String thread,
    String markdown,
  ) => caller.callServerEndpoint<String>(
    'threads',
    'reply',
    {
      'token': token,
      'thread': thread,
      'markdown': markdown,
    },
  );

  /// `ruddr thread resolve`: resolves the caller's chat's [thread], as
  /// `t4`. Returns the CLI's line, as `t4 · resolved`.
  _ida.Future<String> resolveByAgent(
    String token,
    String thread,
  ) => caller.callServerEndpoint<String>(
    'threads',
    'resolveByAgent',
    {
      'token': token,
      'thread': thread,
    },
  );
}

/// `ruddr unit` (S79; design page 10, Through Ruddr): a coordinator's
/// units, their files and their handing on. Each call carries the calling
/// agent's token, from its RUDDR_TOKEN, and acts in that chat's team, and
/// returns the CLI's line. Errors are [AgentException]s, as [Units] says.
/// {@category Endpoint}
class EndpointUnits extends _isc.EndpointRef {
  EndpointUnits(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'units';

  /// `ruddr unit add <member>`, the brief [brief] piped in ([Units.add]);
  /// with [fix], `--fix`, a fix, else a feature (S102). A CLI from before
  /// it adds a feature.
  _ida.Future<String> add(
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
  }) => caller.callServerEndpoint<String>(
    'units',
    'add',
    {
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
    },
  );

  /// `ruddr unit move <unit>` ([Units.move]); with [out], `--out`, its
  /// land taken out of the queue (L276); with [review], `--review`, its
  /// review moved to that member (S395); with [over], `--over`, built
  /// over that unit, or none for `none` (L519). A CLI from before them
  /// moves.
  _ida.Future<String> move(
    String token,
    String unit,
    String? after,
    bool first,
    String? to, {
    bool? out,
    String? review,
    String? over,
  }) => caller.callServerEndpoint<String>(
    'units',
    'move',
    {
      'token': token,
      'unit': unit,
      'after': after,
      'first': first,
      'to': to,
      'out': out,
      'review': review,
      'over': over,
    },
  );

  /// `ruddr unit drop <unit>` ([Units.drop]); with [to], `--to`, the unit
  /// that takes over what others leave to it, or [unbuilt], `--unbuilt`, as
  /// that won't be built (S721). A CLI from before gives neither.
  _ida.Future<String> drop(
    String token,
    String unit, {
    String? to,
    bool? unbuilt,
  }) => caller.callServerEndpoint<String>(
    'units',
    'drop',
    {
      'token': token,
      'unit': unit,
      'to': to,
      'unbuilt': unbuilt,
    },
  );

  /// `ruddr unit hold <unit>…` ([Units.hold]); with [untilLand],
  /// `--until-land`, held until that unit lands (S428). A CLI from before
  /// it holds until released.
  _ida.Future<String> hold(
    String token,
    List<String> units, {
    String? untilLand,
  }) => caller.callServerEndpoint<String>(
    'units',
    'hold',
    {
      'token': token,
      'units': units,
      'untilLand': untilLand,
    },
  );

  /// `ruddr unit release <unit>…`, a parked one's repeat kept as a flag
  /// with [flag] ([Units.release]); a parked one's ruling the words
  /// [ruling] piped in, the settled decision [decision], `--decision`, or
  /// both (L205). A CLI from before them releases with none.
  _ida.Future<String> release(
    String token,
    List<String> units,
    bool flag, {
    String? ruling,
    String? decision,
  }) => caller.callServerEndpoint<String>(
    'units',
    'release',
    {
      'token': token,
      'units': units,
      'flag': flag,
      'ruling': ruling,
      'decision': decision,
    },
  );

  /// `ruddr unit answer <unit>`, the answer [text] piped in
  /// ([Units.answer]).
  _ida.Future<String> answer(
    String token,
    String unit,
    String text,
  ) => caller.callServerEndpoint<String>(
    'units',
    'answer',
    {
      'token': token,
      'unit': unit,
      'text': text,
    },
  );

  /// `ruddr unit show <unit>` ([Units.show]); with [notes], `--notes`, each
  /// step's text whole (S794). A CLI from before it prints them as before.
  _ida.Future<String> show(
    String token,
    String unit, {
    bool? notes,
  }) => caller.callServerEndpoint<String>(
    'units',
    'show',
    {
      'token': token,
      'unit': unit,
      'notes': notes,
    },
  );

  /// `ruddr team report [--since <since>]` ([Units.report]; S357).
  _ida.Future<String> report(
    String token,
    String? since,
  ) => caller.callServerEndpoint<String>(
    'units',
    'report',
    {
      'token': token,
      'since': since,
    },
  );

  /// `ruddr unit next` ([Units.next]).
  _ida.Future<String> next(String token) => caller.callServerEndpoint<String>(
    'units',
    'next',
    {'token': token},
  );

  /// `ruddr unit done <unit>`, its note [note] piped in ([Units.done]): with
  /// [patch], `--patch`, [report], `--report` (S794), or both, each an
  /// absolute path. A CLI from before S794 gives a patch alone.
  _ida.Future<String> done(
    String token,
    String unit,
    String? patch,
    String note, {
    String? report,
  }) => caller.callServerEndpoint<String>(
    'units',
    'done',
    {
      'token': token,
      'unit': unit,
      'patch': patch,
      'note': note,
      'report': report,
    },
  );

  /// `ruddr unit try <path>…`, [paths] the test files and folders as named
  /// from [folder], the one it's called from ([Tries.ask]; S679).
  _ida.Future<String> tryTests(
    String token,
    String folder,
    List<String> paths,
  ) => caller.callServerEndpoint<String>(
    'units',
    'tryTests',
    {
      'token': token,
      'folder': folder,
      'paths': paths,
    },
  );

  /// `ruddr unit try --drop <n>`, the caller's try [number] taken back
  /// ([Tries.drop]; L595).
  _ida.Future<String> dropTry(
    String token,
    String number,
  ) => caller.callServerEndpoint<String>(
    'units',
    'dropTry',
    {
      'token': token,
      'number': number,
    },
  );

  /// `ruddr unit try` with no tests, a coordinator's: its team's tries
  /// ([Tries.list]; S722).
  _ida.Future<String> listTries(String token) =>
      caller.callServerEndpoint<String>(
        'units',
        'listTries',
        {'token': token},
      );

  /// `ruddr unit try --first <n>`, try [number] of a coordinator's team moved
  /// to the front of its line ([Tries.first]; S722).
  _ida.Future<String> moveTry(
    String token,
    String number,
  ) => caller.callServerEndpoint<String>(
    'units',
    'moveTry',
    {
      'token': token,
      'number': number,
    },
  );

  /// `ruddr unit ask <unit>`, with `--block` [block], the question [text]
  /// piped in ([Units.ask]).
  _ida.Future<String> ask(
    String token,
    String unit,
    bool block,
    String text,
  ) => caller.callServerEndpoint<String>(
    'units',
    'ask',
    {
      'token': token,
      'unit': unit,
      'block': block,
      'text': text,
    },
  );

  /// `ruddr unit findings <unit>`, with `--repeats` [repeats], the findings
  /// [text] piped in ([Units.findings]).
  _ida.Future<String> findings(
    String token,
    String unit,
    bool repeats,
    String text,
  ) => caller.callServerEndpoint<String>(
    'units',
    'findings',
    {
      'token': token,
      'unit': unit,
      'repeats': repeats,
      'text': text,
    },
  );

  /// `ruddr unit pass <unit>`, its nits and flags the note [note] piped
  /// in, if any ([Units.pass]; S310), and with `--tests`, [tests], the
  /// absolute path of its reviewer's tests patch (S513). A CLI from before
  /// them passes with neither.
  _ida.Future<String> pass(
    String token,
    String unit, {
    String? note,
    String? tests,
  }) => caller.callServerEndpoint<String>(
    'units',
    'pass',
    {
      'token': token,
      'unit': unit,
      'note': note,
      'tests': tests,
    },
  );

  /// `ruddr unit pass <unit>… --in <name> --read <reviewer>`, [units] read by
  /// mail by [reader], which wait to land with [goesInWith], as `the seventh
  /// part`, their note [note] piped in, if any ([Units.passIn]; S1031).
  _ida.Future<String> passIn(
    String token,
    List<String> units,
    String goesInWith,
    String reader, {
    String? note,
  }) => caller.callServerEndpoint<String>(
    'units',
    'passIn',
    {
      'token': token,
      'units': units,
      'goesInWith': goesInWith,
      'reader': reader,
      'note': note,
    },
  );

  /// `ruddr unit land <unit>…`, the commits' messages [message] piped in
  /// ([Units.land], S80; S227), flags retired (S367); put next with
  /// [first], `--first` (S243), a base with a unit over it taken alone
  /// with [alone], `--alone` (L276), and by pull request with [pr], `--pr`
  /// (S425). A CLI from before them lands in its turn, refuses such a
  /// base, and lands by pull request as its place's settings say.
  _ida.Future<String> land(
    String token,
    List<String> units,
    String message, {
    bool? first,
    bool? alone,
    bool? pr,
  }) => caller.callServerEndpoint<String>(
    'units',
    'land',
    {
      'token': token,
      'units': units,
      'message': message,
      'first': first,
      'alone': alone,
      'pr': pr,
    },
  );

  /// `ruddr unit land --stop <unit>`, or `commit` or `nightly`, [named]
  /// ([Units.stopLand]; S905).
  _ida.Future<String> stopLand(
    String token,
    String named,
  ) => caller.callServerEndpoint<String>(
    'units',
    'stopLand',
    {
      'token': token,
      'named': named,
    },
  );

  /// `ruddr unit land --line <commit>`, [commit] as the repository of
  /// [folder], the one it's called from, names it, each unit's message
  /// [message] piped in ([Units.landLine]; S806), with the text of the file
  /// `--read` names, [reads], and with [dry], `--dry`, only what it lacks.
  _ida.Future<String> landLine(
    String token,
    String folder,
    String commit,
    String message, {
    String? reads,
    bool? dry,
  }) => caller.callServerEndpoint<String>(
    'units',
    'landLine',
    {
      'token': token,
      'folder': folder,
      'commit': commit,
      'message': message,
      'reads': reads,
      'dry': dry,
    },
  );

  /// `ruddr unit commit`, the commit's message [message] piped in
  /// ([Units.commit], S227), by pull request with [pr], `--pr` (S425); a
  /// CLI from before it, as its place's settings say.
  _ida.Future<String> commit(
    String token,
    String message, {
    bool? pr,
  }) => caller.callServerEndpoint<String>(
    'units',
    'commit',
    {
      'token': token,
      'message': message,
      'pr': pr,
    },
  );
}

/// `ruddr wake` (S157; protocol/p1 A): an agent's asks to be woken once a
/// land of its team's unit ends, another agent rests, or a set time comes
/// (S297). Each call carries the calling agent's token, from its
/// RUDDR_TOKEN, answers at once, and returns the CLI's line; a fired ask's
/// line comes typed in, as a line of a `<ruddr-watch>` message. Errors are
/// [AgentException]s, as [Wakes] says.
/// {@category Endpoint}
class EndpointWakes extends _isc.EndpointRef {
  EndpointWakes(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'wakes';

  /// `ruddr wake land <unit>` ([Wakes.land]).
  _ida.Future<String> land(
    String token,
    String unit,
  ) => caller.callServerEndpoint<String>(
    'wakes',
    'land',
    {
      'token': token,
      'unit': unit,
    },
  );

  /// `ruddr wake rest <name>` ([Wakes.rest]).
  _ida.Future<String> rest(
    String token,
    String name,
  ) => caller.callServerEndpoint<String>(
    'wakes',
    'rest',
    {
      'token': token,
      'name': name,
    },
  );

  /// `ruddr wake at <time>` ([Wakes.at]; S297).
  _ida.Future<String> at(
    String token,
    String time,
  ) => caller.callServerEndpoint<String>(
    'wakes',
    'at',
    {
      'token': token,
      'time': time,
    },
  );

  /// `ruddr wake list` ([Wakes.list]).
  _ida.Future<String> list(String token) => caller.callServerEndpoint<String>(
    'wakes',
    'list',
    {'token': token},
  );

  /// `ruddr wake drop <wake>` ([Wakes.drop]).
  _ida.Future<String> drop(
    String token,
    String wake,
  ) => caller.callServerEndpoint<String>(
    'wakes',
    'drop',
    {
      'token': token,
      'wake': wake,
    },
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
       );

  late final EndpointAccount account = EndpointAccount(this);

  late final EndpointAgents agents = EndpointAgents(this);

  late final EndpointHooks hooks = EndpointHooks(this);

  late final EndpointApprovals approvals = EndpointApprovals(this);

  late final EndpointCalls calls = EndpointCalls(this);

  late final EndpointDevices devices = EndpointDevices(this);

  late final EndpointChanges changes = EndpointChanges(this);

  late final EndpointChat chat = EndpointChat(this);

  late final EndpointChats chats = EndpointChats(this);

  late final EndpointDrafts drafts = EndpointDrafts(this);

  late final EndpointPictures pictures = EndpointPictures(this);

  late final EndpointDecisions decisions = EndpointDecisions(this);

  late final EndpointFeedback feedback = EndpointFeedback(this);

  late final EndpointReportedAnswers reportedAnswers = EndpointReportedAnswers(
    this,
  );

  late final EndpointFiles files = EndpointFiles(this);

  late final EndpointIssues issues = EndpointIssues(this);

  late final EndpointPullRequests pullRequests = EndpointPullRequests(this);

  late final EndpointUnposted unposted = EndpointUnposted(this);

  late final EndpointMachine machine = EndpointMachine(this);

  late final EndpointRuddr ruddr = EndpointRuddr(this);

  late final EndpointPages pages = EndpointPages(this);

  late final EndpointPairing pairing = EndpointPairing(this);

  late final EndpointNotes notes = EndpointNotes(this);

  late final EndpointProjects projects = EndpointProjects(this);

  late final EndpointReviews reviews = EndpointReviews(this);

  late final EndpointRoles roles = EndpointRoles(this);

  late final EndpointRoutines routines = EndpointRoutines(this);

  late final EndpointRows rows = EndpointRows(this);

  late final EndpointStar star = EndpointStar(this);

  late final EndpointState state = EndpointState(this);

  late final EndpointTeam team = EndpointTeam(this);

  late final EndpointTerminals terminals = EndpointTerminals(this);

  late final EndpointThreads threads = EndpointThreads(this);

  late final EndpointUnits units = EndpointUnits(this);

  late final EndpointWakes wakes = EndpointWakes(this);

  @override
  Map<String, _isc.EndpointRef> get endpointRefLookup => {
    'account': account,
    'agents': agents,
    'hooks': hooks,
    'approvals': approvals,
    'calls': calls,
    'devices': devices,
    'changes': changes,
    'chat': chat,
    'chats': chats,
    'drafts': drafts,
    'pictures': pictures,
    'decisions': decisions,
    'feedback': feedback,
    'reportedAnswers': reportedAnswers,
    'files': files,
    'issues': issues,
    'pullRequests': pullRequests,
    'unposted': unposted,
    'machine': machine,
    'ruddr': ruddr,
    'pages': pages,
    'pairing': pairing,
    'notes': notes,
    'projects': projects,
    'reviews': reviews,
    'roles': roles,
    'routines': routines,
    'rows': rows,
    'star': star,
    'state': state,
    'team': team,
    'terminals': terminals,
    'threads': threads,
    'units': units,
    'wakes': wakes,
  };

  @override
  Map<String, _isc.ModuleEndpointCaller> get moduleLookup => {};
}
