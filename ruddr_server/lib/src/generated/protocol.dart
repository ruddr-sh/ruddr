/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member
// ignore_for_file: dead_code, unnecessary_type_check

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:ruddr_cloud_client/ruddr_cloud_client.dart' as _imtqc230;
import 'package:ruddr_server/src/generated/agents/agent_descriptor.dart'
    as _is60tpj7;
import 'package:ruddr_server/src/generated/agents/agent_models.dart'
    as _ic7lec9i;
import 'package:ruddr_server/src/generated/agents/message_chip.dart'
    as _ihhibz0x;
import 'package:ruddr_server/src/generated/agents/pulled_message.dart'
    as _ibh8wwow;
import 'package:ruddr_server/src/generated/chats/chat_image.dart' as _iq5rt0mt;
import 'package:ruddr_server/src/generated/chats/draft_image.dart' as _iqihcwyl;
import 'package:ruddr_server/src/generated/chats/model/held_chat.dart'
    as _iodsdy6r;
import 'package:ruddr_server/src/generated/decisions/decision_match.dart'
    as _i5ci4m4n;
import 'package:ruddr_server/src/generated/files/files_entry.dart' as _i56rni1b;
import 'package:ruddr_server/src/generated/files/files_worktree.dart'
    as _ibbbyx05;
import 'package:ruddr_server/src/generated/files/named_file.dart' as _if52gtsk;
import 'package:ruddr_server/src/generated/files/named_text.dart' as _i48h6zuz;
import 'package:ruddr_server/src/generated/github/issue_found.dart'
    as _it08che0;
import 'package:ruddr_server/src/generated/github/pull_request_person.dart'
    as _ix9n3bvk;
import 'package:ruddr_server/src/generated/pages/markdown_change.dart'
    as _i5yo7ogr;
import 'package:ruddr_server/src/generated/projects/note_place.dart'
    as _ivib2mdu;
import 'package:ruddr_server/src/generated/projects/note_view.dart'
    as _i0g739lz;
import 'package:ruddr_server/src/generated/projects/project_folder.dart'
    as _ig2k17o8;
import 'package:ruddr_server/src/generated/projects/project_view.dart'
    as _i5opgst2;
import 'package:ruddr_server/src/generated/projects/repository_pulls.dart'
    as _iy62xirw;
import 'package:ruddr_server/src/generated/reviews/review_commit_changes.dart'
    as _ivci8ckf;
import 'package:ruddr_server/src/generated/reviews/review_found_symbol.dart'
    as _i10q24wr;
import 'package:ruddr_server/src/generated/reviews/review_place.dart'
    as _ii08vbso;
import 'package:ruddr_server/src/generated/reviews/review_symbol_place.dart'
    as _inetmwt8;
import 'package:ruddr_server/src/generated/reviews/review_text.dart'
    as _ibmyhy2k;
import 'package:ruddr_server/src/generated/roles/agent_role.dart' as _inchexlm;
import 'package:ruddr_server/src/generated/roles/team_template.dart'
    as _izi3j5yl;
import 'package:ruddr_server/src/generated/state/state_unit.dart' as _ijv1o7nt;
import 'package:ruddr_server/src/generated/team/team_member_view.dart'
    as _iraysovv;
import 'package:ruddr_server/src/generated/timing/scroll_stretch.dart'
    as _it5512g9;
import 'package:serverpod/protocol.dart' as _isp;
import 'package:serverpod/serverpod.dart' as _is;
import 'account/ruddr_account.dart' as _irb0gbfv;
import 'account/ruddr_account_stage.dart' as _id8disx5;
import 'account/ruddr_price.dart' as _i7trc162;
import 'agents/agent_can.dart' as _ifg6cgrg;
import 'agents/agent_descriptor.dart' as _i4bf1f4d;
import 'agents/agent_error_kind.dart' as _itog65rr;
import 'agents/agent_exception.dart' as _i5njomxk;
import 'agents/agent_kind.dart' as _izkpm8ig;
import 'agents/agent_log.dart' as _ijrovelc;
import 'agents/agent_models.dart' as _ii2fywgk;
import 'agents/agent_session.dart' as _iy8n6kxv;
import 'agents/agent_shortcut.dart' as _iny3obup;
import 'agents/agent_state.dart' as _iqpmy2uf;
import 'agents/agent_status_view.dart' as _i78drb9x;
import 'agents/agent_stop.dart' as _iezswjo8;
import 'agents/agent_view.dart' as _i7toboks;
import 'agents/approval_request.dart' as _ivp3ei8d;
import 'agents/bring_in_outcome.dart' as _ixn6xgka;
import 'agents/bring_in_result.dart' as _i1cj2i24;
import 'agents/bring_in_start.dart' as _iperzs8b;
import 'agents/chat_columns_before.dart' as _it0ouhcs;
import 'agents/chat_fresh.dart' as _iuz2xkt3;
import 'agents/chat_handover.dart' as _icduexa0;
import 'agents/chat_lost_connection.dart' as _i77r6q13;
import 'agents/chat_pause.dart' as _iz0ttvim;
import 'agents/chat_pick.dart' as _iz6dwt1j;
import 'agents/chat_shortcuts.dart' as _io1ypd1q;
import 'agents/chat_stop.dart' as _ib3gbhvt;
import 'agents/chat_switch.dart' as _iid90cel;
import 'agents/coming_in.dart' as _if6fjrzg;
import 'agents/fleet_event.dart' as _i05vqdbu;
import 'agents/fleet_event_kind.dart' as _ibwbjfb4;
import 'agents/found_agent.dart' as _iz8imw26;
import 'agents/found_event.dart' as _ie1wktu8;
import 'agents/found_event_kind.dart' as _i64l1ltz;
import 'agents/found_place.dart' as _if64mspp;
import 'agents/found_repository.dart' as _iy34ghes;
import 'agents/found_via.dart' as _i3bp1x15;
import 'agents/held_dequeue.dart' as _iwdp4nuo;
import 'agents/held_message.dart' as _izmubjjy;
import 'agents/held_state.dart' as _iphg2u0l;
import 'agents/launch_request.dart' as _i6r409nh;
import 'agents/listed_agent_model.dart' as _ieu4puon;
import 'agents/message_chip.dart' as _iiw4xunc;
import 'agents/message_chip_kind.dart' as _iq186e3t;
import 'agents/next_agent.dart' as _i97kj96s;
import 'agents/pulled_message.dart' as _ig6ufwoh;
import 'agents/pulled_messages.dart' as _ivy343fl;
import 'agents/runs_on.dart' as _i57yxfei;
import 'agents/send_fate.dart' as _iwyenrhc;
import 'agents/send_fate_kind.dart' as _i1on0z1k;
import 'agents/sent_message.dart' as _i74gh3uf;
import 'agents/session_default.dart' as _igpz21nt;
import 'agents/session_state.dart' as _id82vc12;
import 'agents/shortcut_kind.dart' as _imtaw5iu;
import 'agents/shortcut_source.dart' as _iwv41k9o;
import 'agents/shortcuts_event.dart' as _ib99fkpd;
import 'agents/shortcuts_event_kind.dart' as _iqeuq346;
import 'agents/taken_call.dart' as _i4ot0f9d;
import 'agents/terminal_event.dart' as _isqvmmse;
import 'agents/terminal_event_kind.dart' as _ita8ab23;
import 'agents/terminal_view.dart' as _i1klqora;
import 'agents/terminal_view_kind.dart' as _i8fkuv63;
import 'agents/version_move.dart' as _iwng0ffk;
import 'approvals/approval_answer.dart' as _ie44jpe2;
import 'approvals/approval_end.dart' as _ip0cqfke;
import 'approvals/approval_kind.dart' as _i3i9x6ws;
import 'approvals/approval_line.dart' as _i8sno6ia;
import 'approvals/approval_outcome.dart' as _idbe0abd;
import 'calls/app_place.dart' as _i6b87oad;
import 'calls/call.dart' as _ik0dxo2n;
import 'calls/call_event.dart' as _inflqq9d;
import 'calls/call_event_kind.dart' as _ijwqrzzu;
import 'calls/call_named.dart' as _iao5ak7z;
import 'calls/call_show.dart' as _iskhtoa7;
import 'calls/call_since.dart' as _iltlxgot;
import 'calls/call_type.dart' as _ihlx01hx;
import 'calls/call_view.dart' as _ir29q5nd;
import 'calls/device.dart' as _iecu561z;
import 'calls/device_platform.dart' as _ibbp572x;
import 'changes/server_change.dart' as _ir1itzfs;
import 'changes/server_changes.dart' as _i8u3euam;
import 'chats/background_run.dart' as _io54afi8;
import 'chats/background_run_kind.dart' as _i8ztw3dw;
import 'chats/box_draft.dart' as _ij2ub1xr;
import 'chats/call_run.dart' as _i7rtsbcx;
import 'chats/chat.dart' as _i9taiusw;
import 'chats/chat_draft.dart' as _iuegxogr;
import 'chats/chat_event.dart' as _ixhji1eo;
import 'chats/chat_event_kind.dart' as _ieicy4bv;
import 'chats/chat_found.dart' as _ipenmzk2;
import 'chats/chat_found_item.dart' as _io99hmrj;
import 'chats/chat_found_kind.dart' as _iaxqba9r;
import 'chats/chat_found_mark.dart' as _it7kkm31;
import 'chats/chat_image.dart' as _i1ptz1t8;
import 'chats/chat_issue.dart' as _i8quhv57;
import 'chats/chat_list_event.dart' as _i7aowtra;
import 'chats/chat_list_event_kind.dart' as _isty8tfh;
import 'chats/chat_list_row.dart' as _id8excqf;
import 'chats/chat_on.dart' as _ix5id5zz;
import 'chats/chat_on_kept.dart' as _icq36fic;
import 'chats/chat_pull.dart' as _iobie2lg;
import 'chats/chat_row_read.dart' as _i3s4ensb;
import 'chats/chat_said.dart' as _i3e20nyr;
import 'chats/chat_step.dart' as _iwcvrgwu;
import 'chats/chat_step_kind.dart' as _ituiopa6;
import 'chats/chat_unit.dart' as _iw0jtppu;
import 'chats/chats_found.dart' as _ifxh7pdw;
import 'chats/command_printed.dart' as _ibibs95h;
import 'chats/compaction.dart' as _iyntk669;
import 'chats/draft_image.dart' as _i6ydh8df;
import 'chats/draft_place.dart' as _iab5fkgq;
import 'chats/draft_place_kind.dart' as _i9fj9wtv;
import 'chats/draft_write.dart' as _ismtyfze;
import 'chats/drafts_event.dart' as _iu3d8b2d;
import 'chats/drafts_event_kind.dart' as _ifae4h55;
import 'chats/interruption.dart' as _iqz4l3vb;
import 'chats/interruption_cause.dart' as _i5jtqp51;
import 'chats/limit_wait.dart' as _ilux1cnk;
import 'chats/met_goal.dart' as _iff9ewbf;
import 'chats/model/chat_decision.dart' as _i2qdaurv;
import 'chats/model/chat_decision_move.dart' as _i9c939uf;
import 'chats/model/chat_goal.dart' as _i6is0m13;
import 'chats/model/chat_goal_state.dart' as _i9casiav;
import 'chats/model/chat_history.dart' as _imhwqpuy;
import 'chats/model/chat_loop.dart' as _ivzap185;
import 'chats/model/chat_model.dart' as _iea9m5pi;
import 'chats/model/chat_model_event.dart' as _iha5vow1;
import 'chats/model/chat_model_event_kind.dart' as _i1ryuxsg;
import 'chats/model/chat_model_part.dart' as _ia7fzy07;
import 'chats/model/chat_page_move.dart' as _iqgmjyex;
import 'chats/model/chat_page_state.dart' as _itdwluik;
import 'chats/model/chat_review.dart' as _i2ohblrl;
import 'chats/model/chat_state.dart' as _its2m41i;
import 'chats/model/chat_turn.dart' as _i8xqkqti;
import 'chats/model/chat_view.dart' as _iaxv24bf;
import 'chats/model/goal_action.dart' as _itjlei9x;
import 'chats/model/held_chat.dart' as _indnx6qs;
import 'chats/new_chat_draft.dart' as _ihhfu33b;
import 'chats/pause_all_choice.dart' as _i4jwxyjx;
import 'chats/pause_all_told.dart' as _i3ex02kt;
import 'chats/pick_phase.dart' as _i1pnxl6t;
import 'chats/picture_up.dart' as _ig0cowym;
import 'chats/place_draft.dart' as _imlcyme6;
import 'chats/run_end.dart' as _ip2hzpxc;
import 'chats/run_ending.dart' as _is067kxn;
import 'chats/run_record.dart' as _ix11dsu8;
import 'chats/staged_message.dart' as _iqgrgmcy;
import 'chats/subagent_at.dart' as _i33tzfai;
import 'chats/subagent_event.dart' as _ilj8u1ii;
import 'chats/subagent_run.dart' as _ivdw3prz;
import 'chats/subagents_now.dart' as _i9qy1uxo;
import 'chats/taken_role.dart' as _igyhimbz;
import 'chats/transcript_mark.dart' as _ihldb9t7;
import 'decisions/answered_thread.dart' as _i2wdaqwy;
import 'decisions/answered_thread_kind.dart' as _ifofaywz;
import 'decisions/capture_size.dart' as _i0am9l1y;
import 'decisions/check_answer.dart' as _ijr8bnqw;
import 'decisions/decision.dart' as _ismbzuvx;
import 'decisions/decision_block.dart' as _idadqy53;
import 'decisions/decision_code.dart' as _ixxvjhbd;
import 'decisions/decision_commit.dart' as _i2g96knl;
import 'decisions/decision_entry.dart' as _iir6lv4h;
import 'decisions/decision_entry_kind.dart' as _i26xl887;
import 'decisions/decision_event.dart' as _ivrwypui;
import 'decisions/decision_event_kind.dart' as _ibfjdagy;
import 'decisions/decision_kind.dart' as _i5b3eafs;
import 'decisions/decision_match.dart' as _ilqih05k;
import 'decisions/decision_state.dart' as _i5pq6poa;
import 'decisions/decision_version.dart' as _iirggyxv;
import 'decisions/decision_view_event.dart' as _i3fmutsc;
import 'decisions/decision_view_event_kind.dart' as _iouhbuty;
import 'decisions/decision_waits_on.dart' as _irdy6fkq;
import 'decisions/matched_in.dart' as _iraho4mw;
import 'decisions/said_day.dart' as _iajc5uk8;
import 'decisions/titled_option.dart' as _iwvx0u37;
import 'feedback/answer_report_outcome.dart' as _iigzgt1p;
import 'feedback/answered_wrong.dart' as _i8k3z77e;
import 'files/files_code.dart' as _ieftgd7d;
import 'files/files_entry.dart' as _i281yib3;
import 'files/files_file.dart' as _i6xq80ku;
import 'files/files_file_event.dart' as _ieq95g12;
import 'files/files_file_event_kind.dart' as _iqr66206;
import 'files/files_linked.dart' as _ipwg6cop;
import 'files/files_match.dart' as _ip6ybbfe;
import 'files/files_matches.dart' as _i6qlacaj;
import 'files/files_names.dart' as _ihh0h2cs;
import 'files/files_note_lines.dart' as _iimcudou;
import 'files/files_noted.dart' as _i0tfx8nw;
import 'files/files_tree_event.dart' as _ifv2531e;
import 'files/files_tree_event_kind.dart' as _imzs5doi;
import 'files/files_worktree.dart' as _iqjan5kk;
import 'files/files_worktree_kind.dart' as _iebu9ehu;
import 'files/named_file.dart' as _irrqoiq9;
import 'files/named_place.dart' as _ixohv655;
import 'files/named_text.dart' as _i36rypl6;
import 'future_calls_generated_models/routine_calls_time_came_model.dart'
    as _in92y96k;
import 'github/collaborator.dart' as _i7qm067u;
import 'github/collaborator_login.dart' as _i1cnl8b1;
import 'github/collaborator_place.dart' as _iq5qxngv;
import 'github/collaborator_standing.dart' as _ibp8tggc;
import 'github/collaborators_event.dart' as _iniuhj0q;
import 'github/collaborators_event_kind.dart' as _i3fcdrj6;
import 'github/issue_agent.dart' as _izwj60ty;
import 'github/issue_agent_how.dart' as _ipfr0bal;
import 'github/issue_chat.dart' as _iy44j1kq;
import 'github/issue_comment.dart' as _i4hil7kp;
import 'github/issue_copy.dart' as _ibyu4oo4;
import 'github/issue_copy_comment.dart' as _iln68t9t;
import 'github/issue_copy_read.dart' as _ir3plvk2;
import 'github/issue_found.dart' as _i8w51v2d;
import 'github/issue_found_in.dart' as _idumqfu9;
import 'github/issue_given.dart' as _ixcvq8ny;
import 'github/issue_glance.dart' as _idvieb44;
import 'github/issue_group.dart' as _iftmie1b;
import 'github/issue_looks.dart' as _impy0val;
import 'github/issue_note_place.dart' as _io8tgyrs;
import 'github/issue_post_sheet.dart' as _iz0dxfog;
import 'github/issue_reply.dart' as _ij8h1vzf;
import 'github/issue_reply_draft.dart' as _ikcpceif;
import 'github/issue_row.dart' as _i00ixar5;
import 'github/issue_tab.dart' as _iqzkmego;
import 'github/issue_word.dart' as _i3y88x1a;
import 'github/issue_yours.dart' as _i0wxgehl;
import 'github/issues_event.dart' as _iai7w7ge;
import 'github/issues_event_kind.dart' as _ig0eamvc;
import 'github/issues_found.dart' as _i6ipkfr8;
import 'github/pull_copy.dart' as _ik93z6nn;
import 'github/pull_request_act.dart' as _ig5p5mgy;
import 'github/pull_request_event.dart' as _i3lfmblc;
import 'github/pull_request_event_kind.dart' as _iahhz987;
import 'github/pull_request_ignore.dart' as _i04l6roa;
import 'github/pull_request_issue.dart' as _inr2scs9;
import 'github/pull_request_lane.dart' as _i8gj18a2;
import 'github/pull_request_person.dart' as _i0oanxh2;
import 'github/pull_request_pin.dart' as _ivx8oo22;
import 'github/pull_request_place.dart' as _iz6lil6r;
import 'github/pull_request_prepared.dart' as _i3n68ty0;
import 'github/pull_request_reviewer.dart' as _i8691j3s;
import 'github/pull_request_row.dart' as _igofs35x;
import 'github/pull_request_standing.dart' as _ispbi0ed;
import 'github/pull_request_state.dart' as _i3inxwxq;
import 'github/unposted_event.dart' as _ia1uixvt;
import 'github/unposted_event_kind.dart' as _io94r724;
import 'github/unposted_kind.dart' as _ibsrmlfs;
import 'github/unposted_row.dart' as _i0buhxpv;
import 'github/unposted_state.dart' as _ixfww8wf;
import 'machine/account_watchers.dart' as _iexmk4ky;
import 'machine/agent_sessions.dart' as _i1pfxwxd;
import 'machine/agent_sign_in.dart' as _igo6q28x;
import 'machine/agent_sign_in_way.dart' as _i1urz4px;
import 'machine/agent_subscription.dart' as _ig2gi11t;
import 'machine/awake_held.dart' as _iqilxphf;
import 'machine/awake_pick.dart' as _iaf5m9gk;
import 'machine/disk_event.dart' as _i8yxadr1;
import 'machine/disk_event_kind.dart' as _i06nsdye;
import 'machine/disk_outage.dart' as _isjs505x;
import 'machine/disk_part.dart' as _ihkb8kzr;
import 'machine/disk_part_kind.dart' as _in9bwv1r;
import 'machine/disk_reading.dart' as _i5ljpgbt;
import 'machine/disk_trouble.dart' as _i4qyehz7;
import 'machine/disk_trouble_kind.dart' as _i4apepl4;
import 'machine/machine.dart' as _ihja130y;
import 'machine/machine_adding.dart' as _idzml7vp;
import 'machine/machine_awake.dart' as _i08xg42k;
import 'machine/machine_drive.dart' as _irhdi6ve;
import 'machine/machine_event.dart' as _ii4j2dhl;
import 'machine/machine_event_kind.dart' as _icbqejlz;
import 'machine/machine_gap.dart' as _i2lzizib;
import 'machine/machine_group.dart' as _ifvsg2r5;
import 'machine/machine_holder.dart' as _ittzhzmj;
import 'machine/machine_holder_kind.dart' as _i9zybpsg;
import 'machine/machine_part.dart' as _injglmo5;
import 'machine/machine_part_kind.dart' as _izts1xe1;
import 'machine/main_reading.dart' as _izoc0qqm;
import 'machine/project_disk.dart' as _i6czu3bj;
import 'machine/provider_read_state.dart' as _ijnubevn;
import 'machine/provider_reading.dart' as _inj1xnrb;
import 'machine/provider_subscription.dart' as _i1vr4tis;
import 'machine/room_window.dart' as _ilb53s7p;
import 'machine/subscription_limit.dart' as _ie5ocawp;
import 'machine/subscription_plan.dart' as _im21a5qh;
import 'machine/usage_window.dart' as _i8oxjd3o;
import 'machine/usage_window_kind.dart' as _ipmz32v8;
import 'machine/worktree_disk.dart' as _izod2o0p;
import 'pages/draft_given.dart' as _ilvl13mb;
import 'pages/markdown_change.dart' as _i5h3fpey;
import 'pages/markdown_saved.dart' as _i4cbbxtw;
import 'pages/page.dart' as _ig0e5iww;
import 'pages/page_entry.dart' as _i9jqdasl;
import 'pages/page_entry_kind.dart' as _iepgrjnw;
import 'pages/page_event.dart' as _ioagwrax;
import 'pages/page_event_kind.dart' as _i7suu64y;
import 'pages/page_file_part.dart' as _i8dh62eg;
import 'pages/page_kind.dart' as _i67crfi2;
import 'pages/page_notes.dart' as _iev1fdm4;
import 'pages/page_version.dart' as _i3e0tjjv;
import 'pages/page_view_event.dart' as _ifc85y26;
import 'pages/page_view_event_kind.dart' as _iz9rjmps;
import 'pages/pages_style.dart' as _iv05v7cv;
import 'pages/pages_style_choice.dart' as _ixninb5k;
import 'pages/save_line.dart' as _idqlo371;
import 'pairing/paired_device.dart' as _irn7o6bo;
import 'pairing/paired_phone.dart' as _ie08vow4;
import 'pairing/paired_phones_event.dart' as _iomllbds;
import 'pairing/paired_phones_event_kind.dart' as _ivyil440;
import 'pairing/pairing_code.dart' as _iohucy14;
import 'pairing/pairing_qr.dart' as _i5xdnp6w;
import 'pairing/pairing_stand.dart' as _i9k9qys9;
import 'pairing/pairing_state.dart' as _iyyqlhox;
import 'pairing/pairing_token.dart' as _iv9l6959;
import 'pairing/pairing_way.dart' as _i0skrqit;
import 'pairing/phone_pairing_event.dart' as _i59hgc8h;
import 'pairing/phone_pairing_event_kind.dart' as _iwtsw11s;
import 'projects/artifacts_event.dart' as _i3vc1mrf;
import 'projects/artifacts_event_kind.dart' as _ild5ak9t;
import 'projects/folder_work_kind.dart' as _i36s2wkv;
import 'projects/folder_work_view.dart' as _iarn4dbw;
import 'projects/github_fork.dart' as _i2wxef9x;
import 'projects/note.dart' as _iiahb00e;
import 'projects/note_author.dart' as _i2vbbbi4;
import 'projects/note_place.dart' as _iu8v5227;
import 'projects/note_view.dart' as _ihroa95k;
import 'projects/posted_issue.dart' as _ibn6w34i;
import 'projects/project.dart' as _il77500d;
import 'projects/project_deletion.dart' as _iwzf5evk;
import 'projects/project_event.dart' as _iei4gihb;
import 'projects/project_event_kind.dart' as _isay0ulr;
import 'projects/project_fit.dart' as _i4a693ae;
import 'projects/project_folder.dart' as _iv2p20wl;
import 'projects/project_gone.dart' as _i7jarf71;
import 'projects/project_numbers.dart' as _ipfvovj2;
import 'projects/project_numbers_event.dart' as _i2hgiy3s;
import 'projects/project_numbers_event_kind.dart' as _iaf5tbg4;
import 'projects/project_palette.dart' as _iwd98cku;
import 'projects/project_renaming.dart' as _i4z6w5vh;
import 'projects/project_step.dart' as _iypac0i1;
import 'projects/project_view.dart' as _i9095ikn;
import 'projects/repository_pulls.dart' as _ind04dd7;
import 'reviews/review.dart' as _ih60ug28;
import 'reviews/review_blame.dart' as _iky56yb7;
import 'reviews/review_blame_commit.dart' as _i4a9wbs7;
import 'reviews/review_box.dart' as _iy3zl9t2;
import 'reviews/review_change.dart' as _ilnq2her;
import 'reviews/review_change_commits.dart' as _ikygpuga;
import 'reviews/review_change_writers.dart' as _iedpuvyy;
import 'reviews/review_changes.dart' as _i5ivrqxz;
import 'reviews/review_check.dart' as _igv4ia1e;
import 'reviews/review_check_event.dart' as _idrhgj5p;
import 'reviews/review_check_event_kind.dart' as _iaing1gp;
import 'reviews/review_check_found.dart' as _iyszw5yl;
import 'reviews/review_check_line.dart' as _igb5iie5;
import 'reviews/review_check_lines.dart' as _ikndn6u3;
import 'reviews/review_check_log.dart' as _il2zpxfo;
import 'reviews/review_check_log_state.dart' as _i1td0afn;
import 'reviews/review_check_mark.dart' as _imiz2jz9;
import 'reviews/review_check_on_base.dart' as _ief3w3en;
import 'reviews/review_check_step.dart' as _iariqmrx;
import 'reviews/review_checks.dart' as _ia62l3k7;
import 'reviews/review_checks_move.dart' as _is4y63tk;
import 'reviews/review_checks_row.dart' as _irpl5g74;
import 'reviews/review_checks_state.dart' as _i2tbzsf3;
import 'reviews/review_close.dart' as _iv3tka8d;
import 'reviews/review_code.dart' as _ioo9tun8;
import 'reviews/review_code_part.dart' as _iv26w7fn;
import 'reviews/review_coming.dart' as _ijo948zk;
import 'reviews/review_coming_step.dart' as _iosy0oca;
import 'reviews/review_commit.dart' as _i1gvg0tt;
import 'reviews/review_commit_changes.dart' as _iaz67c0f;
import 'reviews/review_commit_diff.dart' as _iz0152gx;
import 'reviews/review_event.dart' as _i0pv2k4n;
import 'reviews/review_event_kind.dart' as _in0tt7w6;
import 'reviews/review_file.dart' as _idwnjs5l;
import 'reviews/review_file_status.dart' as _iafrekxi;
import 'reviews/review_folder.dart' as _ifieldc2;
import 'reviews/review_folder_view.dart' as _isdmqnj1;
import 'reviews/review_found_symbol.dart' as _ijb1a1bk;
import 'reviews/review_github.dart' as _iwhl2975;
import 'reviews/review_github_comment.dart' as _iodztgep;
import 'reviews/review_github_thread.dart' as _i9ndl5do;
import 'reviews/review_group.dart' as _isoojfr7;
import 'reviews/review_landed.dart' as _ijdh77j4;
import 'reviews/review_line.dart' as _inq9r5xv;
import 'reviews/review_line_kind.dart' as _i62g39y0;
import 'reviews/review_lines.dart' as _iigtmeow;
import 'reviews/review_linked.dart' as _iddtv3g7;
import 'reviews/review_mark.dart' as _i98s306x;
import 'reviews/review_note_commits.dart' as _i106tj0i;
import 'reviews/review_note_lines.dart' as _i2g2h1sv;
import 'reviews/review_part_mark.dart' as _i7dhy9d6;
import 'reviews/review_pending.dart' as _ihcdp5m2;
import 'reviews/review_picture.dart' as _isnhsa2j;
import 'reviews/review_place.dart' as _iuio2prm;
import 'reviews/review_post_comment.dart' as _ip563wxo;
import 'reviews/review_post_reply.dart' as _iitm34dz;
import 'reviews/review_post_review.dart' as _irp4dsap;
import 'reviews/review_post_sheet.dart' as _iyoi8x4p;
import 'reviews/review_posted.dart' as _ij9cqlgd;
import 'reviews/review_pull.dart' as _irta6286;
import 'reviews/review_push.dart' as _i7vyolpv;
import 'reviews/review_push_view.dart' as _ip6qijdd;
import 'reviews/review_row.dart' as _ihqrywpl;
import 'reviews/review_seen.dart' as _ib4pe2cb;
import 'reviews/review_side.dart' as _iwnzkj03;
import 'reviews/review_size.dart' as _i7mhcepg;
import 'reviews/review_source.dart' as _ighdrvox;
import 'reviews/review_state.dart' as _ijvy3j7o;
import 'reviews/review_state_move.dart' as _ix3m44kx;
import 'reviews/review_symbol.dart' as _iz4mag5x;
import 'reviews/review_symbol_place.dart' as _i7lak8g6;
import 'reviews/review_symbol_use.dart' as _in6dn2md;
import 'reviews/review_talk.dart' as _ikcajcoq;
import 'reviews/review_talk_kind.dart' as _i6hd6g3u;
import 'reviews/review_talk_state.dart' as _io2u0b8o;
import 'reviews/review_test_call.dart' as _ihod9vqr;
import 'reviews/review_test_file.dart' as _iunv6nh4;
import 'reviews/review_test_kind.dart' as _i2xm3gm4;
import 'reviews/review_test_status.dart' as _irvzzkm7;
import 'reviews/review_test_word.dart' as _isxffccd;
import 'reviews/review_test_word_change.dart' as _ile0005j;
import 'reviews/review_tests.dart' as _i76fs1b8;
import 'reviews/review_text.dart' as _i3vt4tuk;
import 'reviews/review_token.dart' as _igzuigd5;
import 'reviews/review_token_kind.dart' as _iqz0giyj;
import 'reviews/review_unit.dart' as _i4zj4y19;
import 'reviews/review_unit_view.dart' as _if1pg745;
import 'reviews/review_verdict.dart' as _ig2kz3v8;
import 'reviews/review_view.dart' as _i5q8ky6w;
import 'reviews/review_view_move.dart' as _ivdy8d6a;
import 'reviews/reviewed_commit.dart' as _ikmk48kv;
import 'reviews/work_event.dart' as _i2sw5gxi;
import 'reviews/work_event_kind.dart' as _ipltfs0v;
import 'reviews/work_folder.dart' as _i0cgvr4e;
import 'reviews/work_kept.dart' as _iuzxgfz6;
import 'reviews/work_row.dart' as _idrp07bl;
import 'reviews/work_row_kind.dart' as _ihwt9qy5;
import 'reviews/work_unit.dart' as _ihuhsxmx;
import 'reviews/work_waits.dart' as _ik7i5y50;
import 'roles/agent_role.dart' as _i06nx1t9;
import 'roles/role_template.dart' as _iqirpgzr;
import 'roles/roles_event.dart' as _izxbl2c5;
import 'roles/roles_event_kind.dart' as _ic1p970h;
import 'roles/starts_fresh.dart' as _iwi6nf2z;
import 'roles/team_template.dart' as _ipqpvh1p;
import 'roles/team_template_agent.dart' as _ie4w1wxq;
import 'roles/template_place.dart' as _ilkcx22a;
import 'routines/routine.dart' as _i30gpul7;
import 'routines/routine_line.dart' as _ixiauzou;
import 'routines/routine_move.dart' as _ixypgg50;
import 'routines/routine_step.dart' as _i4pf9mwz;
import 'routines/routines_event.dart' as _i5u5ef5q;
import 'routines/routines_event_kind.dart' as _ifvgpy0l;
import 'row_number.dart' as _iqhsauip;
import 'rows/rule_row.dart' as _im7gcnvy;
import 'rows/rule_row_status.dart' as _i23eiuma;
import 'star/star_ask.dart' as _ikipbbku;
import 'star/star_outcome.dart' as _iblpr2fo;
import 'state/earlier_units.dart' as _i2nxs1bk;
import 'state/state_block.dart' as _inzkjam3;
import 'state/state_block_view.dart' as _ifyec8zy;
import 'state/state_closed.dart' as _i71jmoo3;
import 'state/state_entry.dart' as _idev2tsj;
import 'state/state_entry_kind.dart' as _isgup22x;
import 'state/state_event.dart' as _i9qqlyrr;
import 'state/state_event_kind.dart' as _iupfs36u;
import 'state/state_item_kind.dart' as _i5nkautg;
import 'state/state_land.dart' as _i3mw7z9o;
import 'state/state_land_unit.dart' as _ih6sh00x;
import 'state/state_line.dart' as _ia1gwqkw;
import 'state/state_member.dart' as _ikcg568c;
import 'state/state_news.dart' as _inwk0r1c;
import 'state/state_open.dart' as _im4r3kpx;
import 'state/state_seen.dart' as _irrpryll;
import 'state/state_unit.dart' as _i87ijajv;
import 'state/state_wait.dart' as _iwhaw9mb;
import 'team/house_line.dart' as _ik0xk59v;
import 'team/member_ask.dart' as _iijholvw;
import 'team/team_member.dart' as _i6x84fa7;
import 'team/team_member_view.dart' as _iz3ib3zs;
import 'terminals/chat_terminal.dart' as _ifonk1qt;
import 'terminals/terminals_event.dart' as _i7usbpmn;
import 'terminals/terminals_event_kind.dart' as _i1nm3kow;
import 'threads/chat_thread.dart' as _i57mmuz2;
import 'threads/quoted_words.dart' as _ioe601xb;
import 'threads/thread_event.dart' as _ibld1vu0;
import 'threads/thread_event_kind.dart' as _i5eujt25;
import 'threads/thread_span.dart' as _iyrddyu2;
import 'threads/thread_span_kind.dart' as _i1ay4d2v;
import 'timing/scroll_stretch.dart' as _i5xifqr2;
import 'timing/scrolled_view.dart' as _ifo5fqqg;
import 'timing/sheet_over.dart' as _ikgd41hb;
import 'transcripts/agent_switch.dart' as _ihhxzbxh;
import 'transcripts/artifact_link.dart' as _i8luflfn;
import 'transcripts/chat_item.dart' as _i9o1x8ky;
import 'transcripts/chat_item_kind.dart' as _isft1r15;
import 'transcripts/chat_link.dart' as _i2iyzbpy;
import 'transcripts/chat_links.dart' as _itw8g5u8;
import 'transcripts/chat_map.dart' as _i1d613q3;
import 'transcripts/chat_page.dart' as _imp8ll7y;
import 'transcripts/chat_page_lead.dart' as _i2omzmyl;
import 'transcripts/chat_transcript.dart' as _i6c78sgh;
import 'transcripts/compaction_cause.dart' as _it4fccl7;
import 'transcripts/goal_actor.dart' as _ihk4ayx9;
import 'transcripts/goal_line.dart' as _is5wx3kk;
import 'transcripts/goal_step.dart' as _iac4ir0q;
import 'transcripts/held_words.dart' as _iu1cflst;
import 'transcripts/kept_scan.dart' as _iwjhxx40;
import 'transcripts/lost_connection_end.dart' as _i6lvuti1;
import 'transcripts/lost_connection_line.dart' as _iv0tgx7g;
import 'transcripts/map_day.dart' as _i5wtag5m;
import 'transcripts/map_stretch.dart' as _i39r3be9;
import 'transcripts/scanned_call.dart' as _izp3iumo;
import 'transcripts/scanned_command.dart' as _imas31zy;
import 'transcripts/scanned_run.dart' as _iccn6c22;
import 'transcripts/scanned_runs.dart' as _ie49zq19;
import 'transcripts/scanned_script.dart' as _ix3g5ccn;
import 'transcripts/scanned_skill.dart' as _iv1p218m;
import 'transcripts/scanned_wake.dart' as _i47bjhfp;
import 'transcripts/stop_line.dart' as _iyno4158;
import 'transcripts/subscription_line.dart' as _i9oje0rk;
import 'transcripts/tool_kind.dart' as _ix9yl91h;
import 'transcripts/transcript_part.dart' as _ilp7x3uj;
import 'units/land_entry.dart' as _igor8ojn;
import 'units/land_entry_index.dart' as _iab2orfa;
import 'units/land_flake.dart' as _ie1tql5m;
import 'units/land_part.dart' as _imflvbqj;
import 'units/land_phase.dart' as _i5xd60fo;
import 'units/land_place.dart' as _io7bxb8w;
import 'units/land_pull_request.dart' as _i15z8yln;
import 'units/land_remade.dart' as _isncf82w;
import 'units/nightly_run.dart' as _ivp2r9oe;
import 'units/team_unit.dart' as _i3jseyln;
import 'units/unit_land.dart' as _ix6kcl5o;
import 'units/unit_line.dart' as _ij5p11qa;
import 'units/unit_pull_request.dart' as _i2ojpafs;
import 'units/unit_status.dart' as _ifp8tk3f;
import 'units/unit_step.dart' as _ilhkkugp;
import 'units/unit_step_kind.dart' as _ixpy1uf2;
import 'units/unit_try.dart' as _i2h80x4f;
import 'units/unread_cause.dart' as _ii8dchqw;
import 'units/wake_ask.dart' as _ixdf9z7o;
import 'units/wake_kind.dart' as _ikwwsa28;
export 'account/ruddr_account.dart';
export 'account/ruddr_account_stage.dart';
export 'account/ruddr_price.dart';
export 'agents/agent_can.dart';
export 'agents/agent_descriptor.dart';
export 'agents/agent_error_kind.dart';
export 'agents/agent_exception.dart';
export 'agents/agent_kind.dart';
export 'agents/agent_log.dart';
export 'agents/agent_models.dart';
export 'agents/agent_session.dart';
export 'agents/agent_shortcut.dart';
export 'agents/agent_state.dart';
export 'agents/agent_status_view.dart';
export 'agents/agent_stop.dart';
export 'agents/agent_view.dart';
export 'agents/approval_request.dart';
export 'agents/bring_in_outcome.dart';
export 'agents/bring_in_result.dart';
export 'agents/bring_in_start.dart';
export 'agents/chat_columns_before.dart';
export 'agents/chat_fresh.dart';
export 'agents/chat_handover.dart';
export 'agents/chat_lost_connection.dart';
export 'agents/chat_pause.dart';
export 'agents/chat_pick.dart';
export 'agents/chat_shortcuts.dart';
export 'agents/chat_stop.dart';
export 'agents/chat_switch.dart';
export 'agents/coming_in.dart';
export 'agents/fleet_event.dart';
export 'agents/fleet_event_kind.dart';
export 'agents/found_agent.dart';
export 'agents/found_event.dart';
export 'agents/found_event_kind.dart';
export 'agents/found_place.dart';
export 'agents/found_repository.dart';
export 'agents/found_via.dart';
export 'agents/held_dequeue.dart';
export 'agents/held_message.dart';
export 'agents/held_state.dart';
export 'agents/launch_request.dart';
export 'agents/listed_agent_model.dart';
export 'agents/message_chip.dart';
export 'agents/message_chip_kind.dart';
export 'agents/next_agent.dart';
export 'agents/pulled_message.dart';
export 'agents/pulled_messages.dart';
export 'agents/runs_on.dart';
export 'agents/send_fate.dart';
export 'agents/send_fate_kind.dart';
export 'agents/sent_message.dart';
export 'agents/session_default.dart';
export 'agents/session_state.dart';
export 'agents/shortcut_kind.dart';
export 'agents/shortcut_source.dart';
export 'agents/shortcuts_event.dart';
export 'agents/shortcuts_event_kind.dart';
export 'agents/taken_call.dart';
export 'agents/terminal_event.dart';
export 'agents/terminal_event_kind.dart';
export 'agents/terminal_view.dart';
export 'agents/terminal_view_kind.dart';
export 'agents/version_move.dart';
export 'approvals/approval_answer.dart';
export 'approvals/approval_end.dart';
export 'approvals/approval_kind.dart';
export 'approvals/approval_line.dart';
export 'approvals/approval_outcome.dart';
export 'calls/app_place.dart';
export 'calls/call.dart';
export 'calls/call_event.dart';
export 'calls/call_event_kind.dart';
export 'calls/call_named.dart';
export 'calls/call_show.dart';
export 'calls/call_since.dart';
export 'calls/call_type.dart';
export 'calls/call_view.dart';
export 'calls/device.dart';
export 'calls/device_platform.dart';
export 'changes/server_change.dart';
export 'changes/server_changes.dart';
export 'chats/background_run.dart';
export 'chats/background_run_kind.dart';
export 'chats/box_draft.dart';
export 'chats/call_run.dart';
export 'chats/chat.dart';
export 'chats/chat_draft.dart';
export 'chats/chat_event.dart';
export 'chats/chat_event_kind.dart';
export 'chats/chat_found.dart';
export 'chats/chat_found_item.dart';
export 'chats/chat_found_kind.dart';
export 'chats/chat_found_mark.dart';
export 'chats/chat_image.dart';
export 'chats/chat_issue.dart';
export 'chats/chat_list_event.dart';
export 'chats/chat_list_event_kind.dart';
export 'chats/chat_list_row.dart';
export 'chats/chat_on.dart';
export 'chats/chat_on_kept.dart';
export 'chats/chat_pull.dart';
export 'chats/chat_row_read.dart';
export 'chats/chat_said.dart';
export 'chats/chat_step.dart';
export 'chats/chat_step_kind.dart';
export 'chats/chat_unit.dart';
export 'chats/chats_found.dart';
export 'chats/command_printed.dart';
export 'chats/compaction.dart';
export 'chats/draft_image.dart';
export 'chats/draft_place.dart';
export 'chats/draft_place_kind.dart';
export 'chats/draft_write.dart';
export 'chats/drafts_event.dart';
export 'chats/drafts_event_kind.dart';
export 'chats/interruption.dart';
export 'chats/interruption_cause.dart';
export 'chats/limit_wait.dart';
export 'chats/met_goal.dart';
export 'chats/model/chat_decision.dart';
export 'chats/model/chat_decision_move.dart';
export 'chats/model/chat_goal.dart';
export 'chats/model/chat_goal_state.dart';
export 'chats/model/chat_history.dart';
export 'chats/model/chat_loop.dart';
export 'chats/model/chat_model.dart';
export 'chats/model/chat_model_event.dart';
export 'chats/model/chat_model_event_kind.dart';
export 'chats/model/chat_model_part.dart';
export 'chats/model/chat_page_move.dart';
export 'chats/model/chat_page_state.dart';
export 'chats/model/chat_review.dart';
export 'chats/model/chat_state.dart';
export 'chats/model/chat_turn.dart';
export 'chats/model/chat_view.dart';
export 'chats/model/goal_action.dart';
export 'chats/model/held_chat.dart';
export 'chats/new_chat_draft.dart';
export 'chats/pause_all_choice.dart';
export 'chats/pause_all_told.dart';
export 'chats/pick_phase.dart';
export 'chats/picture_up.dart';
export 'chats/place_draft.dart';
export 'chats/run_end.dart';
export 'chats/run_ending.dart';
export 'chats/run_record.dart';
export 'chats/staged_message.dart';
export 'chats/subagent_at.dart';
export 'chats/subagent_event.dart';
export 'chats/subagent_run.dart';
export 'chats/subagents_now.dart';
export 'chats/taken_role.dart';
export 'chats/transcript_mark.dart';
export 'decisions/answered_thread.dart';
export 'decisions/answered_thread_kind.dart';
export 'decisions/capture_size.dart';
export 'decisions/check_answer.dart';
export 'decisions/decision.dart';
export 'decisions/decision_block.dart';
export 'decisions/decision_code.dart';
export 'decisions/decision_commit.dart';
export 'decisions/decision_entry.dart';
export 'decisions/decision_entry_kind.dart';
export 'decisions/decision_event.dart';
export 'decisions/decision_event_kind.dart';
export 'decisions/decision_kind.dart';
export 'decisions/decision_match.dart';
export 'decisions/decision_state.dart';
export 'decisions/decision_version.dart';
export 'decisions/decision_view_event.dart';
export 'decisions/decision_view_event_kind.dart';
export 'decisions/decision_waits_on.dart';
export 'decisions/matched_in.dart';
export 'decisions/said_day.dart';
export 'decisions/titled_option.dart';
export 'feedback/answer_report_outcome.dart';
export 'feedback/answered_wrong.dart';
export 'files/files_code.dart';
export 'files/files_entry.dart';
export 'files/files_file.dart';
export 'files/files_file_event.dart';
export 'files/files_file_event_kind.dart';
export 'files/files_linked.dart';
export 'files/files_match.dart';
export 'files/files_matches.dart';
export 'files/files_names.dart';
export 'files/files_note_lines.dart';
export 'files/files_noted.dart';
export 'files/files_tree_event.dart';
export 'files/files_tree_event_kind.dart';
export 'files/files_worktree.dart';
export 'files/files_worktree_kind.dart';
export 'files/named_file.dart';
export 'files/named_place.dart';
export 'files/named_text.dart';
export 'github/collaborator.dart';
export 'github/collaborator_login.dart';
export 'github/collaborator_place.dart';
export 'github/collaborator_standing.dart';
export 'github/collaborators_event.dart';
export 'github/collaborators_event_kind.dart';
export 'github/issue_agent.dart';
export 'github/issue_agent_how.dart';
export 'github/issue_chat.dart';
export 'github/issue_comment.dart';
export 'github/issue_copy.dart';
export 'github/issue_copy_comment.dart';
export 'github/issue_copy_read.dart';
export 'github/issue_found.dart';
export 'github/issue_found_in.dart';
export 'github/issue_given.dart';
export 'github/issue_glance.dart';
export 'github/issue_group.dart';
export 'github/issue_looks.dart';
export 'github/issue_note_place.dart';
export 'github/issue_post_sheet.dart';
export 'github/issue_reply.dart';
export 'github/issue_reply_draft.dart';
export 'github/issue_row.dart';
export 'github/issue_tab.dart';
export 'github/issue_word.dart';
export 'github/issue_yours.dart';
export 'github/issues_event.dart';
export 'github/issues_event_kind.dart';
export 'github/issues_found.dart';
export 'github/pull_copy.dart';
export 'github/pull_request_act.dart';
export 'github/pull_request_event.dart';
export 'github/pull_request_event_kind.dart';
export 'github/pull_request_ignore.dart';
export 'github/pull_request_issue.dart';
export 'github/pull_request_lane.dart';
export 'github/pull_request_person.dart';
export 'github/pull_request_pin.dart';
export 'github/pull_request_place.dart';
export 'github/pull_request_prepared.dart';
export 'github/pull_request_reviewer.dart';
export 'github/pull_request_row.dart';
export 'github/pull_request_standing.dart';
export 'github/pull_request_state.dart';
export 'github/unposted_event.dart';
export 'github/unposted_event_kind.dart';
export 'github/unposted_kind.dart';
export 'github/unposted_row.dart';
export 'github/unposted_state.dart';
export 'machine/account_watchers.dart';
export 'machine/agent_sessions.dart';
export 'machine/agent_sign_in.dart';
export 'machine/agent_sign_in_way.dart';
export 'machine/agent_subscription.dart';
export 'machine/awake_held.dart';
export 'machine/awake_pick.dart';
export 'machine/disk_event.dart';
export 'machine/disk_event_kind.dart';
export 'machine/disk_outage.dart';
export 'machine/disk_part.dart';
export 'machine/disk_part_kind.dart';
export 'machine/disk_reading.dart';
export 'machine/disk_trouble.dart';
export 'machine/disk_trouble_kind.dart';
export 'machine/machine.dart';
export 'machine/machine_adding.dart';
export 'machine/machine_awake.dart';
export 'machine/machine_drive.dart';
export 'machine/machine_event.dart';
export 'machine/machine_event_kind.dart';
export 'machine/machine_gap.dart';
export 'machine/machine_group.dart';
export 'machine/machine_holder.dart';
export 'machine/machine_holder_kind.dart';
export 'machine/machine_part.dart';
export 'machine/machine_part_kind.dart';
export 'machine/main_reading.dart';
export 'machine/project_disk.dart';
export 'machine/provider_read_state.dart';
export 'machine/provider_reading.dart';
export 'machine/provider_subscription.dart';
export 'machine/room_window.dart';
export 'machine/subscription_limit.dart';
export 'machine/subscription_plan.dart';
export 'machine/usage_window.dart';
export 'machine/usage_window_kind.dart';
export 'machine/worktree_disk.dart';
export 'pages/draft_given.dart';
export 'pages/markdown_change.dart';
export 'pages/markdown_saved.dart';
export 'pages/page.dart';
export 'pages/page_entry.dart';
export 'pages/page_entry_kind.dart';
export 'pages/page_event.dart';
export 'pages/page_event_kind.dart';
export 'pages/page_file_part.dart';
export 'pages/page_kind.dart';
export 'pages/page_notes.dart';
export 'pages/page_version.dart';
export 'pages/page_view_event.dart';
export 'pages/page_view_event_kind.dart';
export 'pages/pages_style.dart';
export 'pages/pages_style_choice.dart';
export 'pages/save_line.dart';
export 'pairing/paired_device.dart';
export 'pairing/paired_phone.dart';
export 'pairing/paired_phones_event.dart';
export 'pairing/paired_phones_event_kind.dart';
export 'pairing/pairing_code.dart';
export 'pairing/pairing_qr.dart';
export 'pairing/pairing_stand.dart';
export 'pairing/pairing_state.dart';
export 'pairing/pairing_token.dart';
export 'pairing/pairing_way.dart';
export 'pairing/phone_pairing_event.dart';
export 'pairing/phone_pairing_event_kind.dart';
export 'projects/artifacts_event.dart';
export 'projects/artifacts_event_kind.dart';
export 'projects/folder_work_kind.dart';
export 'projects/folder_work_view.dart';
export 'projects/github_fork.dart';
export 'projects/note.dart';
export 'projects/note_author.dart';
export 'projects/note_place.dart';
export 'projects/note_view.dart';
export 'projects/posted_issue.dart';
export 'projects/project.dart';
export 'projects/project_deletion.dart';
export 'projects/project_event.dart';
export 'projects/project_event_kind.dart';
export 'projects/project_fit.dart';
export 'projects/project_folder.dart';
export 'projects/project_gone.dart';
export 'projects/project_numbers.dart';
export 'projects/project_numbers_event.dart';
export 'projects/project_numbers_event_kind.dart';
export 'projects/project_palette.dart';
export 'projects/project_renaming.dart';
export 'projects/project_step.dart';
export 'projects/project_view.dart';
export 'projects/repository_pulls.dart';
export 'reviews/review.dart';
export 'reviews/review_blame.dart';
export 'reviews/review_blame_commit.dart';
export 'reviews/review_box.dart';
export 'reviews/review_change.dart';
export 'reviews/review_change_commits.dart';
export 'reviews/review_change_writers.dart';
export 'reviews/review_changes.dart';
export 'reviews/review_check.dart';
export 'reviews/review_check_event.dart';
export 'reviews/review_check_event_kind.dart';
export 'reviews/review_check_found.dart';
export 'reviews/review_check_line.dart';
export 'reviews/review_check_lines.dart';
export 'reviews/review_check_log.dart';
export 'reviews/review_check_log_state.dart';
export 'reviews/review_check_mark.dart';
export 'reviews/review_check_on_base.dart';
export 'reviews/review_check_step.dart';
export 'reviews/review_checks.dart';
export 'reviews/review_checks_move.dart';
export 'reviews/review_checks_row.dart';
export 'reviews/review_checks_state.dart';
export 'reviews/review_close.dart';
export 'reviews/review_code.dart';
export 'reviews/review_code_part.dart';
export 'reviews/review_coming.dart';
export 'reviews/review_coming_step.dart';
export 'reviews/review_commit.dart';
export 'reviews/review_commit_changes.dart';
export 'reviews/review_commit_diff.dart';
export 'reviews/review_event.dart';
export 'reviews/review_event_kind.dart';
export 'reviews/review_file.dart';
export 'reviews/review_file_status.dart';
export 'reviews/review_folder.dart';
export 'reviews/review_folder_view.dart';
export 'reviews/review_found_symbol.dart';
export 'reviews/review_github.dart';
export 'reviews/review_github_comment.dart';
export 'reviews/review_github_thread.dart';
export 'reviews/review_group.dart';
export 'reviews/review_landed.dart';
export 'reviews/review_line.dart';
export 'reviews/review_line_kind.dart';
export 'reviews/review_lines.dart';
export 'reviews/review_linked.dart';
export 'reviews/review_mark.dart';
export 'reviews/review_note_commits.dart';
export 'reviews/review_note_lines.dart';
export 'reviews/review_part_mark.dart';
export 'reviews/review_pending.dart';
export 'reviews/review_picture.dart';
export 'reviews/review_place.dart';
export 'reviews/review_post_comment.dart';
export 'reviews/review_post_reply.dart';
export 'reviews/review_post_review.dart';
export 'reviews/review_post_sheet.dart';
export 'reviews/review_posted.dart';
export 'reviews/review_pull.dart';
export 'reviews/review_push.dart';
export 'reviews/review_push_view.dart';
export 'reviews/review_row.dart';
export 'reviews/review_seen.dart';
export 'reviews/review_side.dart';
export 'reviews/review_size.dart';
export 'reviews/review_source.dart';
export 'reviews/review_state.dart';
export 'reviews/review_state_move.dart';
export 'reviews/review_symbol.dart';
export 'reviews/review_symbol_place.dart';
export 'reviews/review_symbol_use.dart';
export 'reviews/review_talk.dart';
export 'reviews/review_talk_kind.dart';
export 'reviews/review_talk_state.dart';
export 'reviews/review_test_call.dart';
export 'reviews/review_test_file.dart';
export 'reviews/review_test_kind.dart';
export 'reviews/review_test_status.dart';
export 'reviews/review_test_word.dart';
export 'reviews/review_test_word_change.dart';
export 'reviews/review_tests.dart';
export 'reviews/review_text.dart';
export 'reviews/review_token.dart';
export 'reviews/review_token_kind.dart';
export 'reviews/review_unit.dart';
export 'reviews/review_unit_view.dart';
export 'reviews/review_verdict.dart';
export 'reviews/review_view.dart';
export 'reviews/review_view_move.dart';
export 'reviews/reviewed_commit.dart';
export 'reviews/work_event.dart';
export 'reviews/work_event_kind.dart';
export 'reviews/work_folder.dart';
export 'reviews/work_kept.dart';
export 'reviews/work_row.dart';
export 'reviews/work_row_kind.dart';
export 'reviews/work_unit.dart';
export 'reviews/work_waits.dart';
export 'roles/agent_role.dart';
export 'roles/role_template.dart';
export 'roles/roles_event.dart';
export 'roles/roles_event_kind.dart';
export 'roles/starts_fresh.dart';
export 'roles/team_template.dart';
export 'roles/team_template_agent.dart';
export 'roles/template_place.dart';
export 'routines/routine.dart';
export 'routines/routine_line.dart';
export 'routines/routine_move.dart';
export 'routines/routine_step.dart';
export 'routines/routines_event.dart';
export 'routines/routines_event_kind.dart';
export 'row_number.dart';
export 'rows/rule_row.dart';
export 'rows/rule_row_status.dart';
export 'star/star_ask.dart';
export 'star/star_outcome.dart';
export 'state/earlier_units.dart';
export 'state/state_block.dart';
export 'state/state_block_view.dart';
export 'state/state_closed.dart';
export 'state/state_entry.dart';
export 'state/state_entry_kind.dart';
export 'state/state_event.dart';
export 'state/state_event_kind.dart';
export 'state/state_item_kind.dart';
export 'state/state_land.dart';
export 'state/state_land_unit.dart';
export 'state/state_line.dart';
export 'state/state_member.dart';
export 'state/state_news.dart';
export 'state/state_open.dart';
export 'state/state_seen.dart';
export 'state/state_unit.dart';
export 'state/state_wait.dart';
export 'team/house_line.dart';
export 'team/member_ask.dart';
export 'team/team_member.dart';
export 'team/team_member_view.dart';
export 'terminals/chat_terminal.dart';
export 'terminals/terminals_event.dart';
export 'terminals/terminals_event_kind.dart';
export 'threads/chat_thread.dart';
export 'threads/quoted_words.dart';
export 'threads/thread_event.dart';
export 'threads/thread_event_kind.dart';
export 'threads/thread_span.dart';
export 'threads/thread_span_kind.dart';
export 'timing/scroll_stretch.dart';
export 'timing/scrolled_view.dart';
export 'timing/sheet_over.dart';
export 'transcripts/agent_switch.dart';
export 'transcripts/artifact_link.dart';
export 'transcripts/chat_item.dart';
export 'transcripts/chat_item_kind.dart';
export 'transcripts/chat_link.dart';
export 'transcripts/chat_links.dart';
export 'transcripts/chat_map.dart';
export 'transcripts/chat_page.dart';
export 'transcripts/chat_page_lead.dart';
export 'transcripts/chat_transcript.dart';
export 'transcripts/compaction_cause.dart';
export 'transcripts/goal_actor.dart';
export 'transcripts/goal_line.dart';
export 'transcripts/goal_step.dart';
export 'transcripts/held_words.dart';
export 'transcripts/kept_scan.dart';
export 'transcripts/lost_connection_end.dart';
export 'transcripts/lost_connection_line.dart';
export 'transcripts/map_day.dart';
export 'transcripts/map_stretch.dart';
export 'transcripts/scanned_call.dart';
export 'transcripts/scanned_command.dart';
export 'transcripts/scanned_run.dart';
export 'transcripts/scanned_runs.dart';
export 'transcripts/scanned_script.dart';
export 'transcripts/scanned_skill.dart';
export 'transcripts/scanned_wake.dart';
export 'transcripts/stop_line.dart';
export 'transcripts/subscription_line.dart';
export 'transcripts/tool_kind.dart';
export 'transcripts/transcript_part.dart';
export 'units/land_entry.dart';
export 'units/land_entry_index.dart';
export 'units/land_flake.dart';
export 'units/land_part.dart';
export 'units/land_phase.dart';
export 'units/land_place.dart';
export 'units/land_pull_request.dart';
export 'units/land_remade.dart';
export 'units/nightly_run.dart';
export 'units/team_unit.dart';
export 'units/unit_land.dart';
export 'units/unit_line.dart';
export 'units/unit_pull_request.dart';
export 'units/unit_status.dart';
export 'units/unit_step.dart';
export 'units/unit_step_kind.dart';
export 'units/unit_try.dart';
export 'units/unread_cause.dart';
export 'units/wake_ask.dart';
export 'units/wake_kind.dart';

class Protocol extends _is.DatabaseSerializationManager
    implements _is.DatabaseProtocolDeserializationProvider {
  Protocol._();

  factory Protocol() => _instance;

  static final Protocol _instance = Protocol._();

  @override
  _is.ProtocolDeserialization get deserializationMetadata =>
      _is.ProtocolDeserialization.cached(
        this,
        types: const [
          _is.getType<_irb0gbfv.RuddrAccount>,
          _is.getType<_id8disx5.RuddrAccountStage>,
          _is.getType<_i7trc162.RuddrPrice>,
          _is.getType<_ifg6cgrg.AgentCan>,
          _is.getType<_i4bf1f4d.AgentDescriptor>,
          _is.getType<_itog65rr.AgentErrorKind>,
          _is.getType<_i5njomxk.AgentException>,
          _is.getType<_izkpm8ig.AgentKind>,
          _is.getType<_ijrovelc.AgentLog>,
          _is.getType<_ii2fywgk.AgentModels>,
          _is.getType<_iy8n6kxv.AgentSession>,
          _is.getType<_iny3obup.AgentShortcut>,
          _is.getType<_iqpmy2uf.AgentState>,
          _is.getType<_i78drb9x.AgentStatusView>,
          _is.getType<_iezswjo8.AgentStop>,
          _is.getType<_i7toboks.AgentView>,
          _is.getType<_ivp3ei8d.ApprovalRequest>,
          _is.getType<_ixn6xgka.BringInOutcome>,
          _is.getType<_i1cj2i24.BringInResult>,
          _is.getType<_iperzs8b.BringInStart>,
          _is.getType<_it0ouhcs.ChatColumnsBefore>,
          _is.getType<_iuz2xkt3.ChatFresh>,
          _is.getType<_icduexa0.ChatHandover>,
          _is.getType<_i77r6q13.ChatLostConnection>,
          _is.getType<_iz0ttvim.ChatPause>,
          _is.getType<_iz6dwt1j.ChatPick>,
          _is.getType<_io1ypd1q.ChatShortcuts>,
          _is.getType<_ib3gbhvt.ChatStop>,
          _is.getType<_iid90cel.ChatSwitch>,
          _is.getType<_if6fjrzg.ComingIn>,
          _is.getType<_i05vqdbu.FleetEvent>,
          _is.getType<_ibwbjfb4.FleetEventKind>,
          _is.getType<_iz8imw26.FoundAgent>,
          _is.getType<_ie1wktu8.FoundEvent>,
          _is.getType<_i64l1ltz.FoundEventKind>,
          _is.getType<_if64mspp.FoundPlace>,
          _is.getType<_iy34ghes.FoundRepository>,
          _is.getType<_i3bp1x15.FoundVia>,
          _is.getType<_iwdp4nuo.HeldDequeue>,
          _is.getType<_izmubjjy.HeldMessage>,
          _is.getType<_iphg2u0l.HeldState>,
          _is.getType<_i6r409nh.LaunchRequest>,
          _is.getType<_ieu4puon.ListedAgentModel>,
          _is.getType<_iiw4xunc.MessageChip>,
          _is.getType<_iq186e3t.MessageChipKind>,
          _is.getType<_i97kj96s.NextAgent>,
          _is.getType<_ig6ufwoh.PulledMessage>,
          _is.getType<_ivy343fl.PulledMessages>,
          _is.getType<_i57yxfei.RunsOn>,
          _is.getType<_iwyenrhc.SendFate>,
          _is.getType<_i1on0z1k.SendFateKind>,
          _is.getType<_i74gh3uf.SentMessage>,
          _is.getType<_igpz21nt.SessionDefault>,
          _is.getType<_id82vc12.SessionState>,
          _is.getType<_imtaw5iu.ShortcutKind>,
          _is.getType<_iwv41k9o.ShortcutSource>,
          _is.getType<_ib99fkpd.ShortcutsEvent>,
          _is.getType<_iqeuq346.ShortcutsEventKind>,
          _is.getType<_i4ot0f9d.TakenCall>,
          _is.getType<_isqvmmse.TerminalEvent>,
          _is.getType<_ita8ab23.TerminalEventKind>,
          _is.getType<_i1klqora.TerminalView>,
          _is.getType<_i8fkuv63.TerminalViewKind>,
          _is.getType<_iwng0ffk.VersionMove>,
          _is.getType<_ie44jpe2.ApprovalAnswer>,
          _is.getType<_ip0cqfke.ApprovalEnd>,
          _is.getType<_i3i9x6ws.ApprovalKind>,
          _is.getType<_i8sno6ia.ApprovalLine>,
          _is.getType<_idbe0abd.ApprovalOutcome>,
          _is.getType<_i6b87oad.AppPlace>,
          _is.getType<_ik0dxo2n.Call>,
          _is.getType<_inflqq9d.CallEvent>,
          _is.getType<_ijwqrzzu.CallEventKind>,
          _is.getType<_iao5ak7z.CallNamed>,
          _is.getType<_iskhtoa7.CallShow>,
          _is.getType<_iltlxgot.CallSince>,
          _is.getType<_ihlx01hx.CallType>,
          _is.getType<_ir29q5nd.CallView>,
          _is.getType<_iecu561z.Device>,
          _is.getType<_ibbp572x.DevicePlatform>,
          _is.getType<_ir1itzfs.ServerChange>,
          _is.getType<_i8u3euam.ServerChanges>,
          _is.getType<_io54afi8.BackgroundRun>,
          _is.getType<_i8ztw3dw.BackgroundRunKind>,
          _is.getType<_ij2ub1xr.BoxDraft>,
          _is.getType<_i7rtsbcx.CallRun>,
          _is.getType<_i9taiusw.Chat>,
          _is.getType<_iuegxogr.ChatDraft>,
          _is.getType<_ixhji1eo.ChatEvent>,
          _is.getType<_ieicy4bv.ChatEventKind>,
          _is.getType<_ipenmzk2.ChatFound>,
          _is.getType<_io99hmrj.ChatFoundItem>,
          _is.getType<_iaxqba9r.ChatFoundKind>,
          _is.getType<_it7kkm31.ChatFoundMark>,
          _is.getType<_i1ptz1t8.ChatImage>,
          _is.getType<_i8quhv57.ChatIssue>,
          _is.getType<_i7aowtra.ChatListEvent>,
          _is.getType<_isty8tfh.ChatListEventKind>,
          _is.getType<_id8excqf.ChatListRow>,
          _is.getType<_ix5id5zz.ChatOn>,
          _is.getType<_icq36fic.ChatOnKept>,
          _is.getType<_iobie2lg.ChatPull>,
          _is.getType<_i3s4ensb.ChatRowRead>,
          _is.getType<_i3e20nyr.ChatSaid>,
          _is.getType<_iwcvrgwu.ChatStep>,
          _is.getType<_ituiopa6.ChatStepKind>,
          _is.getType<_iw0jtppu.ChatUnit>,
          _is.getType<_ifxh7pdw.ChatsFound>,
          _is.getType<_ibibs95h.CommandPrinted>,
          _is.getType<_iyntk669.Compaction>,
          _is.getType<_i6ydh8df.DraftImage>,
          _is.getType<_iab5fkgq.DraftPlace>,
          _is.getType<_i9fj9wtv.DraftPlaceKind>,
          _is.getType<_ismtyfze.DraftWrite>,
          _is.getType<_iu3d8b2d.DraftsEvent>,
          _is.getType<_ifae4h55.DraftsEventKind>,
          _is.getType<_iqz4l3vb.Interruption>,
          _is.getType<_i5jtqp51.InterruptionCause>,
          _is.getType<_ilux1cnk.LimitWait>,
          _is.getType<_iff9ewbf.MetGoal>,
          _is.getType<_i2qdaurv.ChatDecision>,
          _is.getType<_i9c939uf.ChatDecisionMove>,
          _is.getType<_i6is0m13.ChatGoal>,
          _is.getType<_i9casiav.ChatGoalState>,
          _is.getType<_imhwqpuy.ChatHistory>,
          _is.getType<_ivzap185.ChatLoop>,
          _is.getType<_iea9m5pi.ChatModel>,
          _is.getType<_iha5vow1.ChatModelEvent>,
          _is.getType<_i1ryuxsg.ChatModelEventKind>,
          _is.getType<_ia7fzy07.ChatModelPart>,
          _is.getType<_iqgmjyex.ChatPageMove>,
          _is.getType<_itdwluik.ChatPageState>,
          _is.getType<_i2ohblrl.ChatReview>,
          _is.getType<_its2m41i.ChatState>,
          _is.getType<_i8xqkqti.ChatTurn>,
          _is.getType<_iaxv24bf.ChatView>,
          _is.getType<_itjlei9x.GoalAction>,
          _is.getType<_indnx6qs.HeldChat>,
          _is.getType<_ihhfu33b.NewChatDraft>,
          _is.getType<_i4jwxyjx.PauseAllChoice>,
          _is.getType<_i3ex02kt.PauseAllTold>,
          _is.getType<_i1pnxl6t.PickPhase>,
          _is.getType<_ig0cowym.PictureUp>,
          _is.getType<_imlcyme6.PlaceDraft>,
          _is.getType<_ip2hzpxc.RunEnd>,
          _is.getType<_is067kxn.RunEnding>,
          _is.getType<_ix11dsu8.RunRecord>,
          _is.getType<_iqgrgmcy.StagedMessage>,
          _is.getType<_i33tzfai.SubagentAt>,
          _is.getType<_ilj8u1ii.SubagentEvent>,
          _is.getType<_ivdw3prz.SubagentRun>,
          _is.getType<_i9qy1uxo.SubagentsNow>,
          _is.getType<_igyhimbz.TakenRole>,
          _is.getType<_ihldb9t7.TranscriptMark>,
          _is.getType<_i2wdaqwy.AnsweredThread>,
          _is.getType<_ifofaywz.AnsweredThreadKind>,
          _is.getType<_i0am9l1y.CaptureSize>,
          _is.getType<_ijr8bnqw.CheckAnswer>,
          _is.getType<_ismbzuvx.Decision>,
          _is.getType<_idadqy53.DecisionBlock>,
          _is.getType<_ixxvjhbd.DecisionCode>,
          _is.getType<_i2g96knl.DecisionCommit>,
          _is.getType<_iir6lv4h.DecisionEntry>,
          _is.getType<_i26xl887.DecisionEntryKind>,
          _is.getType<_ivrwypui.DecisionEvent>,
          _is.getType<_ibfjdagy.DecisionEventKind>,
          _is.getType<_i5b3eafs.DecisionKind>,
          _is.getType<_ilqih05k.DecisionMatch>,
          _is.getType<_i5pq6poa.DecisionState>,
          _is.getType<_iirggyxv.DecisionVersion>,
          _is.getType<_i3fmutsc.DecisionViewEvent>,
          _is.getType<_iouhbuty.DecisionViewEventKind>,
          _is.getType<_irdy6fkq.DecisionWaitsOn>,
          _is.getType<_iraho4mw.MatchedIn>,
          _is.getType<_iajc5uk8.SaidDay>,
          _is.getType<_iwvx0u37.TitledOption>,
          _is.getType<_iigzgt1p.AnswerReportOutcome>,
          _is.getType<_i8k3z77e.AnsweredWrong>,
          _is.getType<_ieftgd7d.FilesCode>,
          _is.getType<_i281yib3.FilesEntry>,
          _is.getType<_i6xq80ku.FilesFile>,
          _is.getType<_ieq95g12.FilesFileEvent>,
          _is.getType<_iqr66206.FilesFileEventKind>,
          _is.getType<_ipwg6cop.FilesLinked>,
          _is.getType<_ip6ybbfe.FilesMatch>,
          _is.getType<_i6qlacaj.FilesMatches>,
          _is.getType<_ihh0h2cs.FilesNames>,
          _is.getType<_iimcudou.FilesNoteLines>,
          _is.getType<_i0tfx8nw.FilesNoted>,
          _is.getType<_ifv2531e.FilesTreeEvent>,
          _is.getType<_imzs5doi.FilesTreeEventKind>,
          _is.getType<_iqjan5kk.FilesWorktree>,
          _is.getType<_iebu9ehu.FilesWorktreeKind>,
          _is.getType<_irrqoiq9.NamedFile>,
          _is.getType<_ixohv655.NamedPlace>,
          _is.getType<_i36rypl6.NamedText>,
          _is.getType<_in92y96k.RoutineCallsTimeCameModel>,
          _is.getType<_i7qm067u.Collaborator>,
          _is.getType<_i1cnl8b1.CollaboratorLogin>,
          _is.getType<_iq5qxngv.CollaboratorPlace>,
          _is.getType<_ibp8tggc.CollaboratorStanding>,
          _is.getType<_iniuhj0q.CollaboratorsEvent>,
          _is.getType<_i3fcdrj6.CollaboratorsEventKind>,
          _is.getType<_izwj60ty.IssueAgent>,
          _is.getType<_ipfr0bal.IssueAgentHow>,
          _is.getType<_iy44j1kq.IssueChat>,
          _is.getType<_i4hil7kp.IssueComment>,
          _is.getType<_ibyu4oo4.IssueCopy>,
          _is.getType<_iln68t9t.IssueCopyComment>,
          _is.getType<_ir3plvk2.IssueCopyRead>,
          _is.getType<_i8w51v2d.IssueFound>,
          _is.getType<_idumqfu9.IssueFoundIn>,
          _is.getType<_ixcvq8ny.IssueGiven>,
          _is.getType<_idvieb44.IssueGlance>,
          _is.getType<_iftmie1b.IssueGroup>,
          _is.getType<_impy0val.IssueLooks>,
          _is.getType<_io8tgyrs.IssueNotePlace>,
          _is.getType<_iz0dxfog.IssuePostSheet>,
          _is.getType<_ij8h1vzf.IssueReply>,
          _is.getType<_ikcpceif.IssueReplyDraft>,
          _is.getType<_i00ixar5.IssueRow>,
          _is.getType<_iqzkmego.IssueTab>,
          _is.getType<_i3y88x1a.IssueWord>,
          _is.getType<_i0wxgehl.IssueYours>,
          _is.getType<_iai7w7ge.IssuesEvent>,
          _is.getType<_ig0eamvc.IssuesEventKind>,
          _is.getType<_i6ipkfr8.IssuesFound>,
          _is.getType<_ik93z6nn.PullCopy>,
          _is.getType<_ig5p5mgy.PullRequestAct>,
          _is.getType<_i3lfmblc.PullRequestEvent>,
          _is.getType<_iahhz987.PullRequestEventKind>,
          _is.getType<_i04l6roa.PullRequestIgnore>,
          _is.getType<_inr2scs9.PullRequestIssue>,
          _is.getType<_i8gj18a2.PullRequestLane>,
          _is.getType<_i0oanxh2.PullRequestPerson>,
          _is.getType<_ivx8oo22.PullRequestPin>,
          _is.getType<_iz6lil6r.PullRequestPlace>,
          _is.getType<_i3n68ty0.PullRequestPrepared>,
          _is.getType<_i8691j3s.PullRequestReviewer>,
          _is.getType<_igofs35x.PullRequestRow>,
          _is.getType<_ispbi0ed.PullRequestStanding>,
          _is.getType<_i3inxwxq.PullRequestState>,
          _is.getType<_ia1uixvt.UnpostedEvent>,
          _is.getType<_io94r724.UnpostedEventKind>,
          _is.getType<_ibsrmlfs.UnpostedKind>,
          _is.getType<_i0buhxpv.UnpostedRow>,
          _is.getType<_ixfww8wf.UnpostedState>,
          _is.getType<_iexmk4ky.AccountWatchers>,
          _is.getType<_i1pfxwxd.AgentSessions>,
          _is.getType<_igo6q28x.AgentSignIn>,
          _is.getType<_i1urz4px.AgentSignInWay>,
          _is.getType<_ig2gi11t.AgentSubscription>,
          _is.getType<_iqilxphf.AwakeHeld>,
          _is.getType<_iaf5m9gk.AwakePick>,
          _is.getType<_i8yxadr1.DiskEvent>,
          _is.getType<_i06nsdye.DiskEventKind>,
          _is.getType<_isjs505x.DiskOutage>,
          _is.getType<_ihkb8kzr.DiskPart>,
          _is.getType<_in9bwv1r.DiskPartKind>,
          _is.getType<_i5ljpgbt.DiskReading>,
          _is.getType<_i4qyehz7.DiskTrouble>,
          _is.getType<_i4apepl4.DiskTroubleKind>,
          _is.getType<_ihja130y.Machine>,
          _is.getType<_idzml7vp.MachineAdding>,
          _is.getType<_i08xg42k.MachineAwake>,
          _is.getType<_irhdi6ve.MachineDrive>,
          _is.getType<_ii4j2dhl.MachineEvent>,
          _is.getType<_icbqejlz.MachineEventKind>,
          _is.getType<_i2lzizib.MachineGap>,
          _is.getType<_ifvsg2r5.MachineGroup>,
          _is.getType<_ittzhzmj.MachineHolder>,
          _is.getType<_i9zybpsg.MachineHolderKind>,
          _is.getType<_injglmo5.MachinePart>,
          _is.getType<_izts1xe1.MachinePartKind>,
          _is.getType<_izoc0qqm.MainReading>,
          _is.getType<_i6czu3bj.ProjectDisk>,
          _is.getType<_ijnubevn.ProviderReadState>,
          _is.getType<_inj1xnrb.ProviderReading>,
          _is.getType<_i1vr4tis.ProviderSubscription>,
          _is.getType<_ilb53s7p.RoomWindow>,
          _is.getType<_ie5ocawp.SubscriptionLimit>,
          _is.getType<_im21a5qh.SubscriptionPlan>,
          _is.getType<_i8oxjd3o.UsageWindow>,
          _is.getType<_ipmz32v8.UsageWindowKind>,
          _is.getType<_izod2o0p.WorktreeDisk>,
          _is.getType<_ilvl13mb.DraftGiven>,
          _is.getType<_i5h3fpey.MarkdownChange>,
          _is.getType<_i4cbbxtw.MarkdownSaved>,
          _is.getType<_ig0e5iww.Page>,
          _is.getType<_i9jqdasl.PageEntry>,
          _is.getType<_iepgrjnw.PageEntryKind>,
          _is.getType<_ioagwrax.PageEvent>,
          _is.getType<_i7suu64y.PageEventKind>,
          _is.getType<_i8dh62eg.PageFilePart>,
          _is.getType<_i67crfi2.PageKind>,
          _is.getType<_iev1fdm4.PageNotes>,
          _is.getType<_i3e0tjjv.PageVersion>,
          _is.getType<_ifc85y26.PageViewEvent>,
          _is.getType<_iz9rjmps.PageViewEventKind>,
          _is.getType<_iv05v7cv.PagesStyle>,
          _is.getType<_ixninb5k.PagesStyleChoice>,
          _is.getType<_idqlo371.SaveLine>,
          _is.getType<_irn7o6bo.PairedDevice>,
          _is.getType<_ie08vow4.PairedPhone>,
          _is.getType<_iomllbds.PairedPhonesEvent>,
          _is.getType<_ivyil440.PairedPhonesEventKind>,
          _is.getType<_iohucy14.PairingCode>,
          _is.getType<_i5xdnp6w.PairingQr>,
          _is.getType<_i9k9qys9.PairingStand>,
          _is.getType<_iyyqlhox.PairingState>,
          _is.getType<_iv9l6959.PairingToken>,
          _is.getType<_i0skrqit.PairingWay>,
          _is.getType<_i59hgc8h.PhonePairingEvent>,
          _is.getType<_iwtsw11s.PhonePairingEventKind>,
          _is.getType<_i3vc1mrf.ArtifactsEvent>,
          _is.getType<_ild5ak9t.ArtifactsEventKind>,
          _is.getType<_i36s2wkv.FolderWorkKind>,
          _is.getType<_iarn4dbw.FolderWorkView>,
          _is.getType<_i2wxef9x.GitHubFork>,
          _is.getType<_iiahb00e.Note>,
          _is.getType<_i2vbbbi4.NoteAuthor>,
          _is.getType<_iu8v5227.NotePlace>,
          _is.getType<_ihroa95k.NoteView>,
          _is.getType<_ibn6w34i.PostedIssue>,
          _is.getType<_il77500d.Project>,
          _is.getType<_iwzf5evk.ProjectDeletion>,
          _is.getType<_iei4gihb.ProjectEvent>,
          _is.getType<_isay0ulr.ProjectEventKind>,
          _is.getType<_i4a693ae.ProjectFit>,
          _is.getType<_iv2p20wl.ProjectFolder>,
          _is.getType<_i7jarf71.ProjectGone>,
          _is.getType<_ipfvovj2.ProjectNumbers>,
          _is.getType<_i2hgiy3s.ProjectNumbersEvent>,
          _is.getType<_iaf5tbg4.ProjectNumbersEventKind>,
          _is.getType<_iwd98cku.ProjectPalette>,
          _is.getType<_i4z6w5vh.ProjectRenaming>,
          _is.getType<_iypac0i1.ProjectStep>,
          _is.getType<_i9095ikn.ProjectView>,
          _is.getType<_ind04dd7.RepositoryPulls>,
          _is.getType<_ih60ug28.Review>,
          _is.getType<_iky56yb7.ReviewBlame>,
          _is.getType<_i4a9wbs7.ReviewBlameCommit>,
          _is.getType<_iy3zl9t2.ReviewBox>,
          _is.getType<_ilnq2her.ReviewChange>,
          _is.getType<_ikygpuga.ReviewChangeCommits>,
          _is.getType<_iedpuvyy.ReviewChangeWriters>,
          _is.getType<_i5ivrqxz.ReviewChanges>,
          _is.getType<_igv4ia1e.ReviewCheck>,
          _is.getType<_idrhgj5p.ReviewCheckEvent>,
          _is.getType<_iaing1gp.ReviewCheckEventKind>,
          _is.getType<_iyszw5yl.ReviewCheckFound>,
          _is.getType<_igb5iie5.ReviewCheckLine>,
          _is.getType<_ikndn6u3.ReviewCheckLines>,
          _is.getType<_il2zpxfo.ReviewCheckLog>,
          _is.getType<_i1td0afn.ReviewCheckLogState>,
          _is.getType<_imiz2jz9.ReviewCheckMark>,
          _is.getType<_ief3w3en.ReviewCheckOnBase>,
          _is.getType<_iariqmrx.ReviewCheckStep>,
          _is.getType<_ia62l3k7.ReviewChecks>,
          _is.getType<_is4y63tk.ReviewChecksMove>,
          _is.getType<_irpl5g74.ReviewChecksRow>,
          _is.getType<_i2tbzsf3.ReviewChecksState>,
          _is.getType<_iv3tka8d.ReviewClose>,
          _is.getType<_ioo9tun8.ReviewCode>,
          _is.getType<_iv26w7fn.ReviewCodePart>,
          _is.getType<_ijo948zk.ReviewComing>,
          _is.getType<_iosy0oca.ReviewComingStep>,
          _is.getType<_i1gvg0tt.ReviewCommit>,
          _is.getType<_iaz67c0f.ReviewCommitChanges>,
          _is.getType<_iz0152gx.ReviewCommitDiff>,
          _is.getType<_i0pv2k4n.ReviewEvent>,
          _is.getType<_in0tt7w6.ReviewEventKind>,
          _is.getType<_idwnjs5l.ReviewFile>,
          _is.getType<_iafrekxi.ReviewFileStatus>,
          _is.getType<_ifieldc2.ReviewFolder>,
          _is.getType<_isdmqnj1.ReviewFolderView>,
          _is.getType<_ijb1a1bk.ReviewFoundSymbol>,
          _is.getType<_iwhl2975.ReviewGitHub>,
          _is.getType<_iodztgep.ReviewGitHubComment>,
          _is.getType<_i9ndl5do.ReviewGitHubThread>,
          _is.getType<_isoojfr7.ReviewGroup>,
          _is.getType<_ijdh77j4.ReviewLanded>,
          _is.getType<_inq9r5xv.ReviewLine>,
          _is.getType<_i62g39y0.ReviewLineKind>,
          _is.getType<_iigtmeow.ReviewLines>,
          _is.getType<_iddtv3g7.ReviewLinked>,
          _is.getType<_i98s306x.ReviewMark>,
          _is.getType<_i106tj0i.ReviewNoteCommits>,
          _is.getType<_i2g2h1sv.ReviewNoteLines>,
          _is.getType<_i7dhy9d6.ReviewPartMark>,
          _is.getType<_ihcdp5m2.ReviewPending>,
          _is.getType<_isnhsa2j.ReviewPicture>,
          _is.getType<_iuio2prm.ReviewPlace>,
          _is.getType<_ip563wxo.ReviewPostComment>,
          _is.getType<_iitm34dz.ReviewPostReply>,
          _is.getType<_irp4dsap.ReviewPostReview>,
          _is.getType<_iyoi8x4p.ReviewPostSheet>,
          _is.getType<_ij9cqlgd.ReviewPosted>,
          _is.getType<_irta6286.ReviewPull>,
          _is.getType<_i7vyolpv.ReviewPush>,
          _is.getType<_ip6qijdd.ReviewPushView>,
          _is.getType<_ihqrywpl.ReviewRow>,
          _is.getType<_ib4pe2cb.ReviewSeen>,
          _is.getType<_iwnzkj03.ReviewSide>,
          _is.getType<_i7mhcepg.ReviewSize>,
          _is.getType<_ighdrvox.ReviewSource>,
          _is.getType<_ijvy3j7o.ReviewState>,
          _is.getType<_ix3m44kx.ReviewStateMove>,
          _is.getType<_iz4mag5x.ReviewSymbol>,
          _is.getType<_i7lak8g6.ReviewSymbolPlace>,
          _is.getType<_in6dn2md.ReviewSymbolUse>,
          _is.getType<_ikcajcoq.ReviewTalk>,
          _is.getType<_i6hd6g3u.ReviewTalkKind>,
          _is.getType<_io2u0b8o.ReviewTalkState>,
          _is.getType<_ihod9vqr.ReviewTestCall>,
          _is.getType<_iunv6nh4.ReviewTestFile>,
          _is.getType<_i2xm3gm4.ReviewTestKind>,
          _is.getType<_irvzzkm7.ReviewTestStatus>,
          _is.getType<_isxffccd.ReviewTestWord>,
          _is.getType<_ile0005j.ReviewTestWordChange>,
          _is.getType<_i76fs1b8.ReviewTests>,
          _is.getType<_i3vt4tuk.ReviewText>,
          _is.getType<_igzuigd5.ReviewToken>,
          _is.getType<_iqz0giyj.ReviewTokenKind>,
          _is.getType<_i4zj4y19.ReviewUnit>,
          _is.getType<_if1pg745.ReviewUnitView>,
          _is.getType<_ig2kz3v8.ReviewVerdict>,
          _is.getType<_i5q8ky6w.ReviewView>,
          _is.getType<_ivdy8d6a.ReviewViewMove>,
          _is.getType<_ikmk48kv.ReviewedCommit>,
          _is.getType<_i2sw5gxi.WorkEvent>,
          _is.getType<_ipltfs0v.WorkEventKind>,
          _is.getType<_i0cgvr4e.WorkFolder>,
          _is.getType<_iuzxgfz6.WorkKept>,
          _is.getType<_idrp07bl.WorkRow>,
          _is.getType<_ihwt9qy5.WorkRowKind>,
          _is.getType<_ihuhsxmx.WorkUnit>,
          _is.getType<_ik7i5y50.WorkWaits>,
          _is.getType<_i06nx1t9.AgentRole>,
          _is.getType<_iqirpgzr.RoleTemplate>,
          _is.getType<_izxbl2c5.RolesEvent>,
          _is.getType<_ic1p970h.RolesEventKind>,
          _is.getType<_iwi6nf2z.StartsFresh>,
          _is.getType<_ipqpvh1p.TeamTemplate>,
          _is.getType<_ie4w1wxq.TeamTemplateAgent>,
          _is.getType<_ilkcx22a.TemplatePlace>,
          _is.getType<_i30gpul7.Routine>,
          _is.getType<_ixiauzou.RoutineLine>,
          _is.getType<_ixypgg50.RoutineMove>,
          _is.getType<_i4pf9mwz.RoutineStep>,
          _is.getType<_i5u5ef5q.RoutinesEvent>,
          _is.getType<_ifvgpy0l.RoutinesEventKind>,
          _is.getType<_iqhsauip.RowNumber>,
          _is.getType<_im7gcnvy.RuleRow>,
          _is.getType<_i23eiuma.RuleRowStatus>,
          _is.getType<_ikipbbku.StarAsk>,
          _is.getType<_iblpr2fo.StarOutcome>,
          _is.getType<_i2nxs1bk.EarlierUnits>,
          _is.getType<_inzkjam3.StateBlock>,
          _is.getType<_ifyec8zy.StateBlockView>,
          _is.getType<_i71jmoo3.StateClosed>,
          _is.getType<_idev2tsj.StateEntry>,
          _is.getType<_isgup22x.StateEntryKind>,
          _is.getType<_i9qqlyrr.StateEvent>,
          _is.getType<_iupfs36u.StateEventKind>,
          _is.getType<_i5nkautg.StateItemKind>,
          _is.getType<_i3mw7z9o.StateLand>,
          _is.getType<_ih6sh00x.StateLandUnit>,
          _is.getType<_ia1gwqkw.StateLine>,
          _is.getType<_ikcg568c.StateMember>,
          _is.getType<_inwk0r1c.StateNews>,
          _is.getType<_im4r3kpx.StateOpen>,
          _is.getType<_irrpryll.StateSeen>,
          _is.getType<_i87ijajv.StateUnit>,
          _is.getType<_iwhaw9mb.StateWait>,
          _is.getType<_ik0xk59v.HouseLine>,
          _is.getType<_iijholvw.MemberAsk>,
          _is.getType<_i6x84fa7.TeamMember>,
          _is.getType<_iz3ib3zs.TeamMemberView>,
          _is.getType<_ifonk1qt.ChatTerminal>,
          _is.getType<_i7usbpmn.TerminalsEvent>,
          _is.getType<_i1nm3kow.TerminalsEventKind>,
          _is.getType<_i57mmuz2.ChatThread>,
          _is.getType<_ioe601xb.QuotedWords>,
          _is.getType<_ibld1vu0.ThreadEvent>,
          _is.getType<_i5eujt25.ThreadEventKind>,
          _is.getType<_iyrddyu2.ThreadSpan>,
          _is.getType<_i1ay4d2v.ThreadSpanKind>,
          _is.getType<_i5xifqr2.ScrollStretch>,
          _is.getType<_ifo5fqqg.ScrolledView>,
          _is.getType<_ikgd41hb.SheetOver>,
          _is.getType<_ihhxzbxh.AgentSwitch>,
          _is.getType<_i8luflfn.ArtifactLink>,
          _is.getType<_i9o1x8ky.ChatItem>,
          _is.getType<_isft1r15.ChatItemKind>,
          _is.getType<_i2iyzbpy.ChatLink>,
          _is.getType<_itw8g5u8.ChatLinks>,
          _is.getType<_i1d613q3.ChatMap>,
          _is.getType<_imp8ll7y.ChatPage>,
          _is.getType<_i2omzmyl.ChatPageLead>,
          _is.getType<_i6c78sgh.ChatTranscript>,
          _is.getType<_it4fccl7.CompactionCause>,
          _is.getType<_ihk4ayx9.GoalActor>,
          _is.getType<_is5wx3kk.GoalLine>,
          _is.getType<_iac4ir0q.GoalStep>,
          _is.getType<_iu1cflst.HeldWords>,
          _is.getType<_iwjhxx40.KeptScan>,
          _is.getType<_i6lvuti1.LostConnectionEnd>,
          _is.getType<_iv0tgx7g.LostConnectionLine>,
          _is.getType<_i5wtag5m.MapDay>,
          _is.getType<_i39r3be9.MapStretch>,
          _is.getType<_izp3iumo.ScannedCall>,
          _is.getType<_imas31zy.ScannedCommand>,
          _is.getType<_iccn6c22.ScannedRun>,
          _is.getType<_ie49zq19.ScannedRuns>,
          _is.getType<_ix3g5ccn.ScannedScript>,
          _is.getType<_iv1p218m.ScannedSkill>,
          _is.getType<_i47bjhfp.ScannedWake>,
          _is.getType<_iyno4158.StopLine>,
          _is.getType<_i9oje0rk.SubscriptionLine>,
          _is.getType<_ix9yl91h.ToolKind>,
          _is.getType<_ilp7x3uj.TranscriptPart>,
          _is.getType<_igor8ojn.LandEntry>,
          _is.getType<_iab2orfa.LandEntryIndex>,
          _is.getType<_ie1tql5m.LandFlake>,
          _is.getType<_imflvbqj.LandPart>,
          _is.getType<_i5xd60fo.LandPhase>,
          _is.getType<_io7bxb8w.LandPlace>,
          _is.getType<_i15z8yln.LandPullRequest>,
          _is.getType<_isncf82w.LandRemade>,
          _is.getType<_ivp2r9oe.NightlyRun>,
          _is.getType<_i3jseyln.TeamUnit>,
          _is.getType<_ix6kcl5o.UnitLand>,
          _is.getType<_ij5p11qa.UnitLine>,
          _is.getType<_i2ojpafs.UnitPullRequest>,
          _is.getType<_ifp8tk3f.UnitStatus>,
          _is.getType<_ilhkkugp.UnitStep>,
          _is.getType<_ixpy1uf2.UnitStepKind>,
          _is.getType<_i2h80x4f.UnitTry>,
          _is.getType<_ii8dchqw.UnreadCause>,
          _is.getType<_ixdf9z7o.WakeAsk>,
          _is.getType<_ikwwsa28.WakeKind>,
          _is.getType<_irb0gbfv.RuddrAccount?>,
          _is.getType<_id8disx5.RuddrAccountStage?>,
          _is.getType<_i7trc162.RuddrPrice?>,
          _is.getType<_ifg6cgrg.AgentCan?>,
          _is.getType<_i4bf1f4d.AgentDescriptor?>,
          _is.getType<_itog65rr.AgentErrorKind?>,
          _is.getType<_i5njomxk.AgentException?>,
          _is.getType<_izkpm8ig.AgentKind?>,
          _is.getType<_ijrovelc.AgentLog?>,
          _is.getType<_ii2fywgk.AgentModels?>,
          _is.getType<_iy8n6kxv.AgentSession?>,
          _is.getType<_iny3obup.AgentShortcut?>,
          _is.getType<_iqpmy2uf.AgentState?>,
          _is.getType<_i78drb9x.AgentStatusView?>,
          _is.getType<_iezswjo8.AgentStop?>,
          _is.getType<_i7toboks.AgentView?>,
          _is.getType<_ivp3ei8d.ApprovalRequest?>,
          _is.getType<_ixn6xgka.BringInOutcome?>,
          _is.getType<_i1cj2i24.BringInResult?>,
          _is.getType<_iperzs8b.BringInStart?>,
          _is.getType<_it0ouhcs.ChatColumnsBefore?>,
          _is.getType<_iuz2xkt3.ChatFresh?>,
          _is.getType<_icduexa0.ChatHandover?>,
          _is.getType<_i77r6q13.ChatLostConnection?>,
          _is.getType<_iz0ttvim.ChatPause?>,
          _is.getType<_iz6dwt1j.ChatPick?>,
          _is.getType<_io1ypd1q.ChatShortcuts?>,
          _is.getType<_ib3gbhvt.ChatStop?>,
          _is.getType<_iid90cel.ChatSwitch?>,
          _is.getType<_if6fjrzg.ComingIn?>,
          _is.getType<_i05vqdbu.FleetEvent?>,
          _is.getType<_ibwbjfb4.FleetEventKind?>,
          _is.getType<_iz8imw26.FoundAgent?>,
          _is.getType<_ie1wktu8.FoundEvent?>,
          _is.getType<_i64l1ltz.FoundEventKind?>,
          _is.getType<_if64mspp.FoundPlace?>,
          _is.getType<_iy34ghes.FoundRepository?>,
          _is.getType<_i3bp1x15.FoundVia?>,
          _is.getType<_iwdp4nuo.HeldDequeue?>,
          _is.getType<_izmubjjy.HeldMessage?>,
          _is.getType<_iphg2u0l.HeldState?>,
          _is.getType<_i6r409nh.LaunchRequest?>,
          _is.getType<_ieu4puon.ListedAgentModel?>,
          _is.getType<_iiw4xunc.MessageChip?>,
          _is.getType<_iq186e3t.MessageChipKind?>,
          _is.getType<_i97kj96s.NextAgent?>,
          _is.getType<_ig6ufwoh.PulledMessage?>,
          _is.getType<_ivy343fl.PulledMessages?>,
          _is.getType<_i57yxfei.RunsOn?>,
          _is.getType<_iwyenrhc.SendFate?>,
          _is.getType<_i1on0z1k.SendFateKind?>,
          _is.getType<_i74gh3uf.SentMessage?>,
          _is.getType<_igpz21nt.SessionDefault?>,
          _is.getType<_id82vc12.SessionState?>,
          _is.getType<_imtaw5iu.ShortcutKind?>,
          _is.getType<_iwv41k9o.ShortcutSource?>,
          _is.getType<_ib99fkpd.ShortcutsEvent?>,
          _is.getType<_iqeuq346.ShortcutsEventKind?>,
          _is.getType<_i4ot0f9d.TakenCall?>,
          _is.getType<_isqvmmse.TerminalEvent?>,
          _is.getType<_ita8ab23.TerminalEventKind?>,
          _is.getType<_i1klqora.TerminalView?>,
          _is.getType<_i8fkuv63.TerminalViewKind?>,
          _is.getType<_iwng0ffk.VersionMove?>,
          _is.getType<_ie44jpe2.ApprovalAnswer?>,
          _is.getType<_ip0cqfke.ApprovalEnd?>,
          _is.getType<_i3i9x6ws.ApprovalKind?>,
          _is.getType<_i8sno6ia.ApprovalLine?>,
          _is.getType<_idbe0abd.ApprovalOutcome?>,
          _is.getType<_i6b87oad.AppPlace?>,
          _is.getType<_ik0dxo2n.Call?>,
          _is.getType<_inflqq9d.CallEvent?>,
          _is.getType<_ijwqrzzu.CallEventKind?>,
          _is.getType<_iao5ak7z.CallNamed?>,
          _is.getType<_iskhtoa7.CallShow?>,
          _is.getType<_iltlxgot.CallSince?>,
          _is.getType<_ihlx01hx.CallType?>,
          _is.getType<_ir29q5nd.CallView?>,
          _is.getType<_iecu561z.Device?>,
          _is.getType<_ibbp572x.DevicePlatform?>,
          _is.getType<_ir1itzfs.ServerChange?>,
          _is.getType<_i8u3euam.ServerChanges?>,
          _is.getType<_io54afi8.BackgroundRun?>,
          _is.getType<_i8ztw3dw.BackgroundRunKind?>,
          _is.getType<_ij2ub1xr.BoxDraft?>,
          _is.getType<_i7rtsbcx.CallRun?>,
          _is.getType<_i9taiusw.Chat?>,
          _is.getType<_iuegxogr.ChatDraft?>,
          _is.getType<_ixhji1eo.ChatEvent?>,
          _is.getType<_ieicy4bv.ChatEventKind?>,
          _is.getType<_ipenmzk2.ChatFound?>,
          _is.getType<_io99hmrj.ChatFoundItem?>,
          _is.getType<_iaxqba9r.ChatFoundKind?>,
          _is.getType<_it7kkm31.ChatFoundMark?>,
          _is.getType<_i1ptz1t8.ChatImage?>,
          _is.getType<_i8quhv57.ChatIssue?>,
          _is.getType<_i7aowtra.ChatListEvent?>,
          _is.getType<_isty8tfh.ChatListEventKind?>,
          _is.getType<_id8excqf.ChatListRow?>,
          _is.getType<_ix5id5zz.ChatOn?>,
          _is.getType<_icq36fic.ChatOnKept?>,
          _is.getType<_iobie2lg.ChatPull?>,
          _is.getType<_i3s4ensb.ChatRowRead?>,
          _is.getType<_i3e20nyr.ChatSaid?>,
          _is.getType<_iwcvrgwu.ChatStep?>,
          _is.getType<_ituiopa6.ChatStepKind?>,
          _is.getType<_iw0jtppu.ChatUnit?>,
          _is.getType<_ifxh7pdw.ChatsFound?>,
          _is.getType<_ibibs95h.CommandPrinted?>,
          _is.getType<_iyntk669.Compaction?>,
          _is.getType<_i6ydh8df.DraftImage?>,
          _is.getType<_iab5fkgq.DraftPlace?>,
          _is.getType<_i9fj9wtv.DraftPlaceKind?>,
          _is.getType<_ismtyfze.DraftWrite?>,
          _is.getType<_iu3d8b2d.DraftsEvent?>,
          _is.getType<_ifae4h55.DraftsEventKind?>,
          _is.getType<_iqz4l3vb.Interruption?>,
          _is.getType<_i5jtqp51.InterruptionCause?>,
          _is.getType<_ilux1cnk.LimitWait?>,
          _is.getType<_iff9ewbf.MetGoal?>,
          _is.getType<_i2qdaurv.ChatDecision?>,
          _is.getType<_i9c939uf.ChatDecisionMove?>,
          _is.getType<_i6is0m13.ChatGoal?>,
          _is.getType<_i9casiav.ChatGoalState?>,
          _is.getType<_imhwqpuy.ChatHistory?>,
          _is.getType<_ivzap185.ChatLoop?>,
          _is.getType<_iea9m5pi.ChatModel?>,
          _is.getType<_iha5vow1.ChatModelEvent?>,
          _is.getType<_i1ryuxsg.ChatModelEventKind?>,
          _is.getType<_ia7fzy07.ChatModelPart?>,
          _is.getType<_iqgmjyex.ChatPageMove?>,
          _is.getType<_itdwluik.ChatPageState?>,
          _is.getType<_i2ohblrl.ChatReview?>,
          _is.getType<_its2m41i.ChatState?>,
          _is.getType<_i8xqkqti.ChatTurn?>,
          _is.getType<_iaxv24bf.ChatView?>,
          _is.getType<_itjlei9x.GoalAction?>,
          _is.getType<_indnx6qs.HeldChat?>,
          _is.getType<_ihhfu33b.NewChatDraft?>,
          _is.getType<_i4jwxyjx.PauseAllChoice?>,
          _is.getType<_i3ex02kt.PauseAllTold?>,
          _is.getType<_i1pnxl6t.PickPhase?>,
          _is.getType<_ig0cowym.PictureUp?>,
          _is.getType<_imlcyme6.PlaceDraft?>,
          _is.getType<_ip2hzpxc.RunEnd?>,
          _is.getType<_is067kxn.RunEnding?>,
          _is.getType<_ix11dsu8.RunRecord?>,
          _is.getType<_iqgrgmcy.StagedMessage?>,
          _is.getType<_i33tzfai.SubagentAt?>,
          _is.getType<_ilj8u1ii.SubagentEvent?>,
          _is.getType<_ivdw3prz.SubagentRun?>,
          _is.getType<_i9qy1uxo.SubagentsNow?>,
          _is.getType<_igyhimbz.TakenRole?>,
          _is.getType<_ihldb9t7.TranscriptMark?>,
          _is.getType<_i2wdaqwy.AnsweredThread?>,
          _is.getType<_ifofaywz.AnsweredThreadKind?>,
          _is.getType<_i0am9l1y.CaptureSize?>,
          _is.getType<_ijr8bnqw.CheckAnswer?>,
          _is.getType<_ismbzuvx.Decision?>,
          _is.getType<_idadqy53.DecisionBlock?>,
          _is.getType<_ixxvjhbd.DecisionCode?>,
          _is.getType<_i2g96knl.DecisionCommit?>,
          _is.getType<_iir6lv4h.DecisionEntry?>,
          _is.getType<_i26xl887.DecisionEntryKind?>,
          _is.getType<_ivrwypui.DecisionEvent?>,
          _is.getType<_ibfjdagy.DecisionEventKind?>,
          _is.getType<_i5b3eafs.DecisionKind?>,
          _is.getType<_ilqih05k.DecisionMatch?>,
          _is.getType<_i5pq6poa.DecisionState?>,
          _is.getType<_iirggyxv.DecisionVersion?>,
          _is.getType<_i3fmutsc.DecisionViewEvent?>,
          _is.getType<_iouhbuty.DecisionViewEventKind?>,
          _is.getType<_irdy6fkq.DecisionWaitsOn?>,
          _is.getType<_iraho4mw.MatchedIn?>,
          _is.getType<_iajc5uk8.SaidDay?>,
          _is.getType<_iwvx0u37.TitledOption?>,
          _is.getType<_iigzgt1p.AnswerReportOutcome?>,
          _is.getType<_i8k3z77e.AnsweredWrong?>,
          _is.getType<_ieftgd7d.FilesCode?>,
          _is.getType<_i281yib3.FilesEntry?>,
          _is.getType<_i6xq80ku.FilesFile?>,
          _is.getType<_ieq95g12.FilesFileEvent?>,
          _is.getType<_iqr66206.FilesFileEventKind?>,
          _is.getType<_ipwg6cop.FilesLinked?>,
          _is.getType<_ip6ybbfe.FilesMatch?>,
          _is.getType<_i6qlacaj.FilesMatches?>,
          _is.getType<_ihh0h2cs.FilesNames?>,
          _is.getType<_iimcudou.FilesNoteLines?>,
          _is.getType<_i0tfx8nw.FilesNoted?>,
          _is.getType<_ifv2531e.FilesTreeEvent?>,
          _is.getType<_imzs5doi.FilesTreeEventKind?>,
          _is.getType<_iqjan5kk.FilesWorktree?>,
          _is.getType<_iebu9ehu.FilesWorktreeKind?>,
          _is.getType<_irrqoiq9.NamedFile?>,
          _is.getType<_ixohv655.NamedPlace?>,
          _is.getType<_i36rypl6.NamedText?>,
          _is.getType<_in92y96k.RoutineCallsTimeCameModel?>,
          _is.getType<_i7qm067u.Collaborator?>,
          _is.getType<_i1cnl8b1.CollaboratorLogin?>,
          _is.getType<_iq5qxngv.CollaboratorPlace?>,
          _is.getType<_ibp8tggc.CollaboratorStanding?>,
          _is.getType<_iniuhj0q.CollaboratorsEvent?>,
          _is.getType<_i3fcdrj6.CollaboratorsEventKind?>,
          _is.getType<_izwj60ty.IssueAgent?>,
          _is.getType<_ipfr0bal.IssueAgentHow?>,
          _is.getType<_iy44j1kq.IssueChat?>,
          _is.getType<_i4hil7kp.IssueComment?>,
          _is.getType<_ibyu4oo4.IssueCopy?>,
          _is.getType<_iln68t9t.IssueCopyComment?>,
          _is.getType<_ir3plvk2.IssueCopyRead?>,
          _is.getType<_i8w51v2d.IssueFound?>,
          _is.getType<_idumqfu9.IssueFoundIn?>,
          _is.getType<_ixcvq8ny.IssueGiven?>,
          _is.getType<_idvieb44.IssueGlance?>,
          _is.getType<_iftmie1b.IssueGroup?>,
          _is.getType<_impy0val.IssueLooks?>,
          _is.getType<_io8tgyrs.IssueNotePlace?>,
          _is.getType<_iz0dxfog.IssuePostSheet?>,
          _is.getType<_ij8h1vzf.IssueReply?>,
          _is.getType<_ikcpceif.IssueReplyDraft?>,
          _is.getType<_i00ixar5.IssueRow?>,
          _is.getType<_iqzkmego.IssueTab?>,
          _is.getType<_i3y88x1a.IssueWord?>,
          _is.getType<_i0wxgehl.IssueYours?>,
          _is.getType<_iai7w7ge.IssuesEvent?>,
          _is.getType<_ig0eamvc.IssuesEventKind?>,
          _is.getType<_i6ipkfr8.IssuesFound?>,
          _is.getType<_ik93z6nn.PullCopy?>,
          _is.getType<_ig5p5mgy.PullRequestAct?>,
          _is.getType<_i3lfmblc.PullRequestEvent?>,
          _is.getType<_iahhz987.PullRequestEventKind?>,
          _is.getType<_i04l6roa.PullRequestIgnore?>,
          _is.getType<_inr2scs9.PullRequestIssue?>,
          _is.getType<_i8gj18a2.PullRequestLane?>,
          _is.getType<_i0oanxh2.PullRequestPerson?>,
          _is.getType<_ivx8oo22.PullRequestPin?>,
          _is.getType<_iz6lil6r.PullRequestPlace?>,
          _is.getType<_i3n68ty0.PullRequestPrepared?>,
          _is.getType<_i8691j3s.PullRequestReviewer?>,
          _is.getType<_igofs35x.PullRequestRow?>,
          _is.getType<_ispbi0ed.PullRequestStanding?>,
          _is.getType<_i3inxwxq.PullRequestState?>,
          _is.getType<_ia1uixvt.UnpostedEvent?>,
          _is.getType<_io94r724.UnpostedEventKind?>,
          _is.getType<_ibsrmlfs.UnpostedKind?>,
          _is.getType<_i0buhxpv.UnpostedRow?>,
          _is.getType<_ixfww8wf.UnpostedState?>,
          _is.getType<_iexmk4ky.AccountWatchers?>,
          _is.getType<_i1pfxwxd.AgentSessions?>,
          _is.getType<_igo6q28x.AgentSignIn?>,
          _is.getType<_i1urz4px.AgentSignInWay?>,
          _is.getType<_ig2gi11t.AgentSubscription?>,
          _is.getType<_iqilxphf.AwakeHeld?>,
          _is.getType<_iaf5m9gk.AwakePick?>,
          _is.getType<_i8yxadr1.DiskEvent?>,
          _is.getType<_i06nsdye.DiskEventKind?>,
          _is.getType<_isjs505x.DiskOutage?>,
          _is.getType<_ihkb8kzr.DiskPart?>,
          _is.getType<_in9bwv1r.DiskPartKind?>,
          _is.getType<_i5ljpgbt.DiskReading?>,
          _is.getType<_i4qyehz7.DiskTrouble?>,
          _is.getType<_i4apepl4.DiskTroubleKind?>,
          _is.getType<_ihja130y.Machine?>,
          _is.getType<_idzml7vp.MachineAdding?>,
          _is.getType<_i08xg42k.MachineAwake?>,
          _is.getType<_irhdi6ve.MachineDrive?>,
          _is.getType<_ii4j2dhl.MachineEvent?>,
          _is.getType<_icbqejlz.MachineEventKind?>,
          _is.getType<_i2lzizib.MachineGap?>,
          _is.getType<_ifvsg2r5.MachineGroup?>,
          _is.getType<_ittzhzmj.MachineHolder?>,
          _is.getType<_i9zybpsg.MachineHolderKind?>,
          _is.getType<_injglmo5.MachinePart?>,
          _is.getType<_izts1xe1.MachinePartKind?>,
          _is.getType<_izoc0qqm.MainReading?>,
          _is.getType<_i6czu3bj.ProjectDisk?>,
          _is.getType<_ijnubevn.ProviderReadState?>,
          _is.getType<_inj1xnrb.ProviderReading?>,
          _is.getType<_i1vr4tis.ProviderSubscription?>,
          _is.getType<_ilb53s7p.RoomWindow?>,
          _is.getType<_ie5ocawp.SubscriptionLimit?>,
          _is.getType<_im21a5qh.SubscriptionPlan?>,
          _is.getType<_i8oxjd3o.UsageWindow?>,
          _is.getType<_ipmz32v8.UsageWindowKind?>,
          _is.getType<_izod2o0p.WorktreeDisk?>,
          _is.getType<_ilvl13mb.DraftGiven?>,
          _is.getType<_i5h3fpey.MarkdownChange?>,
          _is.getType<_i4cbbxtw.MarkdownSaved?>,
          _is.getType<_ig0e5iww.Page?>,
          _is.getType<_i9jqdasl.PageEntry?>,
          _is.getType<_iepgrjnw.PageEntryKind?>,
          _is.getType<_ioagwrax.PageEvent?>,
          _is.getType<_i7suu64y.PageEventKind?>,
          _is.getType<_i8dh62eg.PageFilePart?>,
          _is.getType<_i67crfi2.PageKind?>,
          _is.getType<_iev1fdm4.PageNotes?>,
          _is.getType<_i3e0tjjv.PageVersion?>,
          _is.getType<_ifc85y26.PageViewEvent?>,
          _is.getType<_iz9rjmps.PageViewEventKind?>,
          _is.getType<_iv05v7cv.PagesStyle?>,
          _is.getType<_ixninb5k.PagesStyleChoice?>,
          _is.getType<_idqlo371.SaveLine?>,
          _is.getType<_irn7o6bo.PairedDevice?>,
          _is.getType<_ie08vow4.PairedPhone?>,
          _is.getType<_iomllbds.PairedPhonesEvent?>,
          _is.getType<_ivyil440.PairedPhonesEventKind?>,
          _is.getType<_iohucy14.PairingCode?>,
          _is.getType<_i5xdnp6w.PairingQr?>,
          _is.getType<_i9k9qys9.PairingStand?>,
          _is.getType<_iyyqlhox.PairingState?>,
          _is.getType<_iv9l6959.PairingToken?>,
          _is.getType<_i0skrqit.PairingWay?>,
          _is.getType<_i59hgc8h.PhonePairingEvent?>,
          _is.getType<_iwtsw11s.PhonePairingEventKind?>,
          _is.getType<_i3vc1mrf.ArtifactsEvent?>,
          _is.getType<_ild5ak9t.ArtifactsEventKind?>,
          _is.getType<_i36s2wkv.FolderWorkKind?>,
          _is.getType<_iarn4dbw.FolderWorkView?>,
          _is.getType<_i2wxef9x.GitHubFork?>,
          _is.getType<_iiahb00e.Note?>,
          _is.getType<_i2vbbbi4.NoteAuthor?>,
          _is.getType<_iu8v5227.NotePlace?>,
          _is.getType<_ihroa95k.NoteView?>,
          _is.getType<_ibn6w34i.PostedIssue?>,
          _is.getType<_il77500d.Project?>,
          _is.getType<_iwzf5evk.ProjectDeletion?>,
          _is.getType<_iei4gihb.ProjectEvent?>,
          _is.getType<_isay0ulr.ProjectEventKind?>,
          _is.getType<_i4a693ae.ProjectFit?>,
          _is.getType<_iv2p20wl.ProjectFolder?>,
          _is.getType<_i7jarf71.ProjectGone?>,
          _is.getType<_ipfvovj2.ProjectNumbers?>,
          _is.getType<_i2hgiy3s.ProjectNumbersEvent?>,
          _is.getType<_iaf5tbg4.ProjectNumbersEventKind?>,
          _is.getType<_iwd98cku.ProjectPalette?>,
          _is.getType<_i4z6w5vh.ProjectRenaming?>,
          _is.getType<_iypac0i1.ProjectStep?>,
          _is.getType<_i9095ikn.ProjectView?>,
          _is.getType<_ind04dd7.RepositoryPulls?>,
          _is.getType<_ih60ug28.Review?>,
          _is.getType<_iky56yb7.ReviewBlame?>,
          _is.getType<_i4a9wbs7.ReviewBlameCommit?>,
          _is.getType<_iy3zl9t2.ReviewBox?>,
          _is.getType<_ilnq2her.ReviewChange?>,
          _is.getType<_ikygpuga.ReviewChangeCommits?>,
          _is.getType<_iedpuvyy.ReviewChangeWriters?>,
          _is.getType<_i5ivrqxz.ReviewChanges?>,
          _is.getType<_igv4ia1e.ReviewCheck?>,
          _is.getType<_idrhgj5p.ReviewCheckEvent?>,
          _is.getType<_iaing1gp.ReviewCheckEventKind?>,
          _is.getType<_iyszw5yl.ReviewCheckFound?>,
          _is.getType<_igb5iie5.ReviewCheckLine?>,
          _is.getType<_ikndn6u3.ReviewCheckLines?>,
          _is.getType<_il2zpxfo.ReviewCheckLog?>,
          _is.getType<_i1td0afn.ReviewCheckLogState?>,
          _is.getType<_imiz2jz9.ReviewCheckMark?>,
          _is.getType<_ief3w3en.ReviewCheckOnBase?>,
          _is.getType<_iariqmrx.ReviewCheckStep?>,
          _is.getType<_ia62l3k7.ReviewChecks?>,
          _is.getType<_is4y63tk.ReviewChecksMove?>,
          _is.getType<_irpl5g74.ReviewChecksRow?>,
          _is.getType<_i2tbzsf3.ReviewChecksState?>,
          _is.getType<_iv3tka8d.ReviewClose?>,
          _is.getType<_ioo9tun8.ReviewCode?>,
          _is.getType<_iv26w7fn.ReviewCodePart?>,
          _is.getType<_ijo948zk.ReviewComing?>,
          _is.getType<_iosy0oca.ReviewComingStep?>,
          _is.getType<_i1gvg0tt.ReviewCommit?>,
          _is.getType<_iaz67c0f.ReviewCommitChanges?>,
          _is.getType<_iz0152gx.ReviewCommitDiff?>,
          _is.getType<_i0pv2k4n.ReviewEvent?>,
          _is.getType<_in0tt7w6.ReviewEventKind?>,
          _is.getType<_idwnjs5l.ReviewFile?>,
          _is.getType<_iafrekxi.ReviewFileStatus?>,
          _is.getType<_ifieldc2.ReviewFolder?>,
          _is.getType<_isdmqnj1.ReviewFolderView?>,
          _is.getType<_ijb1a1bk.ReviewFoundSymbol?>,
          _is.getType<_iwhl2975.ReviewGitHub?>,
          _is.getType<_iodztgep.ReviewGitHubComment?>,
          _is.getType<_i9ndl5do.ReviewGitHubThread?>,
          _is.getType<_isoojfr7.ReviewGroup?>,
          _is.getType<_ijdh77j4.ReviewLanded?>,
          _is.getType<_inq9r5xv.ReviewLine?>,
          _is.getType<_i62g39y0.ReviewLineKind?>,
          _is.getType<_iigtmeow.ReviewLines?>,
          _is.getType<_iddtv3g7.ReviewLinked?>,
          _is.getType<_i98s306x.ReviewMark?>,
          _is.getType<_i106tj0i.ReviewNoteCommits?>,
          _is.getType<_i2g2h1sv.ReviewNoteLines?>,
          _is.getType<_i7dhy9d6.ReviewPartMark?>,
          _is.getType<_ihcdp5m2.ReviewPending?>,
          _is.getType<_isnhsa2j.ReviewPicture?>,
          _is.getType<_iuio2prm.ReviewPlace?>,
          _is.getType<_ip563wxo.ReviewPostComment?>,
          _is.getType<_iitm34dz.ReviewPostReply?>,
          _is.getType<_irp4dsap.ReviewPostReview?>,
          _is.getType<_iyoi8x4p.ReviewPostSheet?>,
          _is.getType<_ij9cqlgd.ReviewPosted?>,
          _is.getType<_irta6286.ReviewPull?>,
          _is.getType<_i7vyolpv.ReviewPush?>,
          _is.getType<_ip6qijdd.ReviewPushView?>,
          _is.getType<_ihqrywpl.ReviewRow?>,
          _is.getType<_ib4pe2cb.ReviewSeen?>,
          _is.getType<_iwnzkj03.ReviewSide?>,
          _is.getType<_i7mhcepg.ReviewSize?>,
          _is.getType<_ighdrvox.ReviewSource?>,
          _is.getType<_ijvy3j7o.ReviewState?>,
          _is.getType<_ix3m44kx.ReviewStateMove?>,
          _is.getType<_iz4mag5x.ReviewSymbol?>,
          _is.getType<_i7lak8g6.ReviewSymbolPlace?>,
          _is.getType<_in6dn2md.ReviewSymbolUse?>,
          _is.getType<_ikcajcoq.ReviewTalk?>,
          _is.getType<_i6hd6g3u.ReviewTalkKind?>,
          _is.getType<_io2u0b8o.ReviewTalkState?>,
          _is.getType<_ihod9vqr.ReviewTestCall?>,
          _is.getType<_iunv6nh4.ReviewTestFile?>,
          _is.getType<_i2xm3gm4.ReviewTestKind?>,
          _is.getType<_irvzzkm7.ReviewTestStatus?>,
          _is.getType<_isxffccd.ReviewTestWord?>,
          _is.getType<_ile0005j.ReviewTestWordChange?>,
          _is.getType<_i76fs1b8.ReviewTests?>,
          _is.getType<_i3vt4tuk.ReviewText?>,
          _is.getType<_igzuigd5.ReviewToken?>,
          _is.getType<_iqz0giyj.ReviewTokenKind?>,
          _is.getType<_i4zj4y19.ReviewUnit?>,
          _is.getType<_if1pg745.ReviewUnitView?>,
          _is.getType<_ig2kz3v8.ReviewVerdict?>,
          _is.getType<_i5q8ky6w.ReviewView?>,
          _is.getType<_ivdy8d6a.ReviewViewMove?>,
          _is.getType<_ikmk48kv.ReviewedCommit?>,
          _is.getType<_i2sw5gxi.WorkEvent?>,
          _is.getType<_ipltfs0v.WorkEventKind?>,
          _is.getType<_i0cgvr4e.WorkFolder?>,
          _is.getType<_iuzxgfz6.WorkKept?>,
          _is.getType<_idrp07bl.WorkRow?>,
          _is.getType<_ihwt9qy5.WorkRowKind?>,
          _is.getType<_ihuhsxmx.WorkUnit?>,
          _is.getType<_ik7i5y50.WorkWaits?>,
          _is.getType<_i06nx1t9.AgentRole?>,
          _is.getType<_iqirpgzr.RoleTemplate?>,
          _is.getType<_izxbl2c5.RolesEvent?>,
          _is.getType<_ic1p970h.RolesEventKind?>,
          _is.getType<_iwi6nf2z.StartsFresh?>,
          _is.getType<_ipqpvh1p.TeamTemplate?>,
          _is.getType<_ie4w1wxq.TeamTemplateAgent?>,
          _is.getType<_ilkcx22a.TemplatePlace?>,
          _is.getType<_i30gpul7.Routine?>,
          _is.getType<_ixiauzou.RoutineLine?>,
          _is.getType<_ixypgg50.RoutineMove?>,
          _is.getType<_i4pf9mwz.RoutineStep?>,
          _is.getType<_i5u5ef5q.RoutinesEvent?>,
          _is.getType<_ifvgpy0l.RoutinesEventKind?>,
          _is.getType<_iqhsauip.RowNumber?>,
          _is.getType<_im7gcnvy.RuleRow?>,
          _is.getType<_i23eiuma.RuleRowStatus?>,
          _is.getType<_ikipbbku.StarAsk?>,
          _is.getType<_iblpr2fo.StarOutcome?>,
          _is.getType<_i2nxs1bk.EarlierUnits?>,
          _is.getType<_inzkjam3.StateBlock?>,
          _is.getType<_ifyec8zy.StateBlockView?>,
          _is.getType<_i71jmoo3.StateClosed?>,
          _is.getType<_idev2tsj.StateEntry?>,
          _is.getType<_isgup22x.StateEntryKind?>,
          _is.getType<_i9qqlyrr.StateEvent?>,
          _is.getType<_iupfs36u.StateEventKind?>,
          _is.getType<_i5nkautg.StateItemKind?>,
          _is.getType<_i3mw7z9o.StateLand?>,
          _is.getType<_ih6sh00x.StateLandUnit?>,
          _is.getType<_ia1gwqkw.StateLine?>,
          _is.getType<_ikcg568c.StateMember?>,
          _is.getType<_inwk0r1c.StateNews?>,
          _is.getType<_im4r3kpx.StateOpen?>,
          _is.getType<_irrpryll.StateSeen?>,
          _is.getType<_i87ijajv.StateUnit?>,
          _is.getType<_iwhaw9mb.StateWait?>,
          _is.getType<_ik0xk59v.HouseLine?>,
          _is.getType<_iijholvw.MemberAsk?>,
          _is.getType<_i6x84fa7.TeamMember?>,
          _is.getType<_iz3ib3zs.TeamMemberView?>,
          _is.getType<_ifonk1qt.ChatTerminal?>,
          _is.getType<_i7usbpmn.TerminalsEvent?>,
          _is.getType<_i1nm3kow.TerminalsEventKind?>,
          _is.getType<_i57mmuz2.ChatThread?>,
          _is.getType<_ioe601xb.QuotedWords?>,
          _is.getType<_ibld1vu0.ThreadEvent?>,
          _is.getType<_i5eujt25.ThreadEventKind?>,
          _is.getType<_iyrddyu2.ThreadSpan?>,
          _is.getType<_i1ay4d2v.ThreadSpanKind?>,
          _is.getType<_i5xifqr2.ScrollStretch?>,
          _is.getType<_ifo5fqqg.ScrolledView?>,
          _is.getType<_ikgd41hb.SheetOver?>,
          _is.getType<_ihhxzbxh.AgentSwitch?>,
          _is.getType<_i8luflfn.ArtifactLink?>,
          _is.getType<_i9o1x8ky.ChatItem?>,
          _is.getType<_isft1r15.ChatItemKind?>,
          _is.getType<_i2iyzbpy.ChatLink?>,
          _is.getType<_itw8g5u8.ChatLinks?>,
          _is.getType<_i1d613q3.ChatMap?>,
          _is.getType<_imp8ll7y.ChatPage?>,
          _is.getType<_i2omzmyl.ChatPageLead?>,
          _is.getType<_i6c78sgh.ChatTranscript?>,
          _is.getType<_it4fccl7.CompactionCause?>,
          _is.getType<_ihk4ayx9.GoalActor?>,
          _is.getType<_is5wx3kk.GoalLine?>,
          _is.getType<_iac4ir0q.GoalStep?>,
          _is.getType<_iu1cflst.HeldWords?>,
          _is.getType<_iwjhxx40.KeptScan?>,
          _is.getType<_i6lvuti1.LostConnectionEnd?>,
          _is.getType<_iv0tgx7g.LostConnectionLine?>,
          _is.getType<_i5wtag5m.MapDay?>,
          _is.getType<_i39r3be9.MapStretch?>,
          _is.getType<_izp3iumo.ScannedCall?>,
          _is.getType<_imas31zy.ScannedCommand?>,
          _is.getType<_iccn6c22.ScannedRun?>,
          _is.getType<_ie49zq19.ScannedRuns?>,
          _is.getType<_ix3g5ccn.ScannedScript?>,
          _is.getType<_iv1p218m.ScannedSkill?>,
          _is.getType<_i47bjhfp.ScannedWake?>,
          _is.getType<_iyno4158.StopLine?>,
          _is.getType<_i9oje0rk.SubscriptionLine?>,
          _is.getType<_ix9yl91h.ToolKind?>,
          _is.getType<_ilp7x3uj.TranscriptPart?>,
          _is.getType<_igor8ojn.LandEntry?>,
          _is.getType<_iab2orfa.LandEntryIndex?>,
          _is.getType<_ie1tql5m.LandFlake?>,
          _is.getType<_imflvbqj.LandPart?>,
          _is.getType<_i5xd60fo.LandPhase?>,
          _is.getType<_io7bxb8w.LandPlace?>,
          _is.getType<_i15z8yln.LandPullRequest?>,
          _is.getType<_isncf82w.LandRemade?>,
          _is.getType<_ivp2r9oe.NightlyRun?>,
          _is.getType<_i3jseyln.TeamUnit?>,
          _is.getType<_ix6kcl5o.UnitLand?>,
          _is.getType<_ij5p11qa.UnitLine?>,
          _is.getType<_i2ojpafs.UnitPullRequest?>,
          _is.getType<_ifp8tk3f.UnitStatus?>,
          _is.getType<_ilhkkugp.UnitStep?>,
          _is.getType<_ixpy1uf2.UnitStepKind?>,
          _is.getType<_i2h80x4f.UnitTry?>,
          _is.getType<_ii8dchqw.UnreadCause?>,
          _is.getType<_ixdf9z7o.WakeAsk?>,
          _is.getType<_ikwwsa28.WakeKind?>,
          _is.getType<_imtqc230.MachinePlan?>,
          _is.getType<List<_ifg6cgrg.AgentCan>>,
          _is.getType<List<String>>,
          _is.getType<List<String>?>,
          _is.getType<List<_ieu4puon.ListedAgentModel>>,
          _is.getType<List<_ieu4puon.ListedAgentModel>?>,
          _is.getType<List<_ivp3ei8d.ApprovalRequest>>,
          _is.getType<List<_iny3obup.AgentShortcut>>,
          _is.getType<List<_i7toboks.AgentView>>,
          _is.getType<List<_i7toboks.AgentView>?>,
          _is.getType<List<_iy34ghes.FoundRepository>>,
          _is.getType<List<_iy34ghes.FoundRepository>?>,
          _is.getType<List<_iz8imw26.FoundAgent>>,
          _is.getType<List<_iiw4xunc.MessageChip>>,
          _is.getType<List<_iiw4xunc.MessageChip>?>,
          _is.getType<List<_i1ptz1t8.ChatImage>>,
          _is.getType<List<_i1ptz1t8.ChatImage>?>,
          _is.getType<List<int>>,
          _is.getType<List<int>?>,
          _is.getType<List<_iao5ak7z.CallNamed>>,
          _is.getType<List<_iao5ak7z.CallNamed>?>,
          _is.getType<Map<int, String?>>,
          _is.getType<Map<int, String?>?>,
          _is.getType<List<_ir1itzfs.ServerChange>>,
          _is.getType<List<_i6ydh8df.DraftImage>>,
          _is.getType<List<_i6ydh8df.DraftImage>?>,
          _is.getType<List<_iwdp4nuo.HeldDequeue>>,
          _is.getType<List<_iwdp4nuo.HeldDequeue>?>,
          _is.getType<Map<String, DateTime>>,
          _is.getType<Map<String, DateTime>?>,
          _is.getType<List<_iqgrgmcy.StagedMessage>>,
          _is.getType<List<_iqgrgmcy.StagedMessage>?>,
          _is.getType<List<_i9o1x8ky.ChatItem>>,
          _is.getType<List<_i9o1x8ky.ChatItem>?>,
          _is.getType<List<_ivp3ei8d.ApprovalRequest>?>,
          _is.getType<List<_io99hmrj.ChatFoundItem>>,
          _is.getType<List<_it7kkm31.ChatFoundMark>>,
          _is.getType<List<_id8excqf.ChatListRow>>,
          _is.getType<List<_id8excqf.ChatListRow>?>,
          _is.getType<List<_i4bf1f4d.AgentDescriptor>>,
          _is.getType<List<_i4bf1f4d.AgentDescriptor>?>,
          _is.getType<List<_io54afi8.BackgroundRun>>,
          _is.getType<List<_io54afi8.BackgroundRun>?>,
          _is.getType<List<_i6x84fa7.TeamMember>>,
          _is.getType<List<_i6x84fa7.TeamMember>?>,
          _is.getType<List<_i2wdaqwy.AnsweredThread>>,
          _is.getType<List<_i2wdaqwy.AnsweredThread>?>,
          _is.getType<List<_iobie2lg.ChatPull>>,
          _is.getType<List<_i8quhv57.ChatIssue>>,
          _is.getType<Map<String, bool>>,
          _is.getType<List<_ihldb9t7.TranscriptMark>>,
          _is.getType<List<_i3e20nyr.ChatSaid>>,
          _is.getType<List<_imlcyme6.PlaceDraft>>,
          _is.getType<List<_imlcyme6.PlaceDraft>?>,
          _is.getType<List<_iir6lv4h.DecisionEntry>>,
          _is.getType<List<_iir6lv4h.DecisionEntry>?>,
          _is.getType<List<_itjlei9x.GoalAction>>,
          _is.getType<List<_itjlei9x.GoalAction>?>,
          _is.getType<List<_i2qdaurv.ChatDecision>>,
          _is.getType<List<_itdwluik.ChatPageState>>,
          _is.getType<List<_ia7fzy07.ChatModelPart>>,
          _is.getType<List<_ia7fzy07.ChatModelPart>?>,
          _is.getType<List<_i57mmuz2.ChatThread>>,
          _is.getType<List<_i57mmuz2.ChatThread>?>,
          _is.getType<List<_i9jqdasl.PageEntry>>,
          _is.getType<List<_i9jqdasl.PageEntry>?>,
          _is.getType<List<_ifyec8zy.StateBlockView>>,
          _is.getType<List<_i87ijajv.StateUnit>>,
          _is.getType<List<_i3mw7z9o.StateLand>>,
          _is.getType<List<_i3mw7z9o.StateLand>?>,
          _is.getType<List<_i33tzfai.SubagentAt>>,
          _is.getType<List<_iwvx0u37.TitledOption>>,
          _is.getType<List<_iwvx0u37.TitledOption>?>,
          _is.getType<List<_ismbzuvx.Decision>>,
          _is.getType<List<_ismbzuvx.Decision>?>,
          _is.getType<List<_idadqy53.DecisionBlock>>,
          _is.getType<List<_i0am9l1y.CaptureSize>>,
          _is.getType<List<_i0am9l1y.CaptureSize>?>,
          _is.getType<List<_ixxvjhbd.DecisionCode>>,
          _is.getType<List<_ixxvjhbd.DecisionCode>?>,
          _is.getType<List<_i2g96knl.DecisionCommit>>,
          _is.getType<List<_i2g96knl.DecisionCommit>?>,
          _is.getType<List<_igzuigd5.ReviewToken>>,
          _is.getType<List<_iz4mag5x.ReviewSymbol>>,
          _is.getType<List<_iv26w7fn.ReviewCodePart>>,
          _is.getType<List<_iimcudou.FilesNoteLines>>,
          _is.getType<List<_iimcudou.FilesNoteLines>?>,
          _is.getType<List<_ip6ybbfe.FilesMatch>>,
          _is.getType<List<_i281yib3.FilesEntry>>,
          _is.getType<List<_i281yib3.FilesEntry>?>,
          _is.getType<List<_ixohv655.NamedPlace>>,
          _is.getType<List<_i7qm067u.Collaborator>>,
          _is.getType<List<_i7qm067u.Collaborator>?>,
          _is.getType<List<_i4hil7kp.IssueComment>>,
          _is.getType<List<_izwj60ty.IssueAgent>>,
          _is.getType<List<_izwj60ty.IssueAgent>?>,
          _is.getType<List<_i00ixar5.IssueRow>>,
          _is.getType<List<_i00ixar5.IssueRow>?>,
          _is.getType<List<_i8w51v2d.IssueFound>>,
          _is.getType<List<_inr2scs9.PullRequestIssue>>,
          _is.getType<List<_inr2scs9.PullRequestIssue>?>,
          _is.getType<List<_igofs35x.PullRequestRow>>,
          _is.getType<List<_igofs35x.PullRequestRow>?>,
          _is.getType<List<_ig5p5mgy.PullRequestAct>>,
          _is.getType<List<_i8691j3s.PullRequestReviewer>>,
          _is.getType<List<_i0buhxpv.UnpostedRow>>,
          _is.getType<List<_i0buhxpv.UnpostedRow>?>,
          _is.getType<List<_i8oxjd3o.UsageWindow>>,
          _is.getType<List<_i8oxjd3o.UsageWindow>?>,
          _is.getType<List<_i6czu3bj.ProjectDisk>>,
          _is.getType<List<_inj1xnrb.ProviderReading>>,
          _is.getType<List<_inj1xnrb.ProviderReading>?>,
          _is.getType<List<_i2lzizib.MachineGap>>,
          _is.getType<List<_i2lzizib.MachineGap>?>,
          _is.getType<List<_izkpm8ig.AgentKind>>,
          _is.getType<List<_izkpm8ig.AgentKind>?>,
          _is.getType<List<_igo6q28x.AgentSignIn>>,
          _is.getType<List<_igo6q28x.AgentSignIn>?>,
          _is.getType<List<_i1urz4px.AgentSignInWay>>,
          _is.getType<List<_i1urz4px.AgentSignInWay>?>,
          _is.getType<List<_ittzhzmj.MachineHolder>>,
          _is.getType<List<_ittzhzmj.MachineHolder>?>,
          _is.getType<List<_injglmo5.MachinePart>>,
          _is.getType<List<_injglmo5.MachinePart>?>,
          _is.getType<List<_ihkb8kzr.DiskPart>>,
          _is.getType<List<_ihkb8kzr.DiskPart>?>,
          _is.getType<List<_izod2o0p.WorktreeDisk>>,
          _is.getType<List<_i1pfxwxd.AgentSessions>>,
          _is.getType<List<_i1pfxwxd.AgentSessions>?>,
          _is.getType<List<_i1vr4tis.ProviderSubscription>>,
          _is.getType<List<_i1vr4tis.ProviderSubscription>?>,
          _is.getType<List<_i5h3fpey.MarkdownChange>>,
          _is.getType<List<_ilvl13mb.DraftGiven>>,
          _is.getType<List<_ilvl13mb.DraftGiven>?>,
          _is.getType<List<_i5h3fpey.MarkdownChange>?>,
          _is.getType<List<_ig0e5iww.Page>>,
          _is.getType<List<_ig0e5iww.Page>?>,
          _is.getType<List<_ie08vow4.PairedPhone>>,
          _is.getType<List<_ie08vow4.PairedPhone>?>,
          _is.getType<List<_i8luflfn.ArtifactLink>>,
          _is.getType<List<_i8luflfn.ArtifactLink>?>,
          _is.getType<List<_itdwluik.ChatPageState>?>,
          _is.getType<List<_i2qdaurv.ChatDecision>?>,
          _is.getType<List<_i9095ikn.ProjectView>>,
          _is.getType<List<_i9095ikn.ProjectView>?>,
          _is.getType<List<_i4a9wbs7.ReviewBlameCommit>>,
          _is.getType<List<_ijdh77j4.ReviewLanded>>,
          _is.getType<List<_ijdh77j4.ReviewLanded>?>,
          _is.getType<List<_inq9r5xv.ReviewLine>>,
          _is.getType<List<_iedpuvyy.ReviewChangeWriters>>,
          _is.getType<List<String?>>,
          _is.getType<List<_ilnq2her.ReviewChange>>,
          _is.getType<List<_iariqmrx.ReviewCheckStep>>,
          _is.getType<List<_igb5iie5.ReviewCheckLine>>,
          _is.getType<List<_irpl5g74.ReviewChecksRow>>,
          _is.getType<Map<String, String>>,
          _is.getType<List<_iz4mag5x.ReviewSymbol>?>,
          _is.getType<List<_iv26w7fn.ReviewCodePart>?>,
          _is.getType<Map<String, String>?>,
          _is.getType<List<_idwnjs5l.ReviewFile>>,
          _is.getType<List<_ikcajcoq.ReviewTalk>>,
          _is.getType<List<_i9ndl5do.ReviewGitHubThread>>,
          _is.getType<List<_iodztgep.ReviewGitHubComment>>,
          _is.getType<List<_ip563wxo.ReviewPostComment>>,
          _is.getType<List<_iitm34dz.ReviewPostReply>>,
          _is.getType<List<_i1gvg0tt.ReviewCommit>>,
          _is.getType<List<_ib4pe2cb.ReviewSeen>>,
          _is.getType<List<_ib4pe2cb.ReviewSeen>?>,
          _is.getType<List<_ihqrywpl.ReviewRow>>,
          _is.getType<List<_i2g2h1sv.ReviewNoteLines>>,
          _is.getType<List<_i2g2h1sv.ReviewNoteLines>?>,
          _is.getType<List<_i4a9wbs7.ReviewBlameCommit>?>,
          _is.getType<List<_isxffccd.ReviewTestWord>>,
          _is.getType<List<_isxffccd.ReviewTestWord>?>,
          _is.getType<List<_ihod9vqr.ReviewTestCall>>,
          _is.getType<List<_iunv6nh4.ReviewTestFile>>,
          _is.getType<List<_isdmqnj1.ReviewFolderView>>,
          _is.getType<List<_isdmqnj1.ReviewFolderView>?>,
          _is.getType<List<_if1pg745.ReviewUnitView>>,
          _is.getType<List<_if1pg745.ReviewUnitView>?>,
          _is.getType<List<_ip6qijdd.ReviewPushView>>,
          _is.getType<List<_ip6qijdd.ReviewPushView>?>,
          _is.getType<List<_idrp07bl.WorkRow>>,
          _is.getType<List<_idrp07bl.WorkRow>?>,
          _is.getType<List<_i0cgvr4e.WorkFolder>>,
          _is.getType<List<_ihuhsxmx.WorkUnit>>,
          _is.getType<List<_ihuhsxmx.WorkUnit>?>,
          _is.getType<List<_ie4w1wxq.TeamTemplateAgent>>,
          _is.getType<List<_i30gpul7.Routine>>,
          _is.getType<List<_i30gpul7.Routine>?>,
          _is.getType<List<_ikcg568c.StateMember>>,
          _is.getType<List<_ia1gwqkw.StateLine>>,
          _is.getType<List<_idev2tsj.StateEntry>>,
          _is.getType<List<_ifyec8zy.StateBlockView>?>,
          _is.getType<List<_i87ijajv.StateUnit>?>,
          _is.getType<List<_ih6sh00x.StateLandUnit>>,
          _is.getType<List<_ilhkkugp.UnitStep>>,
          _is.getType<List<_ifonk1qt.ChatTerminal>>,
          _is.getType<List<_ifonk1qt.ChatTerminal>?>,
          _is.getType<List<_i2iyzbpy.ChatLink>>,
          _is.getType<List<_i39r3be9.MapStretch>>,
          _is.getType<List<_i5wtag5m.MapDay>>,
          _is.getType<List<_ilp7x3uj.TranscriptPart>>,
          _is.getType<List<_ilp7x3uj.TranscriptPart>?>,
          _is.getType<List<_imas31zy.ScannedCommand>>,
          _is.getType<List<_i47bjhfp.ScannedWake>>,
          _is.getType<List<_i47bjhfp.ScannedWake>?>,
          _is.getType<List<_iv1p218m.ScannedSkill>>,
          _is.getType<List<_iv1p218m.ScannedSkill>?>,
          _is.getType<Map<String, _ix3g5ccn.ScannedScript>>,
          _is.getType<Map<String, _ix3g5ccn.ScannedScript>?>,
          _is.getType<Map<String, int>>,
          _is.getType<Map<String, int>?>,
          _is.getType<Map<String, _izp3iumo.ScannedCall>>,
          _is.getType<Map<String, _izp3iumo.ScannedCall>?>,
          _is.getType<List<_iccn6c22.ScannedRun>>,
          _is.getType<List<_imflvbqj.LandPart>>,
          _is.getType<List<_imflvbqj.LandPart>?>,
          _is.getType<List<_igor8ojn.LandEntry>>,
          _is.getType<List<_igor8ojn.LandEntry>?>,
          _is.getType<List<_ie1tql5m.LandFlake>>,
          _is.getType<List<_ie1tql5m.LandFlake>?>,
          _is.getType<List<_is60tpj7.AgentDescriptor>>,
          _is.getType<List<_ibh8wwow.PulledMessage>>,
          _is.getType<List<int>>,
          _is.getType<List<_ic7lec9i.AgentModels>>,
          _is.getType<List<_iq5rt0mt.ChatImage>>,
          _is.getType<List<_iq5rt0mt.ChatImage>?>,
          _is.getType<List<_ihhibz0x.MessageChip>>,
          _is.getType<List<_ihhibz0x.MessageChip>?>,
          _is.getType<List<_it5512g9.ScrollStretch>>,
          _is.getType<List<_iqihcwyl.DraftImage>>,
          _is.getType<List<_iqihcwyl.DraftImage>?>,
          _is.getType<List<_iodsdy6r.HeldChat>>,
          _is.getType<List<_iodsdy6r.HeldChat>?>,
          _is.getType<List<String>>,
          _is.getType<List<_i5ci4m4n.DecisionMatch>>,
          _is.getType<List<_ibbbyx05.FilesWorktree>>,
          _is.getType<List<_i56rni1b.FilesEntry>>,
          _is.getType<List<_inetmwt8.ReviewSymbolPlace>>,
          _is.getType<List<_ii08vbso.ReviewPlace>>,
          _is.getType<List<_if52gtsk.NamedFile>>,
          _is.getType<List<_i48h6zuz.NamedText>>,
          _is.getType<List<_i5yo7ogr.MarkdownChange>>,
          _is.getType<List<_it08che0.IssueFound>>,
          _is.getType<List<_ix9n3bvk.PullRequestPerson>>,
          _is.getType<List<_i0g739lz.NoteView>>,
          _is.getType<List<_ivib2mdu.NotePlace>>,
          _is.getType<List<_ivib2mdu.NotePlace>?>,
          _is.getType<List<_i5opgst2.ProjectView>>,
          _is.getType<List<_iy62xirw.RepositoryPulls>>,
          _is.getType<List<_ig2k17o8.ProjectFolder>>,
          _is.getType<List<String?>>,
          _is.getType<Map<String, String>>,
          _is.getType<Map<String, String>?>,
          _is.getType<List<_i10q24wr.ReviewFoundSymbol>>,
          _is.getType<List<_ivci8ckf.ReviewCommitChanges>>,
          _is.getType<List<_ibmyhy2k.ReviewText>>,
          _is.getType<List<_inchexlm.AgentRole>>,
          _is.getType<List<_izi3j5yl.TeamTemplate>>,
          _is.getType<List<String>?>,
          _is.getType<List<_ijv1o7nt.StateUnit>>,
          _is.getType<List<_iraysovv.TeamMemberView>>,
          _is.getType<_imtqc230.MachinePlan>,
          _is.getType<_imtqc230.MachinePlanName>,
          _is.getType<_imtqc230.MachinePlanCycle>,
          _is.getType<_imtqc230.SiteLinkPage>,
          _is.getType<_imtqc230.MachinePlan?>,
          _is.getType<_imtqc230.MachinePlanName?>,
          _is.getType<_imtqc230.MachinePlanCycle?>,
          _is.getType<_imtqc230.SiteLinkPage?>,
        ],
        modules: const [_isp.Protocol.new],
        classNames: const [
          'MachinePlan',
          'MachinePlanName',
          'MachinePlanCycle',
          'SiteLinkPage',
          'RuddrAccount',
          'RuddrAccountStage',
          'RuddrPrice',
          'AgentCan',
          'AgentDescriptor',
          'AgentErrorKind',
          'AgentException',
          'AgentKind',
          'AgentLog',
          'AgentModels',
          'AgentSession',
          'AgentShortcut',
          'AgentState',
          'AgentStatusView',
          'AgentStop',
          'AgentView',
          'ApprovalRequest',
          'BringInOutcome',
          'BringInResult',
          'BringInStart',
          'ChatColumnsBefore',
          'ChatFresh',
          'ChatHandover',
          'ChatLostConnection',
          'ChatPause',
          'ChatPick',
          'ChatShortcuts',
          'ChatStop',
          'ChatSwitch',
          'ComingIn',
          'FleetEvent',
          'FleetEventKind',
          'FoundAgent',
          'FoundEvent',
          'FoundEventKind',
          'FoundPlace',
          'FoundRepository',
          'FoundVia',
          'HeldDequeue',
          'HeldMessage',
          'HeldState',
          'LaunchRequest',
          'ListedAgentModel',
          'MessageChip',
          'MessageChipKind',
          'NextAgent',
          'PulledMessage',
          'PulledMessages',
          'RunsOn',
          'SendFate',
          'SendFateKind',
          'SentMessage',
          'SessionDefault',
          'SessionState',
          'ShortcutKind',
          'ShortcutSource',
          'ShortcutsEvent',
          'ShortcutsEventKind',
          'TakenCall',
          'TerminalEvent',
          'TerminalEventKind',
          'TerminalView',
          'TerminalViewKind',
          'VersionMove',
          'ApprovalAnswer',
          'ApprovalEnd',
          'ApprovalKind',
          'ApprovalLine',
          'ApprovalOutcome',
          'AppPlace',
          'Call',
          'CallEvent',
          'CallEventKind',
          'CallNamed',
          'CallShow',
          'CallSince',
          'CallType',
          'CallView',
          'Device',
          'DevicePlatform',
          'ServerChange',
          'ServerChanges',
          'BackgroundRun',
          'BackgroundRunKind',
          'BoxDraft',
          'CallRun',
          'Chat',
          'ChatDraft',
          'ChatEvent',
          'ChatEventKind',
          'ChatFound',
          'ChatFoundItem',
          'ChatFoundKind',
          'ChatFoundMark',
          'ChatImage',
          'ChatIssue',
          'ChatListEvent',
          'ChatListEventKind',
          'ChatListRow',
          'ChatOn',
          'ChatOnKept',
          'ChatPull',
          'ChatRowRead',
          'ChatSaid',
          'ChatStep',
          'ChatStepKind',
          'ChatUnit',
          'ChatsFound',
          'CommandPrinted',
          'Compaction',
          'DraftImage',
          'DraftPlace',
          'DraftPlaceKind',
          'DraftWrite',
          'DraftsEvent',
          'DraftsEventKind',
          'Interruption',
          'InterruptionCause',
          'LimitWait',
          'MetGoal',
          'ChatDecision',
          'ChatDecisionMove',
          'ChatGoal',
          'ChatGoalState',
          'ChatHistory',
          'ChatLoop',
          'ChatModel',
          'ChatModelEvent',
          'ChatModelEventKind',
          'ChatModelPart',
          'ChatPageMove',
          'ChatPageState',
          'ChatReview',
          'ChatState',
          'ChatTurn',
          'ChatView',
          'GoalAction',
          'HeldChat',
          'NewChatDraft',
          'PauseAllChoice',
          'PauseAllTold',
          'PickPhase',
          'PictureUp',
          'PlaceDraft',
          'RunEnd',
          'RunEnding',
          'RunRecord',
          'StagedMessage',
          'SubagentAt',
          'SubagentEvent',
          'SubagentRun',
          'SubagentsNow',
          'TakenRole',
          'TranscriptMark',
          'AnsweredThread',
          'AnsweredThreadKind',
          'CaptureSize',
          'CheckAnswer',
          'Decision',
          'DecisionBlock',
          'DecisionCode',
          'DecisionCommit',
          'DecisionEntry',
          'DecisionEntryKind',
          'DecisionEvent',
          'DecisionEventKind',
          'DecisionKind',
          'DecisionMatch',
          'DecisionState',
          'DecisionVersion',
          'DecisionViewEvent',
          'DecisionViewEventKind',
          'DecisionWaitsOn',
          'MatchedIn',
          'SaidDay',
          'TitledOption',
          'AnswerReportOutcome',
          'AnsweredWrong',
          'FilesCode',
          'FilesEntry',
          'FilesFile',
          'FilesFileEvent',
          'FilesFileEventKind',
          'FilesLinked',
          'FilesMatch',
          'FilesMatches',
          'FilesNames',
          'FilesNoteLines',
          'FilesNoted',
          'FilesTreeEvent',
          'FilesTreeEventKind',
          'FilesWorktree',
          'FilesWorktreeKind',
          'NamedFile',
          'NamedPlace',
          'NamedText',
          'RoutineCallsTimeCameModel',
          'Collaborator',
          'CollaboratorLogin',
          'CollaboratorPlace',
          'CollaboratorStanding',
          'CollaboratorsEvent',
          'CollaboratorsEventKind',
          'IssueAgent',
          'IssueAgentHow',
          'IssueChat',
          'IssueComment',
          'IssueCopy',
          'IssueCopyComment',
          'IssueCopyRead',
          'IssueFound',
          'IssueFoundIn',
          'IssueGiven',
          'IssueGlance',
          'IssueGroup',
          'IssueLooks',
          'IssueNotePlace',
          'IssuePostSheet',
          'IssueReply',
          'IssueReplyDraft',
          'IssueRow',
          'IssueTab',
          'IssueWord',
          'IssueYours',
          'IssuesEvent',
          'IssuesEventKind',
          'IssuesFound',
          'PullCopy',
          'PullRequestAct',
          'PullRequestEvent',
          'PullRequestEventKind',
          'PullRequestIgnore',
          'PullRequestIssue',
          'PullRequestLane',
          'PullRequestPerson',
          'PullRequestPin',
          'PullRequestPlace',
          'PullRequestPrepared',
          'PullRequestReviewer',
          'PullRequestRow',
          'PullRequestStanding',
          'PullRequestState',
          'UnpostedEvent',
          'UnpostedEventKind',
          'UnpostedKind',
          'UnpostedRow',
          'UnpostedState',
          'AccountWatchers',
          'AgentSessions',
          'AgentSignIn',
          'AgentSignInWay',
          'AgentSubscription',
          'AwakeHeld',
          'AwakePick',
          'DiskEvent',
          'DiskEventKind',
          'DiskOutage',
          'DiskPart',
          'DiskPartKind',
          'DiskReading',
          'DiskTrouble',
          'DiskTroubleKind',
          'Machine',
          'MachineAdding',
          'MachineAwake',
          'MachineDrive',
          'MachineEvent',
          'MachineEventKind',
          'MachineGap',
          'MachineGroup',
          'MachineHolder',
          'MachineHolderKind',
          'MachinePart',
          'MachinePartKind',
          'MainReading',
          'ProjectDisk',
          'ProviderReadState',
          'ProviderReading',
          'ProviderSubscription',
          'RoomWindow',
          'SubscriptionLimit',
          'SubscriptionPlan',
          'UsageWindow',
          'UsageWindowKind',
          'WorktreeDisk',
          'DraftGiven',
          'MarkdownChange',
          'MarkdownSaved',
          'Page',
          'PageEntry',
          'PageEntryKind',
          'PageEvent',
          'PageEventKind',
          'PageFilePart',
          'PageKind',
          'PageNotes',
          'PageVersion',
          'PageViewEvent',
          'PageViewEventKind',
          'PagesStyle',
          'PagesStyleChoice',
          'SaveLine',
          'PairedDevice',
          'PairedPhone',
          'PairedPhonesEvent',
          'PairedPhonesEventKind',
          'PairingCode',
          'PairingQr',
          'PairingStand',
          'PairingState',
          'PairingToken',
          'PairingWay',
          'PhonePairingEvent',
          'PhonePairingEventKind',
          'ArtifactsEvent',
          'ArtifactsEventKind',
          'FolderWorkKind',
          'FolderWorkView',
          'GitHubFork',
          'Note',
          'NoteAuthor',
          'NotePlace',
          'NoteView',
          'PostedIssue',
          'Project',
          'ProjectDeletion',
          'ProjectEvent',
          'ProjectEventKind',
          'ProjectFit',
          'ProjectFolder',
          'ProjectGone',
          'ProjectNumbers',
          'ProjectNumbersEvent',
          'ProjectNumbersEventKind',
          'ProjectPalette',
          'ProjectRenaming',
          'ProjectStep',
          'ProjectView',
          'RepositoryPulls',
          'Review',
          'ReviewBlame',
          'ReviewBlameCommit',
          'ReviewBox',
          'ReviewChange',
          'ReviewChangeCommits',
          'ReviewChangeWriters',
          'ReviewChanges',
          'ReviewCheck',
          'ReviewCheckEvent',
          'ReviewCheckEventKind',
          'ReviewCheckFound',
          'ReviewCheckLine',
          'ReviewCheckLines',
          'ReviewCheckLog',
          'ReviewCheckLogState',
          'ReviewCheckMark',
          'ReviewCheckOnBase',
          'ReviewCheckStep',
          'ReviewChecks',
          'ReviewChecksMove',
          'ReviewChecksRow',
          'ReviewChecksState',
          'ReviewClose',
          'ReviewCode',
          'ReviewCodePart',
          'ReviewComing',
          'ReviewComingStep',
          'ReviewCommit',
          'ReviewCommitChanges',
          'ReviewCommitDiff',
          'ReviewEvent',
          'ReviewEventKind',
          'ReviewFile',
          'ReviewFileStatus',
          'ReviewFolder',
          'ReviewFolderView',
          'ReviewFoundSymbol',
          'ReviewGitHub',
          'ReviewGitHubComment',
          'ReviewGitHubThread',
          'ReviewGroup',
          'ReviewLanded',
          'ReviewLine',
          'ReviewLineKind',
          'ReviewLines',
          'ReviewLinked',
          'ReviewMark',
          'ReviewNoteCommits',
          'ReviewNoteLines',
          'ReviewPartMark',
          'ReviewPending',
          'ReviewPicture',
          'ReviewPlace',
          'ReviewPostComment',
          'ReviewPostReply',
          'ReviewPostReview',
          'ReviewPostSheet',
          'ReviewPosted',
          'ReviewPull',
          'ReviewPush',
          'ReviewPushView',
          'ReviewRow',
          'ReviewSeen',
          'ReviewSide',
          'ReviewSize',
          'ReviewSource',
          'ReviewState',
          'ReviewStateMove',
          'ReviewSymbol',
          'ReviewSymbolPlace',
          'ReviewSymbolUse',
          'ReviewTalk',
          'ReviewTalkKind',
          'ReviewTalkState',
          'ReviewTestCall',
          'ReviewTestFile',
          'ReviewTestKind',
          'ReviewTestStatus',
          'ReviewTestWord',
          'ReviewTestWordChange',
          'ReviewTests',
          'ReviewText',
          'ReviewToken',
          'ReviewTokenKind',
          'ReviewUnit',
          'ReviewUnitView',
          'ReviewVerdict',
          'ReviewView',
          'ReviewViewMove',
          'ReviewedCommit',
          'WorkEvent',
          'WorkEventKind',
          'WorkFolder',
          'WorkKept',
          'WorkRow',
          'WorkRowKind',
          'WorkUnit',
          'WorkWaits',
          'AgentRole',
          'RoleTemplate',
          'RolesEvent',
          'RolesEventKind',
          'StartsFresh',
          'TeamTemplate',
          'TeamTemplateAgent',
          'TemplatePlace',
          'Routine',
          'RoutineLine',
          'RoutineMove',
          'RoutineStep',
          'RoutinesEvent',
          'RoutinesEventKind',
          'RowNumber',
          'RuleRow',
          'RuleRowStatus',
          'StarAsk',
          'StarOutcome',
          'EarlierUnits',
          'StateBlock',
          'StateBlockView',
          'StateClosed',
          'StateEntry',
          'StateEntryKind',
          'StateEvent',
          'StateEventKind',
          'StateItemKind',
          'StateLand',
          'StateLandUnit',
          'StateLine',
          'StateMember',
          'StateNews',
          'StateOpen',
          'StateSeen',
          'StateUnit',
          'StateWait',
          'HouseLine',
          'MemberAsk',
          'TeamMember',
          'TeamMemberView',
          'ChatTerminal',
          'TerminalsEvent',
          'TerminalsEventKind',
          'ChatThread',
          'QuotedWords',
          'ThreadEvent',
          'ThreadEventKind',
          'ThreadSpan',
          'ThreadSpanKind',
          'ScrollStretch',
          'ScrolledView',
          'SheetOver',
          'AgentSwitch',
          'ArtifactLink',
          'ChatItem',
          'ChatItemKind',
          'ChatLink',
          'ChatLinks',
          'ChatMap',
          'ChatPage',
          'ChatPageLead',
          'ChatTranscript',
          'CompactionCause',
          'GoalActor',
          'GoalLine',
          'GoalStep',
          'HeldWords',
          'KeptScan',
          'LostConnectionEnd',
          'LostConnectionLine',
          'MapDay',
          'MapStretch',
          'ScannedCall',
          'ScannedCommand',
          'ScannedRun',
          'ScannedRuns',
          'ScannedScript',
          'ScannedSkill',
          'ScannedWake',
          'StopLine',
          'SubscriptionLine',
          'ToolKind',
          'TranscriptPart',
          'LandEntry',
          'LandEntryIndex',
          'LandFlake',
          'LandPart',
          'LandPhase',
          'LandPlace',
          'LandPullRequest',
          'LandRemade',
          'NightlyRun',
          'TeamUnit',
          'UnitLand',
          'UnitLine',
          'UnitPullRequest',
          'UnitStatus',
          'UnitStep',
          'UnitStepKind',
          'UnitTry',
          'UnreadCause',
          'WakeAsk',
          'WakeKind',
        ],
      );

  static List<_isp.TableDefinition> get targetTableDefinitions => [
    ..._ownTableDefinitions,
    ..._isp.Protocol.targetTableDefinitions,
  ];

  static List<_isp.TableDefinition> get _ownTableDefinitions => [
    _isp.TableDefinition(
      name: 'agent_log',
      dartName: 'AgentLog',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'chatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'move',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'who',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'why',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'at',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'fromState',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'toState',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'agent_log_fk_0',
          columns: ['chatId'],
          referenceTable: 'chat',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.cascade,
          matchType: null,
        ),
      ],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'agent_log_chat_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'chatId',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'approval_line',
      dartName: 'ApprovalLine',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'chatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'approvalId',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'askId',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'agentId',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'kind',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:ApprovalKind',
        ),
        _isp.ColumnDefinition(
          name: 'tool',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'summary',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'requestedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'at',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'end',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'protocol:ApprovalEnd?',
        ),
        _isp.ColumnDefinition(
          name: 'wentAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'approval_line_fk_0',
          columns: ['chatId'],
          referenceTable: 'chat',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.cascade,
          matchType: null,
        ),
      ],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'approval_line_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'chatId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'approvalId',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'box_draft',
      dartName: 'BoxDraft',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'kind',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:DraftPlaceKind',
        ),
        _isp.ColumnDefinition(
          name: 'placeId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'key',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'chatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'text',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'title',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'images',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'List<protocol:DraftImage>?',
        ),
        _isp.ColumnDefinition(
          name: 'chips',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'List<protocol:MessageChip>?',
        ),
        _isp.ColumnDefinition(
          name: 'newChat',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'protocol:NewChatDraft?',
        ),
        _isp.ColumnDefinition(
          name: 'extra',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'at',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'version',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'sentAs',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'List<String>?',
        ),
        _isp.ColumnDefinition(
          name: 'leaving',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'write',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'protocol:DraftWrite?',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'box_draft_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'kind',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'placeId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'key',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'call',
      dartName: 'Call',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'type',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:CallType',
        ),
        _isp.ColumnDefinition(
          name: 'item',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'chatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'decisionId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'approvalId',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'at',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'pushedTo',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'List<int>?',
        ),
        _isp.ColumnDefinition(
          name: 'owed',
          columnType: _isp.ColumnType.boolean,
          isNullable: true,
          dartType: 'bool?',
        ),
        _isp.ColumnDefinition(
          name: 'threadId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'sentAs',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'call_item_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'type',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'item',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'call_since',
      dartName: 'CallSince',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'at',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
      ],
      foreignKeys: [],
      indexes: [],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'chat',
      dartName: 'Chat',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'agentKind',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:AgentKind',
        ),
        _isp.ColumnDefinition(
          name: 'cwd',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'createdAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'avatarSeed',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
          columnDefault: '\'chat\'',
        ),
        _isp.ColumnDefinition(
          name: 'name',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'sessionId',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'role',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'roleBody',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'coordinatorChatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'memberName',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'tokenHash',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'tokenSecret',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'projectId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'autoCompact',
          columnType: _isp.ColumnType.boolean,
          isNullable: true,
          dartType: 'bool?',
        ),
        _isp.ColumnDefinition(
          name: 'heldLineId',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'heldDequeues',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'List<protocol:HeldDequeue>?',
        ),
        _isp.ColumnDefinition(
          name: 'draft',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'draftAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'draftVersion',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
          columnDefault: '0',
        ),
        _isp.ColumnDefinition(
          name: 'model',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'effort',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'permissionMode',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'launchKept',
          columnType: _isp.ColumnType.boolean,
          isNullable: false,
          dartType: 'bool',
          columnDefault: 'false',
        ),
        _isp.ColumnDefinition(
          name: 'skillsHash',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'seenAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'answeredAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'answersReadTo',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'newsAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'removedLinks',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'Map<String,DateTime>?',
        ),
        _isp.ColumnDefinition(
          name: 'freshFrom',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'deletedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'staged',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'List<protocol:StagedMessage>?',
        ),
        _isp.ColumnDefinition(
          name: 'leftOutHash',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'agentRecord',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'columnsBefore',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'subscriptionId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'pinnedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'pinnedBy',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'subscriptionPickedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'wroteAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'followsTab',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'followsKept',
          columnType: _isp.ColumnType.boolean,
          isNullable: true,
          dartType: 'bool?',
        ),
        _isp.ColumnDefinition(
          name: 'freshName',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'sendId',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'draftImages',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'List<protocol:DraftImage>?',
        ),
        _isp.ColumnDefinition(
          name: 'draftChips',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'List<protocol:MessageChip>?',
        ),
        _isp.ColumnDefinition(
          name: 'draftExtra',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'draftWrite',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'protocol:DraftWrite?',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'chat_fk_0',
          columns: ['projectId'],
          referenceTable: 'project',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.setNull,
          matchType: null,
        ),
      ],
      indexes: [],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'chat_fresh',
      dartName: 'ChatFresh',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'chatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'at',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'fromSession',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'toldAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'chat_fresh_fk_0',
          columns: ['chatId'],
          referenceTable: 'chat',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.cascade,
          matchType: null,
        ),
      ],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'chat_fresh_chat_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'chatId',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'chat_handover',
      dartName: 'ChatHandover',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'chatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'at',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'inAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'from',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:AgentKind',
        ),
        _isp.ColumnDefinition(
          name: 'to',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:AgentKind',
        ),
        _isp.ColumnDefinition(
          name: 'model',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'effort',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'by',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'fromSession',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'fromModel',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'fromEffort',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'fromPermissionMode',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'fromSubscriptionId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'fromLaunchKept',
          columnType: _isp.ColumnType.boolean,
          isNullable: false,
          dartType: 'bool',
          columnDefault: 'false',
        ),
        _isp.ColumnDefinition(
          name: 'fromRole',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'fromRoleBody',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'fromPinnedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'fromPinnedBy',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'fromSubscriptionPickedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'fromFreshFrom',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'fromSkillsHash',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'fromLeftOutHash',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'saidTo',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'failure',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'refused',
          columnType: _isp.ColumnType.boolean,
          isNullable: false,
          dartType: 'bool',
          columnDefault: 'false',
        ),
        _isp.ColumnDefinition(
          name: 'toldAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'notedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'ended',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'List<String>?',
        ),
        _isp.ColumnDefinition(
          name: 'endedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'chat_handover_fk_0',
          columns: ['chatId'],
          referenceTable: 'chat',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.cascade,
          matchType: null,
        ),
      ],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'chat_handover_chat_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'chatId',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'chat_lost_connection',
      dartName: 'ChatLostConnection',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'chatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'cause',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:InterruptionCause',
        ),
        _isp.ColumnDefinition(
          name: 'since',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'tries',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'words',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'wordsAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'lastTryAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'backAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'backOn',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'endedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'endedFor',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'protocol:LostConnectionEnd?',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'chat_lost_connection_fk_0',
          columns: ['chatId'],
          referenceTable: 'chat',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.cascade,
          matchType: null,
        ),
      ],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'chat_lost_connection_chat_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'chatId',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'chat_on_kept',
      dartName: 'ChatOnKept',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'chatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'told',
          columnType: _isp.ColumnType.json,
          isNullable: false,
          dartType: 'protocol:ChatOn',
        ),
        _isp.ColumnDefinition(
          name: 'off',
          columnType: _isp.ColumnType.json,
          isNullable: false,
          dartType: 'Map<String,DateTime>',
        ),
        _isp.ColumnDefinition(
          name: 'ended',
          columnType: _isp.ColumnType.json,
          isNullable: false,
          dartType: 'Map<String,DateTime>',
        ),
        _isp.ColumnDefinition(
          name: 'opened',
          columnType: _isp.ColumnType.json,
          isNullable: false,
          dartType: 'Map<String,bool>',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'chat_on_kept_fk_0',
          columns: ['chatId'],
          referenceTable: 'chat',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.cascade,
          matchType: null,
        ),
      ],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'chat_on_kept_chat_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'chatId',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'chat_pause',
      dartName: 'ChatPause',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'chatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'pausedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'resumedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'reason',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'chat_pause_fk_0',
          columns: ['chatId'],
          referenceTable: 'chat',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.cascade,
          matchType: null,
        ),
      ],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'chat_pause_chat_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'chatId',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'chat_pick',
      dartName: 'ChatPick',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'chatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'at',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'model',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'effort',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'chat_pick_fk_0',
          columns: ['chatId'],
          referenceTable: 'chat',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.cascade,
          matchType: null,
        ),
      ],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'chat_pick_chat_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'chatId',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'chat_row_read',
      dartName: 'ChatRowRead',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'chatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'readFrom',
          columnType: _isp.ColumnType.json,
          isNullable: false,
          dartType: 'List<protocol:TranscriptMark>',
        ),
        _isp.ColumnDefinition(
          name: 'latestMessage',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'latestMessageAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'latestWords',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'protocol:ChatItem?',
        ),
        _isp.ColumnDefinition(
          name: 'latestLineAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'title',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'contextTokens',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'contextAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'contextModel',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'contextWindow',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'lastTurnEndedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'lineAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'lastTurnEndedIn',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'lastTurnFailedIn',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'lineIn',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'lastTurnFailedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'atRest',
          columnType: _isp.ColumnType.boolean,
          isNullable: true,
          dartType: 'bool?',
        ),
        _isp.ColumnDefinition(
          name: 'restOf',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'running',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'List<protocol:ChatItem>?',
        ),
        _isp.ColumnDefinition(
          name: 'sessionSince',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'sinceOf',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'hasArtifacts',
          columnType: _isp.ColumnType.boolean,
          isNullable: true,
          dartType: 'bool?',
        ),
        _isp.ColumnDefinition(
          name: 'at',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'chat_row_read_fk_0',
          columns: ['chatId'],
          referenceTable: 'chat',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.cascade,
          matchType: null,
        ),
      ],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'chat_row_read_chat_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'chatId',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'chat_stop',
      dartName: 'ChatStop',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'chatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'kind',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'protocol:AgentStop?',
        ),
        _isp.ColumnDefinition(
          name: 'cause',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'protocol:InterruptionCause?',
        ),
        _isp.ColumnDefinition(
          name: 'model',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'agentKind',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:AgentKind',
        ),
        _isp.ColumnDefinition(
          name: 'startLimitSeconds',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'at',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'wentAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'chat_stop_fk_0',
          columns: ['chatId'],
          referenceTable: 'chat',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.cascade,
          matchType: null,
        ),
      ],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'chat_stop_chat_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'chatId',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'chat_switch',
      dartName: 'ChatSwitch',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'chatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'at',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'ranOut',
          columnType: _isp.ColumnType.boolean,
          isNullable: false,
          dartType: 'bool',
        ),
        _isp.ColumnDefinition(
          name: 'subscription',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'line',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'window',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'protocol:UsageWindowKind?',
        ),
        _isp.ColumnDefinition(
          name: 'resetsAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'model',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'effort',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'answer',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'pinned',
          columnType: _isp.ColumnType.boolean,
          isNullable: true,
          dartType: 'bool?',
        ),
        _isp.ColumnDefinition(
          name: 'picked',
          columnType: _isp.ColumnType.boolean,
          isNullable: true,
          dartType: 'bool?',
        ),
        _isp.ColumnDefinition(
          name: 'removed',
          columnType: _isp.ColumnType.boolean,
          isNullable: true,
          dartType: 'bool?',
        ),
        _isp.ColumnDefinition(
          name: 'refused',
          columnType: _isp.ColumnType.boolean,
          isNullable: true,
          dartType: 'bool?',
        ),
        _isp.ColumnDefinition(
          name: 'goesOnWith',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'by',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'waitsFor',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'protocol:LimitWait?',
        ),
        _isp.ColumnDefinition(
          name: 'goesOnAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'threadId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'limitId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'answersYou',
          columnType: _isp.ColumnType.boolean,
          isNullable: true,
          dartType: 'bool?',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'chat_switch_fk_0',
          columns: ['chatId'],
          referenceTable: 'chat',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.cascade,
          matchType: null,
        ),
      ],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'chat_switch_chat_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'chatId',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'chat_thread',
      dartName: 'ChatThread',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'chatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'number',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'topic',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'fromItem',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'fromAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'byAgent',
          columnType: _isp.ColumnType.boolean,
          isNullable: false,
          dartType: 'bool',
        ),
        _isp.ColumnDefinition(
          name: 'openedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'replies',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
          columnDefault: '0',
        ),
        _isp.ColumnDefinition(
          name: 'lastAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'lastByAgent',
          columnType: _isp.ColumnType.boolean,
          isNullable: false,
          dartType: 'bool',
          columnDefault: 'false',
        ),
        _isp.ColumnDefinition(
          name: 'yoursIn',
          columnType: _isp.ColumnType.boolean,
          isNullable: false,
          dartType: 'bool',
          columnDefault: 'false',
        ),
        _isp.ColumnDefinition(
          name: 'agentAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'readAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'resolvedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'resolvedByAgent',
          columnType: _isp.ColumnType.boolean,
          isNullable: true,
          dartType: 'bool?',
        ),
        _isp.ColumnDefinition(
          name: 'lastIn',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'agentIn',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'resolvedIn',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'folder',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'path',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'firstLine',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'lastLine',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'sendId',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'resolveSendId',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'chat_thread_number_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'chatId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'number',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'chat_transcript',
      dartName: 'ChatTranscript',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'chatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'sessionId',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'path',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'source',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'at',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'agent',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'protocol:AgentKind?',
        ),
        _isp.ColumnDefinition(
          name: 'parts',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'List<protocol:TranscriptPart>?',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'chat_transcript_fk_0',
          columns: ['chatId'],
          referenceTable: 'chat',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.cascade,
          matchType: null,
        ),
      ],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'chat_transcript_session_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'chatId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'sessionId',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
        _isp.IndexDefinition(
          indexName: 'chat_transcript_at_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'chatId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'at',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
        _isp.IndexDefinition(
          indexName: 'chat_transcript_held_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'sessionId',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'claude_subscription',
      dartName: 'AgentSubscription',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'agentKind',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:AgentKind',
          columnDefault: '\'claude\'',
        ),
        _isp.ColumnDefinition(
          name: 'name',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'token',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'loginFile',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'addedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'tokenEndsAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'unconfirmedSince',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'refusedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'refusedWith',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'removedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'windows',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'List<protocol:UsageWindow>?',
        ),
        _isp.ColumnDefinition(
          name: 'readAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'accountWindows',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'List<protocol:UsageWindow>?',
        ),
        _isp.ColumnDefinition(
          name: 'plan',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'protocol:SubscriptionPlan?',
        ),
        _isp.ColumnDefinition(
          name: 'planAskedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'planQuestionId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
      ],
      foreignKeys: [],
      indexes: [],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'collaborator_login',
      dartName: 'CollaboratorLogin',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'projectId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'login',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'standing',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:CollaboratorStanding',
        ),
        _isp.ColumnDefinition(
          name: 'movedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'collaborator_login_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'projectId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'login',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'compaction',
      dartName: 'Compaction',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'chatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'cause',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:CompactionCause',
        ),
        _isp.ColumnDefinition(
          name: 'at',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'unit',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'focus',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'seen',
          columnType: _isp.ColumnType.boolean,
          isNullable: true,
          dartType: 'bool?',
        ),
        _isp.ColumnDefinition(
          name: 'endedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'rec',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'compaction_fk_0',
          columns: ['chatId'],
          referenceTable: 'chat',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.cascade,
          matchType: null,
        ),
      ],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'compaction_chat_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'chatId',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'decision',
      dartName: 'Decision',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'projectId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'topic',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'code',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'chatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'state',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:DecisionState',
        ),
        _isp.ColumnDefinition(
          name: 'kind',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:DecisionKind',
        ),
        _isp.ColumnDefinition(
          name: 'checkAnswer',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'protocol:CheckAnswer?',
        ),
        _isp.ColumnDefinition(
          name: 'latestVersion',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'goesOnWith',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'folder',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'watchedUpTo',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
          columnDefault: '0',
        ),
        _isp.ColumnDefinition(
          name: 'sentUpTo',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
          columnDefault: '0',
        ),
        _isp.ColumnDefinition(
          name: 'replyUnseen',
          columnType: _isp.ColumnType.boolean,
          isNullable: false,
          dartType: 'bool',
          columnDefault: 'false',
        ),
        _isp.ColumnDefinition(
          name: 'openedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'openedIn',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'seenVersion',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
          columnDefault: '0',
        ),
        _isp.ColumnDefinition(
          name: 'pageAt',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'pageOn',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'fromNote',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'byServer',
          columnType: _isp.ColumnType.boolean,
          isNullable: true,
          dartType: 'bool?',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'decision_code_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'projectId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'topic',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'code',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'device',
      dartName: 'Device',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'platform',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:DevicePlatform',
        ),
        _isp.ColumnDefinition(
          name: 'fcmToken',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'registeredAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'pairedDeviceId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'noteKey',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'device_token_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'fcmToken',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'disk_outage',
      dartName: 'DiskOutage',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'kind',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:DiskTroubleKind',
        ),
        _isp.ColumnDefinition(
          name: 'since',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'until',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'drive',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'chatIds',
          columnType: _isp.ColumnType.json,
          isNullable: false,
          dartType: 'List<int>',
        ),
        _isp.ColumnDefinition(
          name: 'pushedTo',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'List<int>?',
        ),
      ],
      foreignKeys: [],
      indexes: [],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'held_message',
      dartName: 'HeldMessage',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'chatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'text',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'chips',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'List<protocol:MessageChip>?',
        ),
        _isp.ColumnDefinition(
          name: 'caller',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'fromChatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'fromName',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'at',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'seq',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'state',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:HeldState',
          columnDefault: '\'waiting\'',
        ),
        _isp.ColumnDefinition(
          name: 'sentAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'sentAfter',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'sentReports',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'sentMidTurn',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'forChatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'wakes',
          columnType: _isp.ColumnType.boolean,
          isNullable: false,
          dartType: 'bool',
          columnDefault: 'true',
        ),
        _isp.ColumnDefinition(
          name: 'pulledBack',
          columnType: _isp.ColumnType.boolean,
          isNullable: false,
          dartType: 'bool',
          columnDefault: 'false',
        ),
        _isp.ColumnDefinition(
          name: 'sendId',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'notSent',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'held_message_fk_0',
          columns: ['chatId'],
          referenceTable: 'chat',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.cascade,
          matchType: null,
        ),
      ],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'held_message_chat_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'chatId',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'held_words',
      dartName: 'HeldWords',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'chatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'text',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'at',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'held_words_fk_0',
          columns: ['chatId'],
          referenceTable: 'chat',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.cascade,
          matchType: null,
        ),
      ],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'held_words_chat_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'chatId',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'house_line',
      dartName: 'HouseLine',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'chatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'at',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'kind',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:ChatItemKind',
        ),
        _isp.ColumnDefinition(
          name: 'toName',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'toChatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'text',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'house_line_fk_0',
          columns: ['chatId'],
          referenceTable: 'chat',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.cascade,
          matchType: null,
        ),
      ],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'house_line_chat_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'chatId',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'issue_chat',
      dartName: 'IssueChat',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'projectId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'repository',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'number',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'chatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'started',
          columnType: _isp.ColumnType.boolean,
          isNullable: false,
          dartType: 'bool',
          columnDefault: 'false',
        ),
        _isp.ColumnDefinition(
          name: 'at',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'givenBefore',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'firstNote',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'title',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'issue_chat_fk_0',
          columns: ['chatId'],
          referenceTable: 'chat',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.cascade,
          matchType: null,
        ),
      ],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'issue_chat_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'projectId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'repository',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'number',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'issue_copy',
      dartName: 'IssueCopy',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'repository',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'number',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'title',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'author',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'avatarUrl',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'association',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'labels',
          columnType: _isp.ColumnType.json,
          isNullable: false,
          dartType: 'List<String>',
        ),
        _isp.ColumnDefinition(
          name: 'assignees',
          columnType: _isp.ColumnType.json,
          isNullable: false,
          dartType: 'List<String>',
        ),
        _isp.ColumnDefinition(
          name: 'body',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'openedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'updatedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'comments',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'issue_copy_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'repository',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'number',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'issue_copy_comment',
      dartName: 'IssueCopyComment',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'repository',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'number',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'commentId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'author',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'avatarUrl',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'association',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'body',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'at',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'updatedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'issue_copy_comment_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'repository',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'commentId',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
        _isp.IndexDefinition(
          indexName: 'issue_copy_comment_issue_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'repository',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'number',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'issue_copy_read',
      dartName: 'IssueCopyRead',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'repository',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'readAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'pullsReadAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'pullsSince',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'since',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'login',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'yours',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'collaborators',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'community',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'issue_copy_read_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'repository',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'issue_note_place',
      dartName: 'IssueNotePlace',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'pageId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'note',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'movedTo',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'goneAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'issue_note_place_fk_0',
          columns: ['pageId'],
          referenceTable: 'page',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.cascade,
          matchType: null,
        ),
      ],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'issue_note_place_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'pageId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'note',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'issue_reply_draft',
      dartName: 'IssueReplyDraft',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'projectId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'repository',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'number',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'words',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'writtenAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'byChatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'draftVersion',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'agentWords',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'agentWroteAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'agentChatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'issue_reply_draft_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'projectId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'repository',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'number',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'issue_yours',
      dartName: 'IssueYours',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'projectId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'repository',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'number',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'seenUpTo',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'seenAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'draft',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'draftAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'draftVersion',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
          columnDefault: '0',
        ),
        _isp.ColumnDefinition(
          name: 'draftNote',
          columnType: _isp.ColumnType.boolean,
          isNullable: false,
          dartType: 'bool',
          columnDefault: 'false',
        ),
        _isp.ColumnDefinition(
          name: 'title',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'author',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'avatarUrl',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'closed',
          columnType: _isp.ColumnType.boolean,
          isNullable: true,
          dartType: 'bool?',
        ),
        _isp.ColumnDefinition(
          name: 'draftImages',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'List<protocol:DraftImage>?',
        ),
        _isp.ColumnDefinition(
          name: 'draftChips',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'List<protocol:MessageChip>?',
        ),
        _isp.ColumnDefinition(
          name: 'draftExtra',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'draftWrite',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'protocol:DraftWrite?',
        ),
        _isp.ColumnDefinition(
          name: 'undone',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'List<String>?',
        ),
        _isp.ColumnDefinition(
          name: 'repliedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'repliedUrl',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'repliedWords',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'repliedComment',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'issue_yours_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'projectId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'repository',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'number',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'land_entry_index',
      dartName: 'LandEntryIndex',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'landId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'entry',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'unit',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'patch',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'commit',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'remade',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'protocol:LandRemade?',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'land_entry_index_land_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'landId',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
        _isp.IndexDefinition(
          indexName: 'land_entry_index_commit_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'commit',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
        _isp.IndexDefinition(
          indexName: 'land_entry_index_unit_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'unit',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'patch',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'main_reading',
      dartName: 'MainReading',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'agentKind',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:AgentKind',
          columnDefault: '\'claude\'',
        ),
        _isp.ColumnDefinition(
          name: 'windows',
          columnType: _isp.ColumnType.json,
          isNullable: false,
          dartType: 'List<protocol:UsageWindow>',
        ),
        _isp.ColumnDefinition(
          name: 'readAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'accountWindows',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'List<protocol:UsageWindow>?',
        ),
        _isp.ColumnDefinition(
          name: 'resetsLeft',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'firstResetExpiresAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'resetsReadAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'main_reading_agent_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'agentKind',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'member_ask',
      dartName: 'MemberAsk',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'chatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'coordinatorChatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'type',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:CallType',
        ),
        _isp.ColumnDefinition(
          name: 'item',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'approvalId',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'what',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'at',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'toldAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'forward',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'forwardedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'member_ask_fk_0',
          columns: ['chatId'],
          referenceTable: 'chat',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.cascade,
          matchType: null,
        ),
      ],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'member_ask_item_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'type',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'item',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'met_goal',
      dartName: 'MetGoal',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'chatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'metAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'at',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'durationMs',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'tokens',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'met_goal_fk_0',
          columns: ['chatId'],
          referenceTable: 'chat',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.cascade,
          matchType: null,
        ),
      ],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'met_goal_chat_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'chatId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'metAt',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'nightly_run',
      dartName: 'NightlyRun',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'project',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'night',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'key',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'folder',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'worktree',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'tip',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'startedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'endedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'clean',
          columnType: _isp.ColumnType.boolean,
          isNullable: true,
          dartType: 'bool?',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'nightly_run_key_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'key',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
        _isp.IndexDefinition(
          indexName: 'nightly_run_night_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'project',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'night',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'note',
      dartName: 'Note',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'uuid',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'projectId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'title',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'text',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'images',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'List<String>?',
        ),
        _isp.ColumnDefinition(
          name: 'chips',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'List<protocol:MessageChip>?',
        ),
        _isp.ColumnDefinition(
          name: 'placements',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'List<String>?',
        ),
        _isp.ColumnDefinition(
          name: 'updatedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'rev',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'titleRev',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'titleAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'wordsRev',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'wordsAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'deletedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'byChatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'byBlock',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'byUnit',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'titleWrite',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'protocol:DraftWrite?',
        ),
        _isp.ColumnDefinition(
          name: 'wordsWrite',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'protocol:DraftWrite?',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'note_fk_0',
          columns: ['projectId'],
          referenceTable: 'project',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.cascade,
          matchType: null,
        ),
      ],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'note_uuid_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'uuid',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
        _isp.IndexDefinition(
          indexName: 'note_project_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'projectId',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
        _isp.IndexDefinition(
          indexName: 'note_flag_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'byChatId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'byBlock',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'page',
      dartName: 'Page',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'projectId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'topic',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'chatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'kind',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:PageKind',
          columnDefault: '\'file\'',
        ),
        _isp.ColumnDefinition(
          name: 'file',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'fileRoot',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'folder',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'latestVersion',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'openedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'heldSince',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'seenVersion',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
          columnDefault: '0',
        ),
        _isp.ColumnDefinition(
          name: 'replyUnseen',
          columnType: _isp.ColumnType.boolean,
          isNullable: false,
          dartType: 'bool',
          columnDefault: 'false',
        ),
        _isp.ColumnDefinition(
          name: 'notesReadUpTo',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'watchedUpTo',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
          columnDefault: '0',
        ),
        _isp.ColumnDefinition(
          name: 'notes',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:PageNotes',
          columnDefault: '\'atOnce\'',
        ),
        _isp.ColumnDefinition(
          name: 'sentUpTo',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
          columnDefault: '0',
        ),
        _isp.ColumnDefinition(
          name: 'droppedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'issue',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'repository',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'notesLineKept',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'draftsGiven',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'List<protocol:DraftGiven>?',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'page_topic_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'projectId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'topic',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'pages_style_choice',
      dartName: 'PagesStyleChoice',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'phone',
          columnType: _isp.ColumnType.boolean,
          isNullable: false,
          dartType: 'bool',
        ),
        _isp.ColumnDefinition(
          name: 'style',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:PagesStyle',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'pages_style_choice_phone_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'phone',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'paired_device',
      dartName: 'PairedDevice',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'tokenHash',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'way',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:PairingWay',
        ),
        _isp.ColumnDefinition(
          name: 'platform',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:DevicePlatform',
        ),
        _isp.ColumnDefinition(
          name: 'pairedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'endpointId',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'model',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'lastHereAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'claimHash',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'paired_device_token_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'tokenHash',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'pairing_code',
      dartName: 'PairingCode',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'codeHash',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'deviceId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'expiresAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'pairing_code_hash_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'codeHash',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
        _isp.IndexDefinition(
          indexName: 'pairing_code_device_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'deviceId',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'pause_all_choice',
      dartName: 'PauseAllChoice',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'resumesAfterRestart',
          columnType: _isp.ColumnType.boolean,
          isNullable: false,
          dartType: 'bool',
        ),
      ],
      foreignKeys: [],
      indexes: [],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'project',
      dartName: 'Project',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'name',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'folder',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'gitDir',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'palette',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:ProjectPalette',
        ),
        _isp.ColumnDefinition(
          name: 'color',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'createdAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'flagsSeenAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'sourceRepository',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'forkRepository',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'pickedRepository',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'archivedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'step',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'protocol:ProjectStep?',
        ),
        _isp.ColumnDefinition(
          name: 'deletedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'knownBy',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'approvedAs',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'project_folder_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'folder',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'pull_copy',
      dartName: 'PullCopy',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'repository',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'number',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'title',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'author',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'avatarUrl',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'association',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'draft',
          columnType: _isp.ColumnType.boolean,
          isNullable: false,
          dartType: 'bool',
        ),
        _isp.ColumnDefinition(
          name: 'closing',
          columnType: _isp.ColumnType.json,
          isNullable: false,
          dartType: 'List<int>',
        ),
        _isp.ColumnDefinition(
          name: 'closes',
          columnType: _isp.ColumnType.json,
          isNullable: false,
          dartType: 'List<protocol:PullRequestIssue>',
        ),
        _isp.ColumnDefinition(
          name: 'openedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'updatedAt',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'head',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'move',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'onYou',
          columnType: _isp.ColumnType.boolean,
          isNullable: false,
          dartType: 'bool',
        ),
        _isp.ColumnDefinition(
          name: 'requestedAgain',
          columnType: _isp.ColumnType.boolean,
          isNullable: false,
          dartType: 'bool',
        ),
        _isp.ColumnDefinition(
          name: 'backAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'teamsAsked',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'Map<String,DateTime>?',
        ),
        _isp.ColumnDefinition(
          name: 'standing',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'protocol:PullRequestStanding?',
        ),
        _isp.ColumnDefinition(
          name: 'lines',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'files',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'generatedLines',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'uncounted',
          columnType: _isp.ColumnType.boolean,
          isNullable: false,
          dartType: 'bool',
        ),
        _isp.ColumnDefinition(
          name: 'countedByGit',
          columnType: _isp.ColumnType.boolean,
          isNullable: false,
          dartType: 'bool',
        ),
        _isp.ColumnDefinition(
          name: 'checks',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'doneChecks',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'failedChecks',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'cancelledChecks',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'failingCheck',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'reviewPending',
          columnType: _isp.ColumnType.boolean,
          isNullable: false,
          dartType: 'bool',
        ),
        _isp.ColumnDefinition(
          name: 'pendingComments',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'whole',
          columnType: _isp.ColumnType.boolean,
          isNullable: false,
          dartType: 'bool',
        ),
        _isp.ColumnDefinition(
          name: 'readAs',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'rules',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'headBranch',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'closingElsewhere',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'List<String>?',
        ),
        _isp.ColumnDefinition(
          name: 'closesElsewhere',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'List<protocol:PullRequestIssue>?',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'pull_copy_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'repository',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'number',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'pull_request_ignore',
      dartName: 'PullRequestIgnore',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'projectId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'repository',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'number',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'ignoredAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'pull_request_ignore_number_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'projectId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'repository',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'number',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'pull_request_pin',
      dartName: 'PullRequestPin',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'projectId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'repository',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'number',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'place',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'pull_request_pin_number_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'projectId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'repository',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'number',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'pull_request_prepared',
      dartName: 'PullRequestPrepared',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'repository',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'number',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'preparedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'pull_request_prepared_number_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'repository',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'number',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'review',
      dartName: 'Review',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'pageId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'source',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:ReviewSource',
        ),
        _isp.ColumnDefinition(
          name: 'folder',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'branch',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'baseBranch',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'repository',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'baseRef',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'uncommitted',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'url',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'title',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'worktree',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'base',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'head',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'seenHead',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'seenAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'askedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'openedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'closed',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'protocol:ReviewClose?',
        ),
        _isp.ColumnDefinition(
          name: 'pullClosedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'box',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:ReviewBox',
          columnDefault: '\'note\'',
        ),
        _isp.ColumnDefinition(
          name: 'card',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'protocol:ChatReview?',
        ),
        _isp.ColumnDefinition(
          name: 'ask',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'reviewerChatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'givenBefore',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'cardEnds',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'author',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'avatarUrl',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'association',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'byYou',
          columnType: _isp.ColumnType.boolean,
          isNullable: true,
          dartType: 'bool?',
        ),
        _isp.ColumnDefinition(
          name: 'gitHubSeenAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'review_page_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'pageId',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'review_folder',
      dartName: 'ReviewFolder',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'pageId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'folder',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'branch',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'baseBranch',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'base',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'head',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'uncommitted',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'seenHead',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'seenAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'away',
          columnType: _isp.ColumnType.boolean,
          isNullable: false,
          dartType: 'bool',
          columnDefault: 'false',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'review_folder_page_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'pageId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'folder',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'review_mark',
      dartName: 'ReviewMark',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'pageId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'path',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'change',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'markedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'review_mark_change_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'pageId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'change',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'review_note_commits',
      dartName: 'ReviewNoteCommits',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'pageId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'lines',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'commits',
          columnType: _isp.ColumnType.json,
          isNullable: false,
          dartType: 'List<String>',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'review_note_commits_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'pageId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'lines',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'review_part_mark',
      dartName: 'ReviewPartMark',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'pageId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'change',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'rows',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'review_part_mark_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'pageId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'change',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'rows',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'review_push',
      dartName: 'ReviewPush',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'pageId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'folder',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'at',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'was',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'head',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'onto',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'replaced',
          columnType: _isp.ColumnType.json,
          isNullable: false,
          dartType: 'List<protocol:ReviewCommit>',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'review_push_folder_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'pageId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'folder',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'review_unit',
      dartName: 'ReviewUnit',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'pageId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'unit',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'round',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'base',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'head',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'worktree',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'seenHead',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'seenAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'patchSha',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'review_unit_page_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'pageId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'unit',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'reviewed_commit',
      dartName: 'ReviewedCommit',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'pageId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'commit',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'reviewed_commit_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'pageId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'commit',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'routine',
      dartName: 'Routine',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'chatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'name',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'instructions',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'nextAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'active',
          columnType: _isp.ColumnType.boolean,
          isNullable: false,
          dartType: 'bool',
        ),
        _isp.ColumnDefinition(
          name: 'startsFresh',
          columnType: _isp.ColumnType.boolean,
          isNullable: true,
          dartType: 'bool?',
        ),
        _isp.ColumnDefinition(
          name: 'cron',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'dueAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'startedFresh',
          columnType: _isp.ColumnType.boolean,
          isNullable: true,
          dartType: 'bool?',
        ),
        _isp.ColumnDefinition(
          name: 'deletedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'routine_fk_0',
          columns: ['chatId'],
          referenceTable: 'chat',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.cascade,
          matchType: null,
        ),
      ],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'routine_chat_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'chatId',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'routine_move',
      dartName: 'RoutineMove',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'chatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'at',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'step',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:RoutineStep',
        ),
        _isp.ColumnDefinition(
          name: 'by',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:GoalActor',
        ),
        _isp.ColumnDefinition(
          name: 'name',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'runs',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'routine_move_fk_0',
          columns: ['chatId'],
          referenceTable: 'chat',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.cascade,
          matchType: null,
        ),
      ],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'routine_move_chat_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'chatId',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'row_number',
      dartName: 'RowNumber',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'name',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'last',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'row_number_name_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'name',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'rule_row',
      dartName: 'RuleRow',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'projectId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'doc',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'number',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'section',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'rule',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'place',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'decision',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'status',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:RuleRowStatus',
        ),
        _isp.ColumnDefinition(
          name: 'unit',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'coordinatorChatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'commit',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'evidence',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'addedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'toldAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'rule_row_fk_0',
          columns: ['coordinatorChatId'],
          referenceTable: 'chat',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.setNull,
          matchType: null,
        ),
      ],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'rule_row_number_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'projectId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'doc',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'number',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
        _isp.IndexDefinition(
          indexName: 'rule_row_status_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'projectId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'doc',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'status',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'save_line',
      dartName: 'SaveLine',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'chatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'at',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'line',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'toldAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'save_line_fk_0',
          columns: ['chatId'],
          referenceTable: 'chat',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.cascade,
          matchType: null,
        ),
      ],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'save_line_chat_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'chatId',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'sent_message',
      dartName: 'SentMessage',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'sendId',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'chatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'at',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'waits',
          columnType: _isp.ColumnType.boolean,
          isNullable: true,
          dartType: 'bool?',
        ),
        _isp.ColumnDefinition(
          name: 'given',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'handed',
          columnType: _isp.ColumnType.boolean,
          isNullable: false,
          dartType: 'bool',
          columnDefault: 'false',
        ),
        _isp.ColumnDefinition(
          name: 'typedItem',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'refused',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'leftInBox',
          columnType: _isp.ColumnType.boolean,
          isNullable: false,
          dartType: 'bool',
          columnDefault: 'false',
        ),
        _isp.ColumnDefinition(
          name: 'canceled',
          columnType: _isp.ColumnType.boolean,
          isNullable: false,
          dartType: 'bool',
          columnDefault: 'false',
        ),
        _isp.ColumnDefinition(
          name: 'draftVersion',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'stopsLoop',
          columnType: _isp.ColumnType.boolean,
          isNullable: false,
          dartType: 'bool',
          columnDefault: 'false',
        ),
        _isp.ColumnDefinition(
          name: 'stopLine',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'setsLoopAgain',
          columnType: _isp.ColumnType.boolean,
          isNullable: false,
          dartType: 'bool',
          columnDefault: 'false',
        ),
        _isp.ColumnDefinition(
          name: 'unseenAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'unseenAfter',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'sent_message_fk_0',
          columns: ['chatId'],
          referenceTable: 'chat',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.cascade,
          matchType: null,
        ),
      ],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'sent_message_send_id_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'sendId',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
        _isp.IndexDefinition(
          indexName: 'sent_message_at_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'at',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'session_default',
      dartName: 'SessionDefault',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'agent',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:AgentKind',
        ),
        _isp.ColumnDefinition(
          name: 'model',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'effort',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'at',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'session_default_agent_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'agent',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'state_block',
      dartName: 'StateBlock',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'chatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'block',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'title',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'members',
          columnType: _isp.ColumnType.json,
          isNullable: false,
          dartType: 'List<protocol:StateMember>',
        ),
        _isp.ColumnDefinition(
          name: 'latestVersion',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'changedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'droppedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'folder',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'typedUpTo',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
          columnDefault: '0',
        ),
        _isp.ColumnDefinition(
          name: 'kind',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:StateItemKind',
          columnDefault: '\'fix\'',
        ),
        _isp.ColumnDefinition(
          name: 'upNext',
          columnType: _isp.ColumnType.boolean,
          isNullable: false,
          dartType: 'bool',
          columnDefault: 'false',
        ),
        _isp.ColumnDefinition(
          name: 'waits',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'readVersion',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
          columnDefault: '0',
        ),
        _isp.ColumnDefinition(
          name: 'questionsFrom',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
          columnDefault: '1',
        ),
        _isp.ColumnDefinition(
          name: 'goneAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'state_block_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'chatId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'block',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'state_closed',
      dartName: 'StateClosed',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'chatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'closedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'state_closed_chat_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'chatId',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'state_open',
      dartName: 'StateOpen',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'chatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'at',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'items',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'contextTokens',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'state_open_at_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'at',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
        _isp.IndexDefinition(
          indexName: 'state_open_chat_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'chatId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'at',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'state_seen',
      dartName: 'StateSeen',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'chatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'seenAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'state_seen_chat_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'chatId',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'subscription_limit',
      dartName: 'SubscriptionLimit',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'vendor',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:AgentKind',
        ),
        _isp.ColumnDefinition(
          name: 'subscriptionId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'chatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'window',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'protocol:UsageWindowKind?',
        ),
        _isp.ColumnDefinition(
          name: 'model',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'until',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'at',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'subscription_limit_fk_0',
          columns: ['chatId'],
          referenceTable: 'chat',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.setNull,
          matchType: null,
        ),
      ],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'subscription_limit_until_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'until',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
        _isp.IndexDefinition(
          indexName: 'subscription_limit_report_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'chatId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'at',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'taken_call',
      dartName: 'TakenCall',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'sendId',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'at',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'answer',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'taken_call_send_id_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'sendId',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
        _isp.IndexDefinition(
          indexName: 'taken_call_at_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'at',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'team_unit',
      dartName: 'TeamUnit',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'coordinatorChatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'name',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'title',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'member',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'reviewer',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'lane',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'kind',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:StateItemKind',
          columnDefault: '\'feature\'',
        ),
        _isp.ColumnDefinition(
          name: 'status',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:UnitStatus',
        ),
        _isp.ColumnDefinition(
          name: 'heldFrom',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'protocol:UnitStatus?',
        ),
        _isp.ColumnDefinition(
          name: 'heldUntil',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'goesInWith',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'place',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'overUnit',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'afterLand',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'item',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'round',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'patchSha',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'reportSha',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'addedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'startedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'doneAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'passedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'landedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'landFailed',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'landsBefore',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'List<String>?',
        ),
        _isp.ColumnDefinition(
          name: 'pullRequest',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'protocol:UnitPullRequest?',
        ),
        _isp.ColumnDefinition(
          name: 'handedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'steppedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'stalledAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'wokeAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'team_unit_fk_0',
          columns: ['coordinatorChatId'],
          referenceTable: 'chat',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.cascade,
          matchType: null,
        ),
      ],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'team_unit_name_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'coordinatorChatId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'name',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'thread_span',
      dartName: 'ThreadSpan',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'threadId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'chatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'path',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'start',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'end',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'at',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'kind',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:ThreadSpanKind',
        ),
        _isp.ColumnDefinition(
          name: 'answered',
          columnType: _isp.ColumnType.boolean,
          isNullable: false,
          dartType: 'bool',
          columnDefault: 'false',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'thread_span_chat_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'chatId',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
        _isp.IndexDefinition(
          indexName: 'thread_span_start_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'threadId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'path',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'start',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'transcript_scan',
      dartName: 'KeptScan',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'chatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'path',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'reading',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'readTo',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'mark',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'commands',
          columnType: _isp.ColumnType.json,
          isNullable: false,
          dartType: 'List<protocol:ScannedCommand>',
        ),
        _isp.ColumnDefinition(
          name: 'stopping',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'List<String>?',
        ),
        _isp.ColumnDefinition(
          name: 'wakes',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'List<protocol:ScannedWake>?',
        ),
        _isp.ColumnDefinition(
          name: 'skills',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'List<protocol:ScannedSkill>?',
        ),
        _isp.ColumnDefinition(
          name: 'told',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'List<protocol:ScannedSkill>?',
        ),
        _isp.ColumnDefinition(
          name: 'place',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'pending',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'Map<String,protocol:ScannedScript>?',
        ),
        _isp.ColumnDefinition(
          name: 'open',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'Map<String,int>?',
        ),
        _isp.ColumnDefinition(
          name: 'calls',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'Map<String,protocol:ScannedCall>?',
        ),
        _isp.ColumnDefinition(
          name: 'polls',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'Map<String,int>?',
        ),
        _isp.ColumnDefinition(
          name: 'cells',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'Map<String,protocol:ScannedScript>?',
        ),
        _isp.ColumnDefinition(
          name: 'ended',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'Map<String,int>?',
        ),
        _isp.ColumnDefinition(
          name: 'scriptEnds',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'Map<String,String>?',
        ),
        _isp.ColumnDefinition(
          name: 'ran',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'protocol:ScannedRuns?',
        ),
        _isp.ColumnDefinition(
          name: 'at',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'transcript_scan_fk_0',
          columns: ['chatId'],
          referenceTable: 'chat',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.cascade,
          matchType: null,
        ),
      ],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'transcript_scan_path_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'path',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'unit_land',
      dartName: 'UnitLand',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'key',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'coordinatorChatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'units',
          columnType: _isp.ColumnType.json,
          isNullable: false,
          dartType: 'List<int>',
        ),
        _isp.ColumnDefinition(
          name: 'patches',
          columnType: _isp.ColumnType.json,
          isNullable: false,
          dartType: 'List<String>',
        ),
        _isp.ColumnDefinition(
          name: 'shas',
          columnType: _isp.ColumnType.json,
          isNullable: false,
          dartType: 'List<String>',
        ),
        _isp.ColumnDefinition(
          name: 'message',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'entries',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'List<protocol:LandEntry>?',
        ),
        _isp.ColumnDefinition(
          name: 'checks',
          columnType: _isp.ColumnType.json,
          isNullable: false,
          dartType: 'List<String>',
        ),
        _isp.ColumnDefinition(
          name: 'place',
          columnType: _isp.ColumnType.json,
          isNullable: false,
          dartType: 'protocol:LandPlace',
        ),
        _isp.ColumnDefinition(
          name: 'phase',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:LandPhase',
        ),
        _isp.ColumnDefinition(
          name: 'half',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'splitOf',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'queuedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'turn',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'goesNext',
          columnType: _isp.ColumnType.boolean,
          isNullable: true,
          dartType: 'bool?',
        ),
        _isp.ColumnDefinition(
          name: 'checker',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'checksHere',
          columnType: _isp.ColumnType.boolean,
          isNullable: true,
          dartType: 'bool?',
        ),
        _isp.ColumnDefinition(
          name: 'parts',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'List<String>?',
        ),
        _isp.ColumnDefinition(
          name: 'rechecks',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'checksOver',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'List<String>?',
        ),
        _isp.ColumnDefinition(
          name: 'checkedOn',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'flakes',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'List<protocol:LandFlake>?',
        ),
        _isp.ColumnDefinition(
          name: 'againParts',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'List<String>?',
        ),
        _isp.ColumnDefinition(
          name: 'againProject',
          columnType: _isp.ColumnType.boolean,
          isNullable: true,
          dartType: 'bool?',
        ),
        _isp.ColumnDefinition(
          name: 'checkingAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'committingAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'endedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'words',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'tip',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'worktree',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'commitStartedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'commit',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'moveStartedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'movedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'syncStartedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'syncLock',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'syncKept',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'List<String>?',
        ),
        _isp.ColumnDefinition(
          name: 'syncedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'pushStartedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'pushedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'afterStartedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'afterRuns',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'afterEndedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'steps',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'List<protocol:LandPart>?',
        ),
        _isp.ColumnDefinition(
          name: 'stepStartedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'stepsRun',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'stepsEndedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'pullRequest',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'protocol:LandPullRequest?',
        ),
        _isp.ColumnDefinition(
          name: 'deletedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'unit_land_fk_0',
          columns: ['coordinatorChatId'],
          referenceTable: 'chat',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.cascade,
          matchType: null,
        ),
      ],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'unit_land_phase_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'phase',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
        _isp.IndexDefinition(
          indexName: 'unit_land_key_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'key',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
        _isp.IndexDefinition(
          indexName: 'unit_land_steps_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'stepsRun',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'unit_line',
      dartName: 'UnitLine',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'chatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'unitId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'at',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'line',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'wakes',
          columnType: _isp.ColumnType.boolean,
          isNullable: false,
          dartType: 'bool',
        ),
        _isp.ColumnDefinition(
          name: 'toldAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'idleChatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'unit_line_fk_0',
          columns: ['chatId'],
          referenceTable: 'chat',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.cascade,
          matchType: null,
        ),
        _isp.ForeignKeyDefinition(
          constraintName: 'unit_line_fk_1',
          columns: ['unitId'],
          referenceTable: 'team_unit',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.cascade,
          matchType: null,
        ),
        _isp.ForeignKeyDefinition(
          constraintName: 'unit_line_fk_2',
          columns: ['idleChatId'],
          referenceTable: 'chat',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.setNull,
          matchType: null,
        ),
      ],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'unit_line_chat_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'chatId',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
        _isp.IndexDefinition(
          indexName: 'unit_line_told_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'toldAt',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
        _isp.IndexDefinition(
          indexName: 'unit_line_idle_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'idleChatId',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'unit_step',
      dartName: 'UnitStep',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'unitId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'at',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'kind',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:UnitStepKind',
        ),
        _isp.ColumnDefinition(
          name: 'by',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'round',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'text',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'patchSha',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'base',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'over',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'List<String>?',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'unit_step_fk_0',
          columns: ['unitId'],
          referenceTable: 'team_unit',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.cascade,
          matchType: null,
        ),
      ],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'unit_step_unit_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'unitId',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
        _isp.IndexDefinition(
          indexName: 'unit_step_kind_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'kind',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'unitId',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'unit_try',
      dartName: 'UnitTry',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'project',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'repository',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'onto',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'folder',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'workflow',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'branch',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'base',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'tree',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'commit',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'paths',
          columnType: _isp.ColumnType.json,
          isNullable: false,
          dartType: 'List<String>',
        ),
        _isp.ColumnDefinition(
          name: 'most',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'machines',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'askedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'review',
          columnType: _isp.ColumnType.boolean,
          isNullable: false,
          dartType: 'bool',
          columnDefault: 'false',
        ),
        _isp.ColumnDefinition(
          name: 'movedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'units',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'List<String>?',
        ),
        _isp.ColumnDefinition(
          name: 'firstAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'pushedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'run',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'url',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'endedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'branchGoneAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'wakeId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'unit_try_fk_0',
          columns: ['wakeId'],
          referenceTable: 'wake_ask',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.setNull,
          matchType: null,
        ),
      ],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'unit_try_gone_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'branchGoneAt',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'version_move',
      dartName: 'VersionMove',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'chatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'version',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'terminal',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'startedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'at',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'failure',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'version_move_fk_0',
          columns: ['chatId'],
          referenceTable: 'chat',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.cascade,
          matchType: null,
        ),
      ],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'version_move_chat_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'chatId',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'wake_ask',
      dartName: 'WakeAsk',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'chatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'kind',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:WakeKind',
        ),
        _isp.ColumnDefinition(
          name: 'unitId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'restChatId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'target',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'cause',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'protocol:UnreadCause?',
        ),
        _isp.ColumnDefinition(
          name: 'wakesAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'at',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'line',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'firedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'toldAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'droppedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'wake_ask_fk_0',
          columns: ['chatId'],
          referenceTable: 'chat',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.cascade,
          matchType: null,
        ),
        _isp.ForeignKeyDefinition(
          constraintName: 'wake_ask_fk_1',
          columns: ['unitId'],
          referenceTable: 'team_unit',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.cascade,
          matchType: null,
        ),
      ],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'wake_ask_chat_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'chatId',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'work_kept',
      dartName: 'WorkKept',
      schema: 'public',
      module: 'ruddr',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'projectId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'rows',
          columnType: _isp.ColumnType.json,
          isNullable: false,
          dartType: 'List<protocol:WorkRow>',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'work_kept_project_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'projectId',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
  ];

  static String? getClassNameFromObjectJson(dynamic data) =>
      _is.ProtocolDeserialization.readClassName(data);

  @override
  T deserialize<T>(
    dynamic data, [
    Type? t,
  ]) {
    t ??= T;
    final rawDataClassName = _is.ProtocolDeserialization.readClassName(data);
    final dataClassName = rawDataClassName;
    if (dataClassName != null && dataClassName != getClassNameForType(t)) {
      try {
        return deserializeByClassName({
          'className': dataClassName,
          'data': data,
        });
      } on _is.DeserializationClassNameNotFoundException catch (_) {
        // If the className is not recognized (e.g., older client receiving
        // data with a new subtype), fall back to deserializing without the
        // className, using the expected type T.
      }
    }

    if (t == _irb0gbfv.RuddrAccount) {
      return _irb0gbfv.RuddrAccount.fromJson(data) as T;
    }
    if (t == _id8disx5.RuddrAccountStage) {
      return _id8disx5.RuddrAccountStage.fromJson(data) as T;
    }
    if (t == _i7trc162.RuddrPrice) {
      return _i7trc162.RuddrPrice.fromJson(data) as T;
    }
    if (t == _ifg6cgrg.AgentCan) {
      return _ifg6cgrg.AgentCan.fromJson(data) as T;
    }
    if (t == _i4bf1f4d.AgentDescriptor) {
      return _i4bf1f4d.AgentDescriptor.fromJson(data) as T;
    }
    if (t == _itog65rr.AgentErrorKind) {
      return _itog65rr.AgentErrorKind.fromJson(data) as T;
    }
    if (t == _i5njomxk.AgentException) {
      return _i5njomxk.AgentException.fromJson(data) as T;
    }
    if (t == _izkpm8ig.AgentKind) {
      return _izkpm8ig.AgentKind.fromJson(data) as T;
    }
    if (t == _ijrovelc.AgentLog) {
      return _ijrovelc.AgentLog.fromJson(data) as T;
    }
    if (t == _ii2fywgk.AgentModels) {
      return _ii2fywgk.AgentModels.fromJson(data) as T;
    }
    if (t == _iy8n6kxv.AgentSession) {
      return _iy8n6kxv.AgentSession.fromJson(data) as T;
    }
    if (t == _iny3obup.AgentShortcut) {
      return _iny3obup.AgentShortcut.fromJson(data) as T;
    }
    if (t == _iqpmy2uf.AgentState) {
      return _iqpmy2uf.AgentState.fromJson(data) as T;
    }
    if (t == _i78drb9x.AgentStatusView) {
      return _i78drb9x.AgentStatusView.fromJson(data) as T;
    }
    if (t == _iezswjo8.AgentStop) {
      return _iezswjo8.AgentStop.fromJson(data) as T;
    }
    if (t == _i7toboks.AgentView) {
      return _i7toboks.AgentView.fromJson(data) as T;
    }
    if (t == _ivp3ei8d.ApprovalRequest) {
      return _ivp3ei8d.ApprovalRequest.fromJson(data) as T;
    }
    if (t == _ixn6xgka.BringInOutcome) {
      return _ixn6xgka.BringInOutcome.fromJson(data) as T;
    }
    if (t == _i1cj2i24.BringInResult) {
      return _i1cj2i24.BringInResult.fromJson(data) as T;
    }
    if (t == _iperzs8b.BringInStart) {
      return _iperzs8b.BringInStart.fromJson(data) as T;
    }
    if (t == _it0ouhcs.ChatColumnsBefore) {
      return _it0ouhcs.ChatColumnsBefore.fromJson(data) as T;
    }
    if (t == _iuz2xkt3.ChatFresh) {
      return _iuz2xkt3.ChatFresh.fromJson(data) as T;
    }
    if (t == _icduexa0.ChatHandover) {
      return _icduexa0.ChatHandover.fromJson(data) as T;
    }
    if (t == _i77r6q13.ChatLostConnection) {
      return _i77r6q13.ChatLostConnection.fromJson(data) as T;
    }
    if (t == _iz0ttvim.ChatPause) {
      return _iz0ttvim.ChatPause.fromJson(data) as T;
    }
    if (t == _iz6dwt1j.ChatPick) {
      return _iz6dwt1j.ChatPick.fromJson(data) as T;
    }
    if (t == _io1ypd1q.ChatShortcuts) {
      return _io1ypd1q.ChatShortcuts.fromJson(data) as T;
    }
    if (t == _ib3gbhvt.ChatStop) {
      return _ib3gbhvt.ChatStop.fromJson(data) as T;
    }
    if (t == _iid90cel.ChatSwitch) {
      return _iid90cel.ChatSwitch.fromJson(data) as T;
    }
    if (t == _if6fjrzg.ComingIn) {
      return _if6fjrzg.ComingIn.fromJson(data) as T;
    }
    if (t == _i05vqdbu.FleetEvent) {
      return _i05vqdbu.FleetEvent.fromJson(data) as T;
    }
    if (t == _ibwbjfb4.FleetEventKind) {
      return _ibwbjfb4.FleetEventKind.fromJson(data) as T;
    }
    if (t == _iz8imw26.FoundAgent) {
      return _iz8imw26.FoundAgent.fromJson(data) as T;
    }
    if (t == _ie1wktu8.FoundEvent) {
      return _ie1wktu8.FoundEvent.fromJson(data) as T;
    }
    if (t == _i64l1ltz.FoundEventKind) {
      return _i64l1ltz.FoundEventKind.fromJson(data) as T;
    }
    if (t == _if64mspp.FoundPlace) {
      return _if64mspp.FoundPlace.fromJson(data) as T;
    }
    if (t == _iy34ghes.FoundRepository) {
      return _iy34ghes.FoundRepository.fromJson(data) as T;
    }
    if (t == _i3bp1x15.FoundVia) {
      return _i3bp1x15.FoundVia.fromJson(data) as T;
    }
    if (t == _iwdp4nuo.HeldDequeue) {
      return _iwdp4nuo.HeldDequeue.fromJson(data) as T;
    }
    if (t == _izmubjjy.HeldMessage) {
      return _izmubjjy.HeldMessage.fromJson(data) as T;
    }
    if (t == _iphg2u0l.HeldState) {
      return _iphg2u0l.HeldState.fromJson(data) as T;
    }
    if (t == _i6r409nh.LaunchRequest) {
      return _i6r409nh.LaunchRequest.fromJson(data) as T;
    }
    if (t == _ieu4puon.ListedAgentModel) {
      return _ieu4puon.ListedAgentModel.fromJson(data) as T;
    }
    if (t == _iiw4xunc.MessageChip) {
      return _iiw4xunc.MessageChip.fromJson(data) as T;
    }
    if (t == _iq186e3t.MessageChipKind) {
      return _iq186e3t.MessageChipKind.fromJson(data) as T;
    }
    if (t == _i97kj96s.NextAgent) {
      return _i97kj96s.NextAgent.fromJson(data) as T;
    }
    if (t == _ig6ufwoh.PulledMessage) {
      return _ig6ufwoh.PulledMessage.fromJson(data) as T;
    }
    if (t == _ivy343fl.PulledMessages) {
      return _ivy343fl.PulledMessages.fromJson(data) as T;
    }
    if (t == _i57yxfei.RunsOn) {
      return _i57yxfei.RunsOn.fromJson(data) as T;
    }
    if (t == _iwyenrhc.SendFate) {
      return _iwyenrhc.SendFate.fromJson(data) as T;
    }
    if (t == _i1on0z1k.SendFateKind) {
      return _i1on0z1k.SendFateKind.fromJson(data) as T;
    }
    if (t == _i74gh3uf.SentMessage) {
      return _i74gh3uf.SentMessage.fromJson(data) as T;
    }
    if (t == _igpz21nt.SessionDefault) {
      return _igpz21nt.SessionDefault.fromJson(data) as T;
    }
    if (t == _id82vc12.SessionState) {
      return _id82vc12.SessionState.fromJson(data) as T;
    }
    if (t == _imtaw5iu.ShortcutKind) {
      return _imtaw5iu.ShortcutKind.fromJson(data) as T;
    }
    if (t == _iwv41k9o.ShortcutSource) {
      return _iwv41k9o.ShortcutSource.fromJson(data) as T;
    }
    if (t == _ib99fkpd.ShortcutsEvent) {
      return _ib99fkpd.ShortcutsEvent.fromJson(data) as T;
    }
    if (t == _iqeuq346.ShortcutsEventKind) {
      return _iqeuq346.ShortcutsEventKind.fromJson(data) as T;
    }
    if (t == _i4ot0f9d.TakenCall) {
      return _i4ot0f9d.TakenCall.fromJson(data) as T;
    }
    if (t == _isqvmmse.TerminalEvent) {
      return _isqvmmse.TerminalEvent.fromJson(data) as T;
    }
    if (t == _ita8ab23.TerminalEventKind) {
      return _ita8ab23.TerminalEventKind.fromJson(data) as T;
    }
    if (t == _i1klqora.TerminalView) {
      return _i1klqora.TerminalView.fromJson(data) as T;
    }
    if (t == _i8fkuv63.TerminalViewKind) {
      return _i8fkuv63.TerminalViewKind.fromJson(data) as T;
    }
    if (t == _iwng0ffk.VersionMove) {
      return _iwng0ffk.VersionMove.fromJson(data) as T;
    }
    if (t == _ie44jpe2.ApprovalAnswer) {
      return _ie44jpe2.ApprovalAnswer.fromJson(data) as T;
    }
    if (t == _ip0cqfke.ApprovalEnd) {
      return _ip0cqfke.ApprovalEnd.fromJson(data) as T;
    }
    if (t == _i3i9x6ws.ApprovalKind) {
      return _i3i9x6ws.ApprovalKind.fromJson(data) as T;
    }
    if (t == _i8sno6ia.ApprovalLine) {
      return _i8sno6ia.ApprovalLine.fromJson(data) as T;
    }
    if (t == _idbe0abd.ApprovalOutcome) {
      return _idbe0abd.ApprovalOutcome.fromJson(data) as T;
    }
    if (t == _i6b87oad.AppPlace) {
      return _i6b87oad.AppPlace.fromJson(data) as T;
    }
    if (t == _ik0dxo2n.Call) {
      return _ik0dxo2n.Call.fromJson(data) as T;
    }
    if (t == _inflqq9d.CallEvent) {
      return _inflqq9d.CallEvent.fromJson(data) as T;
    }
    if (t == _ijwqrzzu.CallEventKind) {
      return _ijwqrzzu.CallEventKind.fromJson(data) as T;
    }
    if (t == _iao5ak7z.CallNamed) {
      return _iao5ak7z.CallNamed.fromJson(data) as T;
    }
    if (t == _iskhtoa7.CallShow) {
      return _iskhtoa7.CallShow.fromJson(data) as T;
    }
    if (t == _iltlxgot.CallSince) {
      return _iltlxgot.CallSince.fromJson(data) as T;
    }
    if (t == _ihlx01hx.CallType) {
      return _ihlx01hx.CallType.fromJson(data) as T;
    }
    if (t == _ir29q5nd.CallView) {
      return _ir29q5nd.CallView.fromJson(data) as T;
    }
    if (t == _iecu561z.Device) {
      return _iecu561z.Device.fromJson(data) as T;
    }
    if (t == _ibbp572x.DevicePlatform) {
      return _ibbp572x.DevicePlatform.fromJson(data) as T;
    }
    if (t == _ir1itzfs.ServerChange) {
      return _ir1itzfs.ServerChange.fromJson(data) as T;
    }
    if (t == _i8u3euam.ServerChanges) {
      return _i8u3euam.ServerChanges.fromJson(data) as T;
    }
    if (t == _io54afi8.BackgroundRun) {
      return _io54afi8.BackgroundRun.fromJson(data) as T;
    }
    if (t == _i8ztw3dw.BackgroundRunKind) {
      return _i8ztw3dw.BackgroundRunKind.fromJson(data) as T;
    }
    if (t == _ij2ub1xr.BoxDraft) {
      return _ij2ub1xr.BoxDraft.fromJson(data) as T;
    }
    if (t == _i7rtsbcx.CallRun) {
      return _i7rtsbcx.CallRun.fromJson(data) as T;
    }
    if (t == _i9taiusw.Chat) {
      return _i9taiusw.Chat.fromJson(data) as T;
    }
    if (t == _iuegxogr.ChatDraft) {
      return _iuegxogr.ChatDraft.fromJson(data) as T;
    }
    if (t == _ixhji1eo.ChatEvent) {
      return _ixhji1eo.ChatEvent.fromJson(data) as T;
    }
    if (t == _ieicy4bv.ChatEventKind) {
      return _ieicy4bv.ChatEventKind.fromJson(data) as T;
    }
    if (t == _ipenmzk2.ChatFound) {
      return _ipenmzk2.ChatFound.fromJson(data) as T;
    }
    if (t == _io99hmrj.ChatFoundItem) {
      return _io99hmrj.ChatFoundItem.fromJson(data) as T;
    }
    if (t == _iaxqba9r.ChatFoundKind) {
      return _iaxqba9r.ChatFoundKind.fromJson(data) as T;
    }
    if (t == _it7kkm31.ChatFoundMark) {
      return _it7kkm31.ChatFoundMark.fromJson(data) as T;
    }
    if (t == _i1ptz1t8.ChatImage) {
      return _i1ptz1t8.ChatImage.fromJson(data) as T;
    }
    if (t == _i8quhv57.ChatIssue) {
      return _i8quhv57.ChatIssue.fromJson(data) as T;
    }
    if (t == _i7aowtra.ChatListEvent) {
      return _i7aowtra.ChatListEvent.fromJson(data) as T;
    }
    if (t == _isty8tfh.ChatListEventKind) {
      return _isty8tfh.ChatListEventKind.fromJson(data) as T;
    }
    if (t == _id8excqf.ChatListRow) {
      return _id8excqf.ChatListRow.fromJson(data) as T;
    }
    if (t == _ix5id5zz.ChatOn) {
      return _ix5id5zz.ChatOn.fromJson(data) as T;
    }
    if (t == _icq36fic.ChatOnKept) {
      return _icq36fic.ChatOnKept.fromJson(data) as T;
    }
    if (t == _iobie2lg.ChatPull) {
      return _iobie2lg.ChatPull.fromJson(data) as T;
    }
    if (t == _i3s4ensb.ChatRowRead) {
      return _i3s4ensb.ChatRowRead.fromJson(data) as T;
    }
    if (t == _i3e20nyr.ChatSaid) {
      return _i3e20nyr.ChatSaid.fromJson(data) as T;
    }
    if (t == _iwcvrgwu.ChatStep) {
      return _iwcvrgwu.ChatStep.fromJson(data) as T;
    }
    if (t == _ituiopa6.ChatStepKind) {
      return _ituiopa6.ChatStepKind.fromJson(data) as T;
    }
    if (t == _iw0jtppu.ChatUnit) {
      return _iw0jtppu.ChatUnit.fromJson(data) as T;
    }
    if (t == _ifxh7pdw.ChatsFound) {
      return _ifxh7pdw.ChatsFound.fromJson(data) as T;
    }
    if (t == _ibibs95h.CommandPrinted) {
      return _ibibs95h.CommandPrinted.fromJson(data) as T;
    }
    if (t == _iyntk669.Compaction) {
      return _iyntk669.Compaction.fromJson(data) as T;
    }
    if (t == _i6ydh8df.DraftImage) {
      return _i6ydh8df.DraftImage.fromJson(data) as T;
    }
    if (t == _iab5fkgq.DraftPlace) {
      return _iab5fkgq.DraftPlace.fromJson(data) as T;
    }
    if (t == _i9fj9wtv.DraftPlaceKind) {
      return _i9fj9wtv.DraftPlaceKind.fromJson(data) as T;
    }
    if (t == _ismtyfze.DraftWrite) {
      return _ismtyfze.DraftWrite.fromJson(data) as T;
    }
    if (t == _iu3d8b2d.DraftsEvent) {
      return _iu3d8b2d.DraftsEvent.fromJson(data) as T;
    }
    if (t == _ifae4h55.DraftsEventKind) {
      return _ifae4h55.DraftsEventKind.fromJson(data) as T;
    }
    if (t == _iqz4l3vb.Interruption) {
      return _iqz4l3vb.Interruption.fromJson(data) as T;
    }
    if (t == _i5jtqp51.InterruptionCause) {
      return _i5jtqp51.InterruptionCause.fromJson(data) as T;
    }
    if (t == _ilux1cnk.LimitWait) {
      return _ilux1cnk.LimitWait.fromJson(data) as T;
    }
    if (t == _iff9ewbf.MetGoal) {
      return _iff9ewbf.MetGoal.fromJson(data) as T;
    }
    if (t == _i2qdaurv.ChatDecision) {
      return _i2qdaurv.ChatDecision.fromJson(data) as T;
    }
    if (t == _i9c939uf.ChatDecisionMove) {
      return _i9c939uf.ChatDecisionMove.fromJson(data) as T;
    }
    if (t == _i6is0m13.ChatGoal) {
      return _i6is0m13.ChatGoal.fromJson(data) as T;
    }
    if (t == _i9casiav.ChatGoalState) {
      return _i9casiav.ChatGoalState.fromJson(data) as T;
    }
    if (t == _imhwqpuy.ChatHistory) {
      return _imhwqpuy.ChatHistory.fromJson(data) as T;
    }
    if (t == _ivzap185.ChatLoop) {
      return _ivzap185.ChatLoop.fromJson(data) as T;
    }
    if (t == _iea9m5pi.ChatModel) {
      return _iea9m5pi.ChatModel.fromJson(data) as T;
    }
    if (t == _iha5vow1.ChatModelEvent) {
      return _iha5vow1.ChatModelEvent.fromJson(data) as T;
    }
    if (t == _i1ryuxsg.ChatModelEventKind) {
      return _i1ryuxsg.ChatModelEventKind.fromJson(data) as T;
    }
    if (t == _ia7fzy07.ChatModelPart) {
      return _ia7fzy07.ChatModelPart.fromJson(data) as T;
    }
    if (t == _iqgmjyex.ChatPageMove) {
      return _iqgmjyex.ChatPageMove.fromJson(data) as T;
    }
    if (t == _itdwluik.ChatPageState) {
      return _itdwluik.ChatPageState.fromJson(data) as T;
    }
    if (t == _i2ohblrl.ChatReview) {
      return _i2ohblrl.ChatReview.fromJson(data) as T;
    }
    if (t == _its2m41i.ChatState) {
      return _its2m41i.ChatState.fromJson(data) as T;
    }
    if (t == _i8xqkqti.ChatTurn) {
      return _i8xqkqti.ChatTurn.fromJson(data) as T;
    }
    if (t == _iaxv24bf.ChatView) {
      return _iaxv24bf.ChatView.fromJson(data) as T;
    }
    if (t == _itjlei9x.GoalAction) {
      return _itjlei9x.GoalAction.fromJson(data) as T;
    }
    if (t == _indnx6qs.HeldChat) {
      return _indnx6qs.HeldChat.fromJson(data) as T;
    }
    if (t == _ihhfu33b.NewChatDraft) {
      return _ihhfu33b.NewChatDraft.fromJson(data) as T;
    }
    if (t == _i4jwxyjx.PauseAllChoice) {
      return _i4jwxyjx.PauseAllChoice.fromJson(data) as T;
    }
    if (t == _i3ex02kt.PauseAllTold) {
      return _i3ex02kt.PauseAllTold.fromJson(data) as T;
    }
    if (t == _i1pnxl6t.PickPhase) {
      return _i1pnxl6t.PickPhase.fromJson(data) as T;
    }
    if (t == _ig0cowym.PictureUp) {
      return _ig0cowym.PictureUp.fromJson(data) as T;
    }
    if (t == _imlcyme6.PlaceDraft) {
      return _imlcyme6.PlaceDraft.fromJson(data) as T;
    }
    if (t == _ip2hzpxc.RunEnd) {
      return _ip2hzpxc.RunEnd.fromJson(data) as T;
    }
    if (t == _is067kxn.RunEnding) {
      return _is067kxn.RunEnding.fromJson(data) as T;
    }
    if (t == _ix11dsu8.RunRecord) {
      return _ix11dsu8.RunRecord.fromJson(data) as T;
    }
    if (t == _iqgrgmcy.StagedMessage) {
      return _iqgrgmcy.StagedMessage.fromJson(data) as T;
    }
    if (t == _i33tzfai.SubagentAt) {
      return _i33tzfai.SubagentAt.fromJson(data) as T;
    }
    if (t == _ilj8u1ii.SubagentEvent) {
      return _ilj8u1ii.SubagentEvent.fromJson(data) as T;
    }
    if (t == _ivdw3prz.SubagentRun) {
      return _ivdw3prz.SubagentRun.fromJson(data) as T;
    }
    if (t == _i9qy1uxo.SubagentsNow) {
      return _i9qy1uxo.SubagentsNow.fromJson(data) as T;
    }
    if (t == _igyhimbz.TakenRole) {
      return _igyhimbz.TakenRole.fromJson(data) as T;
    }
    if (t == _ihldb9t7.TranscriptMark) {
      return _ihldb9t7.TranscriptMark.fromJson(data) as T;
    }
    if (t == _i2wdaqwy.AnsweredThread) {
      return _i2wdaqwy.AnsweredThread.fromJson(data) as T;
    }
    if (t == _ifofaywz.AnsweredThreadKind) {
      return _ifofaywz.AnsweredThreadKind.fromJson(data) as T;
    }
    if (t == _i0am9l1y.CaptureSize) {
      return _i0am9l1y.CaptureSize.fromJson(data) as T;
    }
    if (t == _ijr8bnqw.CheckAnswer) {
      return _ijr8bnqw.CheckAnswer.fromJson(data) as T;
    }
    if (t == _ismbzuvx.Decision) {
      return _ismbzuvx.Decision.fromJson(data) as T;
    }
    if (t == _idadqy53.DecisionBlock) {
      return _idadqy53.DecisionBlock.fromJson(data) as T;
    }
    if (t == _ixxvjhbd.DecisionCode) {
      return _ixxvjhbd.DecisionCode.fromJson(data) as T;
    }
    if (t == _i2g96knl.DecisionCommit) {
      return _i2g96knl.DecisionCommit.fromJson(data) as T;
    }
    if (t == _iir6lv4h.DecisionEntry) {
      return _iir6lv4h.DecisionEntry.fromJson(data) as T;
    }
    if (t == _i26xl887.DecisionEntryKind) {
      return _i26xl887.DecisionEntryKind.fromJson(data) as T;
    }
    if (t == _ivrwypui.DecisionEvent) {
      return _ivrwypui.DecisionEvent.fromJson(data) as T;
    }
    if (t == _ibfjdagy.DecisionEventKind) {
      return _ibfjdagy.DecisionEventKind.fromJson(data) as T;
    }
    if (t == _i5b3eafs.DecisionKind) {
      return _i5b3eafs.DecisionKind.fromJson(data) as T;
    }
    if (t == _ilqih05k.DecisionMatch) {
      return _ilqih05k.DecisionMatch.fromJson(data) as T;
    }
    if (t == _i5pq6poa.DecisionState) {
      return _i5pq6poa.DecisionState.fromJson(data) as T;
    }
    if (t == _iirggyxv.DecisionVersion) {
      return _iirggyxv.DecisionVersion.fromJson(data) as T;
    }
    if (t == _i3fmutsc.DecisionViewEvent) {
      return _i3fmutsc.DecisionViewEvent.fromJson(data) as T;
    }
    if (t == _iouhbuty.DecisionViewEventKind) {
      return _iouhbuty.DecisionViewEventKind.fromJson(data) as T;
    }
    if (t == _irdy6fkq.DecisionWaitsOn) {
      return _irdy6fkq.DecisionWaitsOn.fromJson(data) as T;
    }
    if (t == _iraho4mw.MatchedIn) {
      return _iraho4mw.MatchedIn.fromJson(data) as T;
    }
    if (t == _iajc5uk8.SaidDay) {
      return _iajc5uk8.SaidDay.fromJson(data) as T;
    }
    if (t == _iwvx0u37.TitledOption) {
      return _iwvx0u37.TitledOption.fromJson(data) as T;
    }
    if (t == _iigzgt1p.AnswerReportOutcome) {
      return _iigzgt1p.AnswerReportOutcome.fromJson(data) as T;
    }
    if (t == _i8k3z77e.AnsweredWrong) {
      return _i8k3z77e.AnsweredWrong.fromJson(data) as T;
    }
    if (t == _ieftgd7d.FilesCode) {
      return _ieftgd7d.FilesCode.fromJson(data) as T;
    }
    if (t == _i281yib3.FilesEntry) {
      return _i281yib3.FilesEntry.fromJson(data) as T;
    }
    if (t == _i6xq80ku.FilesFile) {
      return _i6xq80ku.FilesFile.fromJson(data) as T;
    }
    if (t == _ieq95g12.FilesFileEvent) {
      return _ieq95g12.FilesFileEvent.fromJson(data) as T;
    }
    if (t == _iqr66206.FilesFileEventKind) {
      return _iqr66206.FilesFileEventKind.fromJson(data) as T;
    }
    if (t == _ipwg6cop.FilesLinked) {
      return _ipwg6cop.FilesLinked.fromJson(data) as T;
    }
    if (t == _ip6ybbfe.FilesMatch) {
      return _ip6ybbfe.FilesMatch.fromJson(data) as T;
    }
    if (t == _i6qlacaj.FilesMatches) {
      return _i6qlacaj.FilesMatches.fromJson(data) as T;
    }
    if (t == _ihh0h2cs.FilesNames) {
      return _ihh0h2cs.FilesNames.fromJson(data) as T;
    }
    if (t == _iimcudou.FilesNoteLines) {
      return _iimcudou.FilesNoteLines.fromJson(data) as T;
    }
    if (t == _i0tfx8nw.FilesNoted) {
      return _i0tfx8nw.FilesNoted.fromJson(data) as T;
    }
    if (t == _ifv2531e.FilesTreeEvent) {
      return _ifv2531e.FilesTreeEvent.fromJson(data) as T;
    }
    if (t == _imzs5doi.FilesTreeEventKind) {
      return _imzs5doi.FilesTreeEventKind.fromJson(data) as T;
    }
    if (t == _iqjan5kk.FilesWorktree) {
      return _iqjan5kk.FilesWorktree.fromJson(data) as T;
    }
    if (t == _iebu9ehu.FilesWorktreeKind) {
      return _iebu9ehu.FilesWorktreeKind.fromJson(data) as T;
    }
    if (t == _irrqoiq9.NamedFile) {
      return _irrqoiq9.NamedFile.fromJson(data) as T;
    }
    if (t == _ixohv655.NamedPlace) {
      return _ixohv655.NamedPlace.fromJson(data) as T;
    }
    if (t == _i36rypl6.NamedText) {
      return _i36rypl6.NamedText.fromJson(data) as T;
    }
    if (t == _in92y96k.RoutineCallsTimeCameModel) {
      return _in92y96k.RoutineCallsTimeCameModel.fromJson(data) as T;
    }
    if (t == _i7qm067u.Collaborator) {
      return _i7qm067u.Collaborator.fromJson(data) as T;
    }
    if (t == _i1cnl8b1.CollaboratorLogin) {
      return _i1cnl8b1.CollaboratorLogin.fromJson(data) as T;
    }
    if (t == _iq5qxngv.CollaboratorPlace) {
      return _iq5qxngv.CollaboratorPlace.fromJson(data) as T;
    }
    if (t == _ibp8tggc.CollaboratorStanding) {
      return _ibp8tggc.CollaboratorStanding.fromJson(data) as T;
    }
    if (t == _iniuhj0q.CollaboratorsEvent) {
      return _iniuhj0q.CollaboratorsEvent.fromJson(data) as T;
    }
    if (t == _i3fcdrj6.CollaboratorsEventKind) {
      return _i3fcdrj6.CollaboratorsEventKind.fromJson(data) as T;
    }
    if (t == _izwj60ty.IssueAgent) {
      return _izwj60ty.IssueAgent.fromJson(data) as T;
    }
    if (t == _ipfr0bal.IssueAgentHow) {
      return _ipfr0bal.IssueAgentHow.fromJson(data) as T;
    }
    if (t == _iy44j1kq.IssueChat) {
      return _iy44j1kq.IssueChat.fromJson(data) as T;
    }
    if (t == _i4hil7kp.IssueComment) {
      return _i4hil7kp.IssueComment.fromJson(data) as T;
    }
    if (t == _ibyu4oo4.IssueCopy) {
      return _ibyu4oo4.IssueCopy.fromJson(data) as T;
    }
    if (t == _iln68t9t.IssueCopyComment) {
      return _iln68t9t.IssueCopyComment.fromJson(data) as T;
    }
    if (t == _ir3plvk2.IssueCopyRead) {
      return _ir3plvk2.IssueCopyRead.fromJson(data) as T;
    }
    if (t == _i8w51v2d.IssueFound) {
      return _i8w51v2d.IssueFound.fromJson(data) as T;
    }
    if (t == _idumqfu9.IssueFoundIn) {
      return _idumqfu9.IssueFoundIn.fromJson(data) as T;
    }
    if (t == _ixcvq8ny.IssueGiven) {
      return _ixcvq8ny.IssueGiven.fromJson(data) as T;
    }
    if (t == _idvieb44.IssueGlance) {
      return _idvieb44.IssueGlance.fromJson(data) as T;
    }
    if (t == _iftmie1b.IssueGroup) {
      return _iftmie1b.IssueGroup.fromJson(data) as T;
    }
    if (t == _impy0val.IssueLooks) {
      return _impy0val.IssueLooks.fromJson(data) as T;
    }
    if (t == _io8tgyrs.IssueNotePlace) {
      return _io8tgyrs.IssueNotePlace.fromJson(data) as T;
    }
    if (t == _iz0dxfog.IssuePostSheet) {
      return _iz0dxfog.IssuePostSheet.fromJson(data) as T;
    }
    if (t == _ij8h1vzf.IssueReply) {
      return _ij8h1vzf.IssueReply.fromJson(data) as T;
    }
    if (t == _ikcpceif.IssueReplyDraft) {
      return _ikcpceif.IssueReplyDraft.fromJson(data) as T;
    }
    if (t == _i00ixar5.IssueRow) {
      return _i00ixar5.IssueRow.fromJson(data) as T;
    }
    if (t == _iqzkmego.IssueTab) {
      return _iqzkmego.IssueTab.fromJson(data) as T;
    }
    if (t == _i3y88x1a.IssueWord) {
      return _i3y88x1a.IssueWord.fromJson(data) as T;
    }
    if (t == _i0wxgehl.IssueYours) {
      return _i0wxgehl.IssueYours.fromJson(data) as T;
    }
    if (t == _iai7w7ge.IssuesEvent) {
      return _iai7w7ge.IssuesEvent.fromJson(data) as T;
    }
    if (t == _ig0eamvc.IssuesEventKind) {
      return _ig0eamvc.IssuesEventKind.fromJson(data) as T;
    }
    if (t == _i6ipkfr8.IssuesFound) {
      return _i6ipkfr8.IssuesFound.fromJson(data) as T;
    }
    if (t == _ik93z6nn.PullCopy) {
      return _ik93z6nn.PullCopy.fromJson(data) as T;
    }
    if (t == _ig5p5mgy.PullRequestAct) {
      return _ig5p5mgy.PullRequestAct.fromJson(data) as T;
    }
    if (t == _i3lfmblc.PullRequestEvent) {
      return _i3lfmblc.PullRequestEvent.fromJson(data) as T;
    }
    if (t == _iahhz987.PullRequestEventKind) {
      return _iahhz987.PullRequestEventKind.fromJson(data) as T;
    }
    if (t == _i04l6roa.PullRequestIgnore) {
      return _i04l6roa.PullRequestIgnore.fromJson(data) as T;
    }
    if (t == _inr2scs9.PullRequestIssue) {
      return _inr2scs9.PullRequestIssue.fromJson(data) as T;
    }
    if (t == _i8gj18a2.PullRequestLane) {
      return _i8gj18a2.PullRequestLane.fromJson(data) as T;
    }
    if (t == _i0oanxh2.PullRequestPerson) {
      return _i0oanxh2.PullRequestPerson.fromJson(data) as T;
    }
    if (t == _ivx8oo22.PullRequestPin) {
      return _ivx8oo22.PullRequestPin.fromJson(data) as T;
    }
    if (t == _iz6lil6r.PullRequestPlace) {
      return _iz6lil6r.PullRequestPlace.fromJson(data) as T;
    }
    if (t == _i3n68ty0.PullRequestPrepared) {
      return _i3n68ty0.PullRequestPrepared.fromJson(data) as T;
    }
    if (t == _i8691j3s.PullRequestReviewer) {
      return _i8691j3s.PullRequestReviewer.fromJson(data) as T;
    }
    if (t == _igofs35x.PullRequestRow) {
      return _igofs35x.PullRequestRow.fromJson(data) as T;
    }
    if (t == _ispbi0ed.PullRequestStanding) {
      return _ispbi0ed.PullRequestStanding.fromJson(data) as T;
    }
    if (t == _i3inxwxq.PullRequestState) {
      return _i3inxwxq.PullRequestState.fromJson(data) as T;
    }
    if (t == _ia1uixvt.UnpostedEvent) {
      return _ia1uixvt.UnpostedEvent.fromJson(data) as T;
    }
    if (t == _io94r724.UnpostedEventKind) {
      return _io94r724.UnpostedEventKind.fromJson(data) as T;
    }
    if (t == _ibsrmlfs.UnpostedKind) {
      return _ibsrmlfs.UnpostedKind.fromJson(data) as T;
    }
    if (t == _i0buhxpv.UnpostedRow) {
      return _i0buhxpv.UnpostedRow.fromJson(data) as T;
    }
    if (t == _ixfww8wf.UnpostedState) {
      return _ixfww8wf.UnpostedState.fromJson(data) as T;
    }
    if (t == _iexmk4ky.AccountWatchers) {
      return _iexmk4ky.AccountWatchers.fromJson(data) as T;
    }
    if (t == _i1pfxwxd.AgentSessions) {
      return _i1pfxwxd.AgentSessions.fromJson(data) as T;
    }
    if (t == _igo6q28x.AgentSignIn) {
      return _igo6q28x.AgentSignIn.fromJson(data) as T;
    }
    if (t == _i1urz4px.AgentSignInWay) {
      return _i1urz4px.AgentSignInWay.fromJson(data) as T;
    }
    if (t == _ig2gi11t.AgentSubscription) {
      return _ig2gi11t.AgentSubscription.fromJson(data) as T;
    }
    if (t == _iqilxphf.AwakeHeld) {
      return _iqilxphf.AwakeHeld.fromJson(data) as T;
    }
    if (t == _iaf5m9gk.AwakePick) {
      return _iaf5m9gk.AwakePick.fromJson(data) as T;
    }
    if (t == _i8yxadr1.DiskEvent) {
      return _i8yxadr1.DiskEvent.fromJson(data) as T;
    }
    if (t == _i06nsdye.DiskEventKind) {
      return _i06nsdye.DiskEventKind.fromJson(data) as T;
    }
    if (t == _isjs505x.DiskOutage) {
      return _isjs505x.DiskOutage.fromJson(data) as T;
    }
    if (t == _ihkb8kzr.DiskPart) {
      return _ihkb8kzr.DiskPart.fromJson(data) as T;
    }
    if (t == _in9bwv1r.DiskPartKind) {
      return _in9bwv1r.DiskPartKind.fromJson(data) as T;
    }
    if (t == _i5ljpgbt.DiskReading) {
      return _i5ljpgbt.DiskReading.fromJson(data) as T;
    }
    if (t == _i4qyehz7.DiskTrouble) {
      return _i4qyehz7.DiskTrouble.fromJson(data) as T;
    }
    if (t == _i4apepl4.DiskTroubleKind) {
      return _i4apepl4.DiskTroubleKind.fromJson(data) as T;
    }
    if (t == _ihja130y.Machine) {
      return _ihja130y.Machine.fromJson(data) as T;
    }
    if (t == _idzml7vp.MachineAdding) {
      return _idzml7vp.MachineAdding.fromJson(data) as T;
    }
    if (t == _i08xg42k.MachineAwake) {
      return _i08xg42k.MachineAwake.fromJson(data) as T;
    }
    if (t == _irhdi6ve.MachineDrive) {
      return _irhdi6ve.MachineDrive.fromJson(data) as T;
    }
    if (t == _ii4j2dhl.MachineEvent) {
      return _ii4j2dhl.MachineEvent.fromJson(data) as T;
    }
    if (t == _icbqejlz.MachineEventKind) {
      return _icbqejlz.MachineEventKind.fromJson(data) as T;
    }
    if (t == _i2lzizib.MachineGap) {
      return _i2lzizib.MachineGap.fromJson(data) as T;
    }
    if (t == _ifvsg2r5.MachineGroup) {
      return _ifvsg2r5.MachineGroup.fromJson(data) as T;
    }
    if (t == _ittzhzmj.MachineHolder) {
      return _ittzhzmj.MachineHolder.fromJson(data) as T;
    }
    if (t == _i9zybpsg.MachineHolderKind) {
      return _i9zybpsg.MachineHolderKind.fromJson(data) as T;
    }
    if (t == _injglmo5.MachinePart) {
      return _injglmo5.MachinePart.fromJson(data) as T;
    }
    if (t == _izts1xe1.MachinePartKind) {
      return _izts1xe1.MachinePartKind.fromJson(data) as T;
    }
    if (t == _izoc0qqm.MainReading) {
      return _izoc0qqm.MainReading.fromJson(data) as T;
    }
    if (t == _i6czu3bj.ProjectDisk) {
      return _i6czu3bj.ProjectDisk.fromJson(data) as T;
    }
    if (t == _ijnubevn.ProviderReadState) {
      return _ijnubevn.ProviderReadState.fromJson(data) as T;
    }
    if (t == _inj1xnrb.ProviderReading) {
      return _inj1xnrb.ProviderReading.fromJson(data) as T;
    }
    if (t == _i1vr4tis.ProviderSubscription) {
      return _i1vr4tis.ProviderSubscription.fromJson(data) as T;
    }
    if (t == _ilb53s7p.RoomWindow) {
      return _ilb53s7p.RoomWindow.fromJson(data) as T;
    }
    if (t == _ie5ocawp.SubscriptionLimit) {
      return _ie5ocawp.SubscriptionLimit.fromJson(data) as T;
    }
    if (t == _im21a5qh.SubscriptionPlan) {
      return _im21a5qh.SubscriptionPlan.fromJson(data) as T;
    }
    if (t == _i8oxjd3o.UsageWindow) {
      return _i8oxjd3o.UsageWindow.fromJson(data) as T;
    }
    if (t == _ipmz32v8.UsageWindowKind) {
      return _ipmz32v8.UsageWindowKind.fromJson(data) as T;
    }
    if (t == _izod2o0p.WorktreeDisk) {
      return _izod2o0p.WorktreeDisk.fromJson(data) as T;
    }
    if (t == _ilvl13mb.DraftGiven) {
      return _ilvl13mb.DraftGiven.fromJson(data) as T;
    }
    if (t == _i5h3fpey.MarkdownChange) {
      return _i5h3fpey.MarkdownChange.fromJson(data) as T;
    }
    if (t == _i4cbbxtw.MarkdownSaved) {
      return _i4cbbxtw.MarkdownSaved.fromJson(data) as T;
    }
    if (t == _ig0e5iww.Page) {
      return _ig0e5iww.Page.fromJson(data) as T;
    }
    if (t == _i9jqdasl.PageEntry) {
      return _i9jqdasl.PageEntry.fromJson(data) as T;
    }
    if (t == _iepgrjnw.PageEntryKind) {
      return _iepgrjnw.PageEntryKind.fromJson(data) as T;
    }
    if (t == _ioagwrax.PageEvent) {
      return _ioagwrax.PageEvent.fromJson(data) as T;
    }
    if (t == _i7suu64y.PageEventKind) {
      return _i7suu64y.PageEventKind.fromJson(data) as T;
    }
    if (t == _i8dh62eg.PageFilePart) {
      return _i8dh62eg.PageFilePart.fromJson(data) as T;
    }
    if (t == _i67crfi2.PageKind) {
      return _i67crfi2.PageKind.fromJson(data) as T;
    }
    if (t == _iev1fdm4.PageNotes) {
      return _iev1fdm4.PageNotes.fromJson(data) as T;
    }
    if (t == _i3e0tjjv.PageVersion) {
      return _i3e0tjjv.PageVersion.fromJson(data) as T;
    }
    if (t == _ifc85y26.PageViewEvent) {
      return _ifc85y26.PageViewEvent.fromJson(data) as T;
    }
    if (t == _iz9rjmps.PageViewEventKind) {
      return _iz9rjmps.PageViewEventKind.fromJson(data) as T;
    }
    if (t == _iv05v7cv.PagesStyle) {
      return _iv05v7cv.PagesStyle.fromJson(data) as T;
    }
    if (t == _ixninb5k.PagesStyleChoice) {
      return _ixninb5k.PagesStyleChoice.fromJson(data) as T;
    }
    if (t == _idqlo371.SaveLine) {
      return _idqlo371.SaveLine.fromJson(data) as T;
    }
    if (t == _irn7o6bo.PairedDevice) {
      return _irn7o6bo.PairedDevice.fromJson(data) as T;
    }
    if (t == _ie08vow4.PairedPhone) {
      return _ie08vow4.PairedPhone.fromJson(data) as T;
    }
    if (t == _iomllbds.PairedPhonesEvent) {
      return _iomllbds.PairedPhonesEvent.fromJson(data) as T;
    }
    if (t == _ivyil440.PairedPhonesEventKind) {
      return _ivyil440.PairedPhonesEventKind.fromJson(data) as T;
    }
    if (t == _iohucy14.PairingCode) {
      return _iohucy14.PairingCode.fromJson(data) as T;
    }
    if (t == _i5xdnp6w.PairingQr) {
      return _i5xdnp6w.PairingQr.fromJson(data) as T;
    }
    if (t == _i9k9qys9.PairingStand) {
      return _i9k9qys9.PairingStand.fromJson(data) as T;
    }
    if (t == _iyyqlhox.PairingState) {
      return _iyyqlhox.PairingState.fromJson(data) as T;
    }
    if (t == _iv9l6959.PairingToken) {
      return _iv9l6959.PairingToken.fromJson(data) as T;
    }
    if (t == _i0skrqit.PairingWay) {
      return _i0skrqit.PairingWay.fromJson(data) as T;
    }
    if (t == _i59hgc8h.PhonePairingEvent) {
      return _i59hgc8h.PhonePairingEvent.fromJson(data) as T;
    }
    if (t == _iwtsw11s.PhonePairingEventKind) {
      return _iwtsw11s.PhonePairingEventKind.fromJson(data) as T;
    }
    if (t == _i3vc1mrf.ArtifactsEvent) {
      return _i3vc1mrf.ArtifactsEvent.fromJson(data) as T;
    }
    if (t == _ild5ak9t.ArtifactsEventKind) {
      return _ild5ak9t.ArtifactsEventKind.fromJson(data) as T;
    }
    if (t == _i36s2wkv.FolderWorkKind) {
      return _i36s2wkv.FolderWorkKind.fromJson(data) as T;
    }
    if (t == _iarn4dbw.FolderWorkView) {
      return _iarn4dbw.FolderWorkView.fromJson(data) as T;
    }
    if (t == _i2wxef9x.GitHubFork) {
      return _i2wxef9x.GitHubFork.fromJson(data) as T;
    }
    if (t == _iiahb00e.Note) {
      return _iiahb00e.Note.fromJson(data) as T;
    }
    if (t == _i2vbbbi4.NoteAuthor) {
      return _i2vbbbi4.NoteAuthor.fromJson(data) as T;
    }
    if (t == _iu8v5227.NotePlace) {
      return _iu8v5227.NotePlace.fromJson(data) as T;
    }
    if (t == _ihroa95k.NoteView) {
      return _ihroa95k.NoteView.fromJson(data) as T;
    }
    if (t == _ibn6w34i.PostedIssue) {
      return _ibn6w34i.PostedIssue.fromJson(data) as T;
    }
    if (t == _il77500d.Project) {
      return _il77500d.Project.fromJson(data) as T;
    }
    if (t == _iwzf5evk.ProjectDeletion) {
      return _iwzf5evk.ProjectDeletion.fromJson(data) as T;
    }
    if (t == _iei4gihb.ProjectEvent) {
      return _iei4gihb.ProjectEvent.fromJson(data) as T;
    }
    if (t == _isay0ulr.ProjectEventKind) {
      return _isay0ulr.ProjectEventKind.fromJson(data) as T;
    }
    if (t == _i4a693ae.ProjectFit) {
      return _i4a693ae.ProjectFit.fromJson(data) as T;
    }
    if (t == _iv2p20wl.ProjectFolder) {
      return _iv2p20wl.ProjectFolder.fromJson(data) as T;
    }
    if (t == _i7jarf71.ProjectGone) {
      return _i7jarf71.ProjectGone.fromJson(data) as T;
    }
    if (t == _ipfvovj2.ProjectNumbers) {
      return _ipfvovj2.ProjectNumbers.fromJson(data) as T;
    }
    if (t == _i2hgiy3s.ProjectNumbersEvent) {
      return _i2hgiy3s.ProjectNumbersEvent.fromJson(data) as T;
    }
    if (t == _iaf5tbg4.ProjectNumbersEventKind) {
      return _iaf5tbg4.ProjectNumbersEventKind.fromJson(data) as T;
    }
    if (t == _iwd98cku.ProjectPalette) {
      return _iwd98cku.ProjectPalette.fromJson(data) as T;
    }
    if (t == _i4z6w5vh.ProjectRenaming) {
      return _i4z6w5vh.ProjectRenaming.fromJson(data) as T;
    }
    if (t == _iypac0i1.ProjectStep) {
      return _iypac0i1.ProjectStep.fromJson(data) as T;
    }
    if (t == _i9095ikn.ProjectView) {
      return _i9095ikn.ProjectView.fromJson(data) as T;
    }
    if (t == _ind04dd7.RepositoryPulls) {
      return _ind04dd7.RepositoryPulls.fromJson(data) as T;
    }
    if (t == _ih60ug28.Review) {
      return _ih60ug28.Review.fromJson(data) as T;
    }
    if (t == _iky56yb7.ReviewBlame) {
      return _iky56yb7.ReviewBlame.fromJson(data) as T;
    }
    if (t == _i4a9wbs7.ReviewBlameCommit) {
      return _i4a9wbs7.ReviewBlameCommit.fromJson(data) as T;
    }
    if (t == _iy3zl9t2.ReviewBox) {
      return _iy3zl9t2.ReviewBox.fromJson(data) as T;
    }
    if (t == _ilnq2her.ReviewChange) {
      return _ilnq2her.ReviewChange.fromJson(data) as T;
    }
    if (t == _ikygpuga.ReviewChangeCommits) {
      return _ikygpuga.ReviewChangeCommits.fromJson(data) as T;
    }
    if (t == _iedpuvyy.ReviewChangeWriters) {
      return _iedpuvyy.ReviewChangeWriters.fromJson(data) as T;
    }
    if (t == _i5ivrqxz.ReviewChanges) {
      return _i5ivrqxz.ReviewChanges.fromJson(data) as T;
    }
    if (t == _igv4ia1e.ReviewCheck) {
      return _igv4ia1e.ReviewCheck.fromJson(data) as T;
    }
    if (t == _idrhgj5p.ReviewCheckEvent) {
      return _idrhgj5p.ReviewCheckEvent.fromJson(data) as T;
    }
    if (t == _iaing1gp.ReviewCheckEventKind) {
      return _iaing1gp.ReviewCheckEventKind.fromJson(data) as T;
    }
    if (t == _iyszw5yl.ReviewCheckFound) {
      return _iyszw5yl.ReviewCheckFound.fromJson(data) as T;
    }
    if (t == _igb5iie5.ReviewCheckLine) {
      return _igb5iie5.ReviewCheckLine.fromJson(data) as T;
    }
    if (t == _ikndn6u3.ReviewCheckLines) {
      return _ikndn6u3.ReviewCheckLines.fromJson(data) as T;
    }
    if (t == _il2zpxfo.ReviewCheckLog) {
      return _il2zpxfo.ReviewCheckLog.fromJson(data) as T;
    }
    if (t == _i1td0afn.ReviewCheckLogState) {
      return _i1td0afn.ReviewCheckLogState.fromJson(data) as T;
    }
    if (t == _imiz2jz9.ReviewCheckMark) {
      return _imiz2jz9.ReviewCheckMark.fromJson(data) as T;
    }
    if (t == _ief3w3en.ReviewCheckOnBase) {
      return _ief3w3en.ReviewCheckOnBase.fromJson(data) as T;
    }
    if (t == _iariqmrx.ReviewCheckStep) {
      return _iariqmrx.ReviewCheckStep.fromJson(data) as T;
    }
    if (t == _ia62l3k7.ReviewChecks) {
      return _ia62l3k7.ReviewChecks.fromJson(data) as T;
    }
    if (t == _is4y63tk.ReviewChecksMove) {
      return _is4y63tk.ReviewChecksMove.fromJson(data) as T;
    }
    if (t == _irpl5g74.ReviewChecksRow) {
      return _irpl5g74.ReviewChecksRow.fromJson(data) as T;
    }
    if (t == _i2tbzsf3.ReviewChecksState) {
      return _i2tbzsf3.ReviewChecksState.fromJson(data) as T;
    }
    if (t == _iv3tka8d.ReviewClose) {
      return _iv3tka8d.ReviewClose.fromJson(data) as T;
    }
    if (t == _ioo9tun8.ReviewCode) {
      return _ioo9tun8.ReviewCode.fromJson(data) as T;
    }
    if (t == _iv26w7fn.ReviewCodePart) {
      return _iv26w7fn.ReviewCodePart.fromJson(data) as T;
    }
    if (t == _ijo948zk.ReviewComing) {
      return _ijo948zk.ReviewComing.fromJson(data) as T;
    }
    if (t == _iosy0oca.ReviewComingStep) {
      return _iosy0oca.ReviewComingStep.fromJson(data) as T;
    }
    if (t == _i1gvg0tt.ReviewCommit) {
      return _i1gvg0tt.ReviewCommit.fromJson(data) as T;
    }
    if (t == _iaz67c0f.ReviewCommitChanges) {
      return _iaz67c0f.ReviewCommitChanges.fromJson(data) as T;
    }
    if (t == _iz0152gx.ReviewCommitDiff) {
      return _iz0152gx.ReviewCommitDiff.fromJson(data) as T;
    }
    if (t == _i0pv2k4n.ReviewEvent) {
      return _i0pv2k4n.ReviewEvent.fromJson(data) as T;
    }
    if (t == _in0tt7w6.ReviewEventKind) {
      return _in0tt7w6.ReviewEventKind.fromJson(data) as T;
    }
    if (t == _idwnjs5l.ReviewFile) {
      return _idwnjs5l.ReviewFile.fromJson(data) as T;
    }
    if (t == _iafrekxi.ReviewFileStatus) {
      return _iafrekxi.ReviewFileStatus.fromJson(data) as T;
    }
    if (t == _ifieldc2.ReviewFolder) {
      return _ifieldc2.ReviewFolder.fromJson(data) as T;
    }
    if (t == _isdmqnj1.ReviewFolderView) {
      return _isdmqnj1.ReviewFolderView.fromJson(data) as T;
    }
    if (t == _ijb1a1bk.ReviewFoundSymbol) {
      return _ijb1a1bk.ReviewFoundSymbol.fromJson(data) as T;
    }
    if (t == _iwhl2975.ReviewGitHub) {
      return _iwhl2975.ReviewGitHub.fromJson(data) as T;
    }
    if (t == _iodztgep.ReviewGitHubComment) {
      return _iodztgep.ReviewGitHubComment.fromJson(data) as T;
    }
    if (t == _i9ndl5do.ReviewGitHubThread) {
      return _i9ndl5do.ReviewGitHubThread.fromJson(data) as T;
    }
    if (t == _isoojfr7.ReviewGroup) {
      return _isoojfr7.ReviewGroup.fromJson(data) as T;
    }
    if (t == _ijdh77j4.ReviewLanded) {
      return _ijdh77j4.ReviewLanded.fromJson(data) as T;
    }
    if (t == _inq9r5xv.ReviewLine) {
      return _inq9r5xv.ReviewLine.fromJson(data) as T;
    }
    if (t == _i62g39y0.ReviewLineKind) {
      return _i62g39y0.ReviewLineKind.fromJson(data) as T;
    }
    if (t == _iigtmeow.ReviewLines) {
      return _iigtmeow.ReviewLines.fromJson(data) as T;
    }
    if (t == _iddtv3g7.ReviewLinked) {
      return _iddtv3g7.ReviewLinked.fromJson(data) as T;
    }
    if (t == _i98s306x.ReviewMark) {
      return _i98s306x.ReviewMark.fromJson(data) as T;
    }
    if (t == _i106tj0i.ReviewNoteCommits) {
      return _i106tj0i.ReviewNoteCommits.fromJson(data) as T;
    }
    if (t == _i2g2h1sv.ReviewNoteLines) {
      return _i2g2h1sv.ReviewNoteLines.fromJson(data) as T;
    }
    if (t == _i7dhy9d6.ReviewPartMark) {
      return _i7dhy9d6.ReviewPartMark.fromJson(data) as T;
    }
    if (t == _ihcdp5m2.ReviewPending) {
      return _ihcdp5m2.ReviewPending.fromJson(data) as T;
    }
    if (t == _isnhsa2j.ReviewPicture) {
      return _isnhsa2j.ReviewPicture.fromJson(data) as T;
    }
    if (t == _iuio2prm.ReviewPlace) {
      return _iuio2prm.ReviewPlace.fromJson(data) as T;
    }
    if (t == _ip563wxo.ReviewPostComment) {
      return _ip563wxo.ReviewPostComment.fromJson(data) as T;
    }
    if (t == _iitm34dz.ReviewPostReply) {
      return _iitm34dz.ReviewPostReply.fromJson(data) as T;
    }
    if (t == _irp4dsap.ReviewPostReview) {
      return _irp4dsap.ReviewPostReview.fromJson(data) as T;
    }
    if (t == _iyoi8x4p.ReviewPostSheet) {
      return _iyoi8x4p.ReviewPostSheet.fromJson(data) as T;
    }
    if (t == _ij9cqlgd.ReviewPosted) {
      return _ij9cqlgd.ReviewPosted.fromJson(data) as T;
    }
    if (t == _irta6286.ReviewPull) {
      return _irta6286.ReviewPull.fromJson(data) as T;
    }
    if (t == _i7vyolpv.ReviewPush) {
      return _i7vyolpv.ReviewPush.fromJson(data) as T;
    }
    if (t == _ip6qijdd.ReviewPushView) {
      return _ip6qijdd.ReviewPushView.fromJson(data) as T;
    }
    if (t == _ihqrywpl.ReviewRow) {
      return _ihqrywpl.ReviewRow.fromJson(data) as T;
    }
    if (t == _ib4pe2cb.ReviewSeen) {
      return _ib4pe2cb.ReviewSeen.fromJson(data) as T;
    }
    if (t == _iwnzkj03.ReviewSide) {
      return _iwnzkj03.ReviewSide.fromJson(data) as T;
    }
    if (t == _i7mhcepg.ReviewSize) {
      return _i7mhcepg.ReviewSize.fromJson(data) as T;
    }
    if (t == _ighdrvox.ReviewSource) {
      return _ighdrvox.ReviewSource.fromJson(data) as T;
    }
    if (t == _ijvy3j7o.ReviewState) {
      return _ijvy3j7o.ReviewState.fromJson(data) as T;
    }
    if (t == _ix3m44kx.ReviewStateMove) {
      return _ix3m44kx.ReviewStateMove.fromJson(data) as T;
    }
    if (t == _iz4mag5x.ReviewSymbol) {
      return _iz4mag5x.ReviewSymbol.fromJson(data) as T;
    }
    if (t == _i7lak8g6.ReviewSymbolPlace) {
      return _i7lak8g6.ReviewSymbolPlace.fromJson(data) as T;
    }
    if (t == _in6dn2md.ReviewSymbolUse) {
      return _in6dn2md.ReviewSymbolUse.fromJson(data) as T;
    }
    if (t == _ikcajcoq.ReviewTalk) {
      return _ikcajcoq.ReviewTalk.fromJson(data) as T;
    }
    if (t == _i6hd6g3u.ReviewTalkKind) {
      return _i6hd6g3u.ReviewTalkKind.fromJson(data) as T;
    }
    if (t == _io2u0b8o.ReviewTalkState) {
      return _io2u0b8o.ReviewTalkState.fromJson(data) as T;
    }
    if (t == _ihod9vqr.ReviewTestCall) {
      return _ihod9vqr.ReviewTestCall.fromJson(data) as T;
    }
    if (t == _iunv6nh4.ReviewTestFile) {
      return _iunv6nh4.ReviewTestFile.fromJson(data) as T;
    }
    if (t == _i2xm3gm4.ReviewTestKind) {
      return _i2xm3gm4.ReviewTestKind.fromJson(data) as T;
    }
    if (t == _irvzzkm7.ReviewTestStatus) {
      return _irvzzkm7.ReviewTestStatus.fromJson(data) as T;
    }
    if (t == _isxffccd.ReviewTestWord) {
      return _isxffccd.ReviewTestWord.fromJson(data) as T;
    }
    if (t == _ile0005j.ReviewTestWordChange) {
      return _ile0005j.ReviewTestWordChange.fromJson(data) as T;
    }
    if (t == _i76fs1b8.ReviewTests) {
      return _i76fs1b8.ReviewTests.fromJson(data) as T;
    }
    if (t == _i3vt4tuk.ReviewText) {
      return _i3vt4tuk.ReviewText.fromJson(data) as T;
    }
    if (t == _igzuigd5.ReviewToken) {
      return _igzuigd5.ReviewToken.fromJson(data) as T;
    }
    if (t == _iqz0giyj.ReviewTokenKind) {
      return _iqz0giyj.ReviewTokenKind.fromJson(data) as T;
    }
    if (t == _i4zj4y19.ReviewUnit) {
      return _i4zj4y19.ReviewUnit.fromJson(data) as T;
    }
    if (t == _if1pg745.ReviewUnitView) {
      return _if1pg745.ReviewUnitView.fromJson(data) as T;
    }
    if (t == _ig2kz3v8.ReviewVerdict) {
      return _ig2kz3v8.ReviewVerdict.fromJson(data) as T;
    }
    if (t == _i5q8ky6w.ReviewView) {
      return _i5q8ky6w.ReviewView.fromJson(data) as T;
    }
    if (t == _ivdy8d6a.ReviewViewMove) {
      return _ivdy8d6a.ReviewViewMove.fromJson(data) as T;
    }
    if (t == _ikmk48kv.ReviewedCommit) {
      return _ikmk48kv.ReviewedCommit.fromJson(data) as T;
    }
    if (t == _i2sw5gxi.WorkEvent) {
      return _i2sw5gxi.WorkEvent.fromJson(data) as T;
    }
    if (t == _ipltfs0v.WorkEventKind) {
      return _ipltfs0v.WorkEventKind.fromJson(data) as T;
    }
    if (t == _i0cgvr4e.WorkFolder) {
      return _i0cgvr4e.WorkFolder.fromJson(data) as T;
    }
    if (t == _iuzxgfz6.WorkKept) {
      return _iuzxgfz6.WorkKept.fromJson(data) as T;
    }
    if (t == _idrp07bl.WorkRow) {
      return _idrp07bl.WorkRow.fromJson(data) as T;
    }
    if (t == _ihwt9qy5.WorkRowKind) {
      return _ihwt9qy5.WorkRowKind.fromJson(data) as T;
    }
    if (t == _ihuhsxmx.WorkUnit) {
      return _ihuhsxmx.WorkUnit.fromJson(data) as T;
    }
    if (t == _ik7i5y50.WorkWaits) {
      return _ik7i5y50.WorkWaits.fromJson(data) as T;
    }
    if (t == _i06nx1t9.AgentRole) {
      return _i06nx1t9.AgentRole.fromJson(data) as T;
    }
    if (t == _iqirpgzr.RoleTemplate) {
      return _iqirpgzr.RoleTemplate.fromJson(data) as T;
    }
    if (t == _izxbl2c5.RolesEvent) {
      return _izxbl2c5.RolesEvent.fromJson(data) as T;
    }
    if (t == _ic1p970h.RolesEventKind) {
      return _ic1p970h.RolesEventKind.fromJson(data) as T;
    }
    if (t == _iwi6nf2z.StartsFresh) {
      return _iwi6nf2z.StartsFresh.fromJson(data) as T;
    }
    if (t == _ipqpvh1p.TeamTemplate) {
      return _ipqpvh1p.TeamTemplate.fromJson(data) as T;
    }
    if (t == _ie4w1wxq.TeamTemplateAgent) {
      return _ie4w1wxq.TeamTemplateAgent.fromJson(data) as T;
    }
    if (t == _ilkcx22a.TemplatePlace) {
      return _ilkcx22a.TemplatePlace.fromJson(data) as T;
    }
    if (t == _i30gpul7.Routine) {
      return _i30gpul7.Routine.fromJson(data) as T;
    }
    if (t == _ixiauzou.RoutineLine) {
      return _ixiauzou.RoutineLine.fromJson(data) as T;
    }
    if (t == _ixypgg50.RoutineMove) {
      return _ixypgg50.RoutineMove.fromJson(data) as T;
    }
    if (t == _i4pf9mwz.RoutineStep) {
      return _i4pf9mwz.RoutineStep.fromJson(data) as T;
    }
    if (t == _i5u5ef5q.RoutinesEvent) {
      return _i5u5ef5q.RoutinesEvent.fromJson(data) as T;
    }
    if (t == _ifvgpy0l.RoutinesEventKind) {
      return _ifvgpy0l.RoutinesEventKind.fromJson(data) as T;
    }
    if (t == _iqhsauip.RowNumber) {
      return _iqhsauip.RowNumber.fromJson(data) as T;
    }
    if (t == _im7gcnvy.RuleRow) {
      return _im7gcnvy.RuleRow.fromJson(data) as T;
    }
    if (t == _i23eiuma.RuleRowStatus) {
      return _i23eiuma.RuleRowStatus.fromJson(data) as T;
    }
    if (t == _ikipbbku.StarAsk) {
      return _ikipbbku.StarAsk.fromJson(data) as T;
    }
    if (t == _iblpr2fo.StarOutcome) {
      return _iblpr2fo.StarOutcome.fromJson(data) as T;
    }
    if (t == _i2nxs1bk.EarlierUnits) {
      return _i2nxs1bk.EarlierUnits.fromJson(data) as T;
    }
    if (t == _inzkjam3.StateBlock) {
      return _inzkjam3.StateBlock.fromJson(data) as T;
    }
    if (t == _ifyec8zy.StateBlockView) {
      return _ifyec8zy.StateBlockView.fromJson(data) as T;
    }
    if (t == _i71jmoo3.StateClosed) {
      return _i71jmoo3.StateClosed.fromJson(data) as T;
    }
    if (t == _idev2tsj.StateEntry) {
      return _idev2tsj.StateEntry.fromJson(data) as T;
    }
    if (t == _isgup22x.StateEntryKind) {
      return _isgup22x.StateEntryKind.fromJson(data) as T;
    }
    if (t == _i9qqlyrr.StateEvent) {
      return _i9qqlyrr.StateEvent.fromJson(data) as T;
    }
    if (t == _iupfs36u.StateEventKind) {
      return _iupfs36u.StateEventKind.fromJson(data) as T;
    }
    if (t == _i5nkautg.StateItemKind) {
      return _i5nkautg.StateItemKind.fromJson(data) as T;
    }
    if (t == _i3mw7z9o.StateLand) {
      return _i3mw7z9o.StateLand.fromJson(data) as T;
    }
    if (t == _ih6sh00x.StateLandUnit) {
      return _ih6sh00x.StateLandUnit.fromJson(data) as T;
    }
    if (t == _ia1gwqkw.StateLine) {
      return _ia1gwqkw.StateLine.fromJson(data) as T;
    }
    if (t == _ikcg568c.StateMember) {
      return _ikcg568c.StateMember.fromJson(data) as T;
    }
    if (t == _inwk0r1c.StateNews) {
      return _inwk0r1c.StateNews.fromJson(data) as T;
    }
    if (t == _im4r3kpx.StateOpen) {
      return _im4r3kpx.StateOpen.fromJson(data) as T;
    }
    if (t == _irrpryll.StateSeen) {
      return _irrpryll.StateSeen.fromJson(data) as T;
    }
    if (t == _i87ijajv.StateUnit) {
      return _i87ijajv.StateUnit.fromJson(data) as T;
    }
    if (t == _iwhaw9mb.StateWait) {
      return _iwhaw9mb.StateWait.fromJson(data) as T;
    }
    if (t == _ik0xk59v.HouseLine) {
      return _ik0xk59v.HouseLine.fromJson(data) as T;
    }
    if (t == _iijholvw.MemberAsk) {
      return _iijholvw.MemberAsk.fromJson(data) as T;
    }
    if (t == _i6x84fa7.TeamMember) {
      return _i6x84fa7.TeamMember.fromJson(data) as T;
    }
    if (t == _iz3ib3zs.TeamMemberView) {
      return _iz3ib3zs.TeamMemberView.fromJson(data) as T;
    }
    if (t == _ifonk1qt.ChatTerminal) {
      return _ifonk1qt.ChatTerminal.fromJson(data) as T;
    }
    if (t == _i7usbpmn.TerminalsEvent) {
      return _i7usbpmn.TerminalsEvent.fromJson(data) as T;
    }
    if (t == _i1nm3kow.TerminalsEventKind) {
      return _i1nm3kow.TerminalsEventKind.fromJson(data) as T;
    }
    if (t == _i57mmuz2.ChatThread) {
      return _i57mmuz2.ChatThread.fromJson(data) as T;
    }
    if (t == _ioe601xb.QuotedWords) {
      return _ioe601xb.QuotedWords.fromJson(data) as T;
    }
    if (t == _ibld1vu0.ThreadEvent) {
      return _ibld1vu0.ThreadEvent.fromJson(data) as T;
    }
    if (t == _i5eujt25.ThreadEventKind) {
      return _i5eujt25.ThreadEventKind.fromJson(data) as T;
    }
    if (t == _iyrddyu2.ThreadSpan) {
      return _iyrddyu2.ThreadSpan.fromJson(data) as T;
    }
    if (t == _i1ay4d2v.ThreadSpanKind) {
      return _i1ay4d2v.ThreadSpanKind.fromJson(data) as T;
    }
    if (t == _i5xifqr2.ScrollStretch) {
      return _i5xifqr2.ScrollStretch.fromJson(data) as T;
    }
    if (t == _ifo5fqqg.ScrolledView) {
      return _ifo5fqqg.ScrolledView.fromJson(data) as T;
    }
    if (t == _ikgd41hb.SheetOver) {
      return _ikgd41hb.SheetOver.fromJson(data) as T;
    }
    if (t == _ihhxzbxh.AgentSwitch) {
      return _ihhxzbxh.AgentSwitch.fromJson(data) as T;
    }
    if (t == _i8luflfn.ArtifactLink) {
      return _i8luflfn.ArtifactLink.fromJson(data) as T;
    }
    if (t == _i9o1x8ky.ChatItem) {
      return _i9o1x8ky.ChatItem.fromJson(data) as T;
    }
    if (t == _isft1r15.ChatItemKind) {
      return _isft1r15.ChatItemKind.fromJson(data) as T;
    }
    if (t == _i2iyzbpy.ChatLink) {
      return _i2iyzbpy.ChatLink.fromJson(data) as T;
    }
    if (t == _itw8g5u8.ChatLinks) {
      return _itw8g5u8.ChatLinks.fromJson(data) as T;
    }
    if (t == _i1d613q3.ChatMap) {
      return _i1d613q3.ChatMap.fromJson(data) as T;
    }
    if (t == _imp8ll7y.ChatPage) {
      return _imp8ll7y.ChatPage.fromJson(data) as T;
    }
    if (t == _i2omzmyl.ChatPageLead) {
      return _i2omzmyl.ChatPageLead.fromJson(data) as T;
    }
    if (t == _i6c78sgh.ChatTranscript) {
      return _i6c78sgh.ChatTranscript.fromJson(data) as T;
    }
    if (t == _it4fccl7.CompactionCause) {
      return _it4fccl7.CompactionCause.fromJson(data) as T;
    }
    if (t == _ihk4ayx9.GoalActor) {
      return _ihk4ayx9.GoalActor.fromJson(data) as T;
    }
    if (t == _is5wx3kk.GoalLine) {
      return _is5wx3kk.GoalLine.fromJson(data) as T;
    }
    if (t == _iac4ir0q.GoalStep) {
      return _iac4ir0q.GoalStep.fromJson(data) as T;
    }
    if (t == _iu1cflst.HeldWords) {
      return _iu1cflst.HeldWords.fromJson(data) as T;
    }
    if (t == _iwjhxx40.KeptScan) {
      return _iwjhxx40.KeptScan.fromJson(data) as T;
    }
    if (t == _i6lvuti1.LostConnectionEnd) {
      return _i6lvuti1.LostConnectionEnd.fromJson(data) as T;
    }
    if (t == _iv0tgx7g.LostConnectionLine) {
      return _iv0tgx7g.LostConnectionLine.fromJson(data) as T;
    }
    if (t == _i5wtag5m.MapDay) {
      return _i5wtag5m.MapDay.fromJson(data) as T;
    }
    if (t == _i39r3be9.MapStretch) {
      return _i39r3be9.MapStretch.fromJson(data) as T;
    }
    if (t == _izp3iumo.ScannedCall) {
      return _izp3iumo.ScannedCall.fromJson(data) as T;
    }
    if (t == _imas31zy.ScannedCommand) {
      return _imas31zy.ScannedCommand.fromJson(data) as T;
    }
    if (t == _iccn6c22.ScannedRun) {
      return _iccn6c22.ScannedRun.fromJson(data) as T;
    }
    if (t == _ie49zq19.ScannedRuns) {
      return _ie49zq19.ScannedRuns.fromJson(data) as T;
    }
    if (t == _ix3g5ccn.ScannedScript) {
      return _ix3g5ccn.ScannedScript.fromJson(data) as T;
    }
    if (t == _iv1p218m.ScannedSkill) {
      return _iv1p218m.ScannedSkill.fromJson(data) as T;
    }
    if (t == _i47bjhfp.ScannedWake) {
      return _i47bjhfp.ScannedWake.fromJson(data) as T;
    }
    if (t == _iyno4158.StopLine) {
      return _iyno4158.StopLine.fromJson(data) as T;
    }
    if (t == _i9oje0rk.SubscriptionLine) {
      return _i9oje0rk.SubscriptionLine.fromJson(data) as T;
    }
    if (t == _ix9yl91h.ToolKind) {
      return _ix9yl91h.ToolKind.fromJson(data) as T;
    }
    if (t == _ilp7x3uj.TranscriptPart) {
      return _ilp7x3uj.TranscriptPart.fromJson(data) as T;
    }
    if (t == _igor8ojn.LandEntry) {
      return _igor8ojn.LandEntry.fromJson(data) as T;
    }
    if (t == _iab2orfa.LandEntryIndex) {
      return _iab2orfa.LandEntryIndex.fromJson(data) as T;
    }
    if (t == _ie1tql5m.LandFlake) {
      return _ie1tql5m.LandFlake.fromJson(data) as T;
    }
    if (t == _imflvbqj.LandPart) {
      return _imflvbqj.LandPart.fromJson(data) as T;
    }
    if (t == _i5xd60fo.LandPhase) {
      return _i5xd60fo.LandPhase.fromJson(data) as T;
    }
    if (t == _io7bxb8w.LandPlace) {
      return _io7bxb8w.LandPlace.fromJson(data) as T;
    }
    if (t == _i15z8yln.LandPullRequest) {
      return _i15z8yln.LandPullRequest.fromJson(data) as T;
    }
    if (t == _isncf82w.LandRemade) {
      return _isncf82w.LandRemade.fromJson(data) as T;
    }
    if (t == _ivp2r9oe.NightlyRun) {
      return _ivp2r9oe.NightlyRun.fromJson(data) as T;
    }
    if (t == _i3jseyln.TeamUnit) {
      return _i3jseyln.TeamUnit.fromJson(data) as T;
    }
    if (t == _ix6kcl5o.UnitLand) {
      return _ix6kcl5o.UnitLand.fromJson(data) as T;
    }
    if (t == _ij5p11qa.UnitLine) {
      return _ij5p11qa.UnitLine.fromJson(data) as T;
    }
    if (t == _i2ojpafs.UnitPullRequest) {
      return _i2ojpafs.UnitPullRequest.fromJson(data) as T;
    }
    if (t == _ifp8tk3f.UnitStatus) {
      return _ifp8tk3f.UnitStatus.fromJson(data) as T;
    }
    if (t == _ilhkkugp.UnitStep) {
      return _ilhkkugp.UnitStep.fromJson(data) as T;
    }
    if (t == _ixpy1uf2.UnitStepKind) {
      return _ixpy1uf2.UnitStepKind.fromJson(data) as T;
    }
    if (t == _i2h80x4f.UnitTry) {
      return _i2h80x4f.UnitTry.fromJson(data) as T;
    }
    if (t == _ii8dchqw.UnreadCause) {
      return _ii8dchqw.UnreadCause.fromJson(data) as T;
    }
    if (t == _ixdf9z7o.WakeAsk) {
      return _ixdf9z7o.WakeAsk.fromJson(data) as T;
    }
    if (t == _ikwwsa28.WakeKind) {
      return _ikwwsa28.WakeKind.fromJson(data) as T;
    }
    if (t == _is.getType<_irb0gbfv.RuddrAccount?>()) {
      return (data != null ? _irb0gbfv.RuddrAccount.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_id8disx5.RuddrAccountStage?>()) {
      return (data != null ? _id8disx5.RuddrAccountStage.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i7trc162.RuddrPrice?>()) {
      return (data != null ? _i7trc162.RuddrPrice.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ifg6cgrg.AgentCan?>()) {
      return (data != null ? _ifg6cgrg.AgentCan.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i4bf1f4d.AgentDescriptor?>()) {
      return (data != null ? _i4bf1f4d.AgentDescriptor.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_itog65rr.AgentErrorKind?>()) {
      return (data != null ? _itog65rr.AgentErrorKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i5njomxk.AgentException?>()) {
      return (data != null ? _i5njomxk.AgentException.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_izkpm8ig.AgentKind?>()) {
      return (data != null ? _izkpm8ig.AgentKind.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ijrovelc.AgentLog?>()) {
      return (data != null ? _ijrovelc.AgentLog.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ii2fywgk.AgentModels?>()) {
      return (data != null ? _ii2fywgk.AgentModels.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iy8n6kxv.AgentSession?>()) {
      return (data != null ? _iy8n6kxv.AgentSession.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iny3obup.AgentShortcut?>()) {
      return (data != null ? _iny3obup.AgentShortcut.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iqpmy2uf.AgentState?>()) {
      return (data != null ? _iqpmy2uf.AgentState.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i78drb9x.AgentStatusView?>()) {
      return (data != null ? _i78drb9x.AgentStatusView.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iezswjo8.AgentStop?>()) {
      return (data != null ? _iezswjo8.AgentStop.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i7toboks.AgentView?>()) {
      return (data != null ? _i7toboks.AgentView.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ivp3ei8d.ApprovalRequest?>()) {
      return (data != null ? _ivp3ei8d.ApprovalRequest.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ixn6xgka.BringInOutcome?>()) {
      return (data != null ? _ixn6xgka.BringInOutcome.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i1cj2i24.BringInResult?>()) {
      return (data != null ? _i1cj2i24.BringInResult.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iperzs8b.BringInStart?>()) {
      return (data != null ? _iperzs8b.BringInStart.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_it0ouhcs.ChatColumnsBefore?>()) {
      return (data != null ? _it0ouhcs.ChatColumnsBefore.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iuz2xkt3.ChatFresh?>()) {
      return (data != null ? _iuz2xkt3.ChatFresh.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_icduexa0.ChatHandover?>()) {
      return (data != null ? _icduexa0.ChatHandover.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i77r6q13.ChatLostConnection?>()) {
      return (data != null ? _i77r6q13.ChatLostConnection.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iz0ttvim.ChatPause?>()) {
      return (data != null ? _iz0ttvim.ChatPause.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iz6dwt1j.ChatPick?>()) {
      return (data != null ? _iz6dwt1j.ChatPick.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_io1ypd1q.ChatShortcuts?>()) {
      return (data != null ? _io1ypd1q.ChatShortcuts.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ib3gbhvt.ChatStop?>()) {
      return (data != null ? _ib3gbhvt.ChatStop.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iid90cel.ChatSwitch?>()) {
      return (data != null ? _iid90cel.ChatSwitch.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_if6fjrzg.ComingIn?>()) {
      return (data != null ? _if6fjrzg.ComingIn.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i05vqdbu.FleetEvent?>()) {
      return (data != null ? _i05vqdbu.FleetEvent.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ibwbjfb4.FleetEventKind?>()) {
      return (data != null ? _ibwbjfb4.FleetEventKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iz8imw26.FoundAgent?>()) {
      return (data != null ? _iz8imw26.FoundAgent.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ie1wktu8.FoundEvent?>()) {
      return (data != null ? _ie1wktu8.FoundEvent.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i64l1ltz.FoundEventKind?>()) {
      return (data != null ? _i64l1ltz.FoundEventKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_if64mspp.FoundPlace?>()) {
      return (data != null ? _if64mspp.FoundPlace.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iy34ghes.FoundRepository?>()) {
      return (data != null ? _iy34ghes.FoundRepository.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i3bp1x15.FoundVia?>()) {
      return (data != null ? _i3bp1x15.FoundVia.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iwdp4nuo.HeldDequeue?>()) {
      return (data != null ? _iwdp4nuo.HeldDequeue.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_izmubjjy.HeldMessage?>()) {
      return (data != null ? _izmubjjy.HeldMessage.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iphg2u0l.HeldState?>()) {
      return (data != null ? _iphg2u0l.HeldState.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i6r409nh.LaunchRequest?>()) {
      return (data != null ? _i6r409nh.LaunchRequest.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ieu4puon.ListedAgentModel?>()) {
      return (data != null ? _ieu4puon.ListedAgentModel.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iiw4xunc.MessageChip?>()) {
      return (data != null ? _iiw4xunc.MessageChip.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iq186e3t.MessageChipKind?>()) {
      return (data != null ? _iq186e3t.MessageChipKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i97kj96s.NextAgent?>()) {
      return (data != null ? _i97kj96s.NextAgent.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ig6ufwoh.PulledMessage?>()) {
      return (data != null ? _ig6ufwoh.PulledMessage.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ivy343fl.PulledMessages?>()) {
      return (data != null ? _ivy343fl.PulledMessages.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i57yxfei.RunsOn?>()) {
      return (data != null ? _i57yxfei.RunsOn.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iwyenrhc.SendFate?>()) {
      return (data != null ? _iwyenrhc.SendFate.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i1on0z1k.SendFateKind?>()) {
      return (data != null ? _i1on0z1k.SendFateKind.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i74gh3uf.SentMessage?>()) {
      return (data != null ? _i74gh3uf.SentMessage.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_igpz21nt.SessionDefault?>()) {
      return (data != null ? _igpz21nt.SessionDefault.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_id82vc12.SessionState?>()) {
      return (data != null ? _id82vc12.SessionState.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_imtaw5iu.ShortcutKind?>()) {
      return (data != null ? _imtaw5iu.ShortcutKind.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iwv41k9o.ShortcutSource?>()) {
      return (data != null ? _iwv41k9o.ShortcutSource.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ib99fkpd.ShortcutsEvent?>()) {
      return (data != null ? _ib99fkpd.ShortcutsEvent.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iqeuq346.ShortcutsEventKind?>()) {
      return (data != null ? _iqeuq346.ShortcutsEventKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i4ot0f9d.TakenCall?>()) {
      return (data != null ? _i4ot0f9d.TakenCall.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_isqvmmse.TerminalEvent?>()) {
      return (data != null ? _isqvmmse.TerminalEvent.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ita8ab23.TerminalEventKind?>()) {
      return (data != null ? _ita8ab23.TerminalEventKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i1klqora.TerminalView?>()) {
      return (data != null ? _i1klqora.TerminalView.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i8fkuv63.TerminalViewKind?>()) {
      return (data != null ? _i8fkuv63.TerminalViewKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iwng0ffk.VersionMove?>()) {
      return (data != null ? _iwng0ffk.VersionMove.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ie44jpe2.ApprovalAnswer?>()) {
      return (data != null ? _ie44jpe2.ApprovalAnswer.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ip0cqfke.ApprovalEnd?>()) {
      return (data != null ? _ip0cqfke.ApprovalEnd.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i3i9x6ws.ApprovalKind?>()) {
      return (data != null ? _i3i9x6ws.ApprovalKind.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i8sno6ia.ApprovalLine?>()) {
      return (data != null ? _i8sno6ia.ApprovalLine.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_idbe0abd.ApprovalOutcome?>()) {
      return (data != null ? _idbe0abd.ApprovalOutcome.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i6b87oad.AppPlace?>()) {
      return (data != null ? _i6b87oad.AppPlace.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ik0dxo2n.Call?>()) {
      return (data != null ? _ik0dxo2n.Call.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_inflqq9d.CallEvent?>()) {
      return (data != null ? _inflqq9d.CallEvent.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ijwqrzzu.CallEventKind?>()) {
      return (data != null ? _ijwqrzzu.CallEventKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iao5ak7z.CallNamed?>()) {
      return (data != null ? _iao5ak7z.CallNamed.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iskhtoa7.CallShow?>()) {
      return (data != null ? _iskhtoa7.CallShow.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iltlxgot.CallSince?>()) {
      return (data != null ? _iltlxgot.CallSince.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ihlx01hx.CallType?>()) {
      return (data != null ? _ihlx01hx.CallType.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ir29q5nd.CallView?>()) {
      return (data != null ? _ir29q5nd.CallView.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iecu561z.Device?>()) {
      return (data != null ? _iecu561z.Device.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ibbp572x.DevicePlatform?>()) {
      return (data != null ? _ibbp572x.DevicePlatform.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ir1itzfs.ServerChange?>()) {
      return (data != null ? _ir1itzfs.ServerChange.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i8u3euam.ServerChanges?>()) {
      return (data != null ? _i8u3euam.ServerChanges.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_io54afi8.BackgroundRun?>()) {
      return (data != null ? _io54afi8.BackgroundRun.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i8ztw3dw.BackgroundRunKind?>()) {
      return (data != null ? _i8ztw3dw.BackgroundRunKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ij2ub1xr.BoxDraft?>()) {
      return (data != null ? _ij2ub1xr.BoxDraft.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i7rtsbcx.CallRun?>()) {
      return (data != null ? _i7rtsbcx.CallRun.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i9taiusw.Chat?>()) {
      return (data != null ? _i9taiusw.Chat.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iuegxogr.ChatDraft?>()) {
      return (data != null ? _iuegxogr.ChatDraft.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ixhji1eo.ChatEvent?>()) {
      return (data != null ? _ixhji1eo.ChatEvent.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ieicy4bv.ChatEventKind?>()) {
      return (data != null ? _ieicy4bv.ChatEventKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ipenmzk2.ChatFound?>()) {
      return (data != null ? _ipenmzk2.ChatFound.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_io99hmrj.ChatFoundItem?>()) {
      return (data != null ? _io99hmrj.ChatFoundItem.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iaxqba9r.ChatFoundKind?>()) {
      return (data != null ? _iaxqba9r.ChatFoundKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_it7kkm31.ChatFoundMark?>()) {
      return (data != null ? _it7kkm31.ChatFoundMark.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i1ptz1t8.ChatImage?>()) {
      return (data != null ? _i1ptz1t8.ChatImage.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i8quhv57.ChatIssue?>()) {
      return (data != null ? _i8quhv57.ChatIssue.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i7aowtra.ChatListEvent?>()) {
      return (data != null ? _i7aowtra.ChatListEvent.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_isty8tfh.ChatListEventKind?>()) {
      return (data != null ? _isty8tfh.ChatListEventKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_id8excqf.ChatListRow?>()) {
      return (data != null ? _id8excqf.ChatListRow.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ix5id5zz.ChatOn?>()) {
      return (data != null ? _ix5id5zz.ChatOn.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_icq36fic.ChatOnKept?>()) {
      return (data != null ? _icq36fic.ChatOnKept.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iobie2lg.ChatPull?>()) {
      return (data != null ? _iobie2lg.ChatPull.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i3s4ensb.ChatRowRead?>()) {
      return (data != null ? _i3s4ensb.ChatRowRead.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i3e20nyr.ChatSaid?>()) {
      return (data != null ? _i3e20nyr.ChatSaid.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iwcvrgwu.ChatStep?>()) {
      return (data != null ? _iwcvrgwu.ChatStep.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ituiopa6.ChatStepKind?>()) {
      return (data != null ? _ituiopa6.ChatStepKind.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iw0jtppu.ChatUnit?>()) {
      return (data != null ? _iw0jtppu.ChatUnit.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ifxh7pdw.ChatsFound?>()) {
      return (data != null ? _ifxh7pdw.ChatsFound.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ibibs95h.CommandPrinted?>()) {
      return (data != null ? _ibibs95h.CommandPrinted.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iyntk669.Compaction?>()) {
      return (data != null ? _iyntk669.Compaction.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i6ydh8df.DraftImage?>()) {
      return (data != null ? _i6ydh8df.DraftImage.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iab5fkgq.DraftPlace?>()) {
      return (data != null ? _iab5fkgq.DraftPlace.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i9fj9wtv.DraftPlaceKind?>()) {
      return (data != null ? _i9fj9wtv.DraftPlaceKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ismtyfze.DraftWrite?>()) {
      return (data != null ? _ismtyfze.DraftWrite.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iu3d8b2d.DraftsEvent?>()) {
      return (data != null ? _iu3d8b2d.DraftsEvent.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ifae4h55.DraftsEventKind?>()) {
      return (data != null ? _ifae4h55.DraftsEventKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iqz4l3vb.Interruption?>()) {
      return (data != null ? _iqz4l3vb.Interruption.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i5jtqp51.InterruptionCause?>()) {
      return (data != null ? _i5jtqp51.InterruptionCause.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ilux1cnk.LimitWait?>()) {
      return (data != null ? _ilux1cnk.LimitWait.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iff9ewbf.MetGoal?>()) {
      return (data != null ? _iff9ewbf.MetGoal.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i2qdaurv.ChatDecision?>()) {
      return (data != null ? _i2qdaurv.ChatDecision.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i9c939uf.ChatDecisionMove?>()) {
      return (data != null ? _i9c939uf.ChatDecisionMove.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i6is0m13.ChatGoal?>()) {
      return (data != null ? _i6is0m13.ChatGoal.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i9casiav.ChatGoalState?>()) {
      return (data != null ? _i9casiav.ChatGoalState.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_imhwqpuy.ChatHistory?>()) {
      return (data != null ? _imhwqpuy.ChatHistory.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ivzap185.ChatLoop?>()) {
      return (data != null ? _ivzap185.ChatLoop.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iea9m5pi.ChatModel?>()) {
      return (data != null ? _iea9m5pi.ChatModel.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iha5vow1.ChatModelEvent?>()) {
      return (data != null ? _iha5vow1.ChatModelEvent.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i1ryuxsg.ChatModelEventKind?>()) {
      return (data != null ? _i1ryuxsg.ChatModelEventKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ia7fzy07.ChatModelPart?>()) {
      return (data != null ? _ia7fzy07.ChatModelPart.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iqgmjyex.ChatPageMove?>()) {
      return (data != null ? _iqgmjyex.ChatPageMove.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_itdwluik.ChatPageState?>()) {
      return (data != null ? _itdwluik.ChatPageState.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i2ohblrl.ChatReview?>()) {
      return (data != null ? _i2ohblrl.ChatReview.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_its2m41i.ChatState?>()) {
      return (data != null ? _its2m41i.ChatState.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i8xqkqti.ChatTurn?>()) {
      return (data != null ? _i8xqkqti.ChatTurn.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iaxv24bf.ChatView?>()) {
      return (data != null ? _iaxv24bf.ChatView.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_itjlei9x.GoalAction?>()) {
      return (data != null ? _itjlei9x.GoalAction.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_indnx6qs.HeldChat?>()) {
      return (data != null ? _indnx6qs.HeldChat.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ihhfu33b.NewChatDraft?>()) {
      return (data != null ? _ihhfu33b.NewChatDraft.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i4jwxyjx.PauseAllChoice?>()) {
      return (data != null ? _i4jwxyjx.PauseAllChoice.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i3ex02kt.PauseAllTold?>()) {
      return (data != null ? _i3ex02kt.PauseAllTold.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i1pnxl6t.PickPhase?>()) {
      return (data != null ? _i1pnxl6t.PickPhase.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ig0cowym.PictureUp?>()) {
      return (data != null ? _ig0cowym.PictureUp.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_imlcyme6.PlaceDraft?>()) {
      return (data != null ? _imlcyme6.PlaceDraft.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ip2hzpxc.RunEnd?>()) {
      return (data != null ? _ip2hzpxc.RunEnd.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_is067kxn.RunEnding?>()) {
      return (data != null ? _is067kxn.RunEnding.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ix11dsu8.RunRecord?>()) {
      return (data != null ? _ix11dsu8.RunRecord.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iqgrgmcy.StagedMessage?>()) {
      return (data != null ? _iqgrgmcy.StagedMessage.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i33tzfai.SubagentAt?>()) {
      return (data != null ? _i33tzfai.SubagentAt.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ilj8u1ii.SubagentEvent?>()) {
      return (data != null ? _ilj8u1ii.SubagentEvent.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ivdw3prz.SubagentRun?>()) {
      return (data != null ? _ivdw3prz.SubagentRun.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i9qy1uxo.SubagentsNow?>()) {
      return (data != null ? _i9qy1uxo.SubagentsNow.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_igyhimbz.TakenRole?>()) {
      return (data != null ? _igyhimbz.TakenRole.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ihldb9t7.TranscriptMark?>()) {
      return (data != null ? _ihldb9t7.TranscriptMark.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i2wdaqwy.AnsweredThread?>()) {
      return (data != null ? _i2wdaqwy.AnsweredThread.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ifofaywz.AnsweredThreadKind?>()) {
      return (data != null ? _ifofaywz.AnsweredThreadKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i0am9l1y.CaptureSize?>()) {
      return (data != null ? _i0am9l1y.CaptureSize.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ijr8bnqw.CheckAnswer?>()) {
      return (data != null ? _ijr8bnqw.CheckAnswer.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ismbzuvx.Decision?>()) {
      return (data != null ? _ismbzuvx.Decision.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_idadqy53.DecisionBlock?>()) {
      return (data != null ? _idadqy53.DecisionBlock.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ixxvjhbd.DecisionCode?>()) {
      return (data != null ? _ixxvjhbd.DecisionCode.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i2g96knl.DecisionCommit?>()) {
      return (data != null ? _i2g96knl.DecisionCommit.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iir6lv4h.DecisionEntry?>()) {
      return (data != null ? _iir6lv4h.DecisionEntry.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i26xl887.DecisionEntryKind?>()) {
      return (data != null ? _i26xl887.DecisionEntryKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ivrwypui.DecisionEvent?>()) {
      return (data != null ? _ivrwypui.DecisionEvent.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ibfjdagy.DecisionEventKind?>()) {
      return (data != null ? _ibfjdagy.DecisionEventKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i5b3eafs.DecisionKind?>()) {
      return (data != null ? _i5b3eafs.DecisionKind.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ilqih05k.DecisionMatch?>()) {
      return (data != null ? _ilqih05k.DecisionMatch.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i5pq6poa.DecisionState?>()) {
      return (data != null ? _i5pq6poa.DecisionState.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iirggyxv.DecisionVersion?>()) {
      return (data != null ? _iirggyxv.DecisionVersion.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i3fmutsc.DecisionViewEvent?>()) {
      return (data != null ? _i3fmutsc.DecisionViewEvent.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iouhbuty.DecisionViewEventKind?>()) {
      return (data != null
              ? _iouhbuty.DecisionViewEventKind.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_irdy6fkq.DecisionWaitsOn?>()) {
      return (data != null ? _irdy6fkq.DecisionWaitsOn.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iraho4mw.MatchedIn?>()) {
      return (data != null ? _iraho4mw.MatchedIn.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iajc5uk8.SaidDay?>()) {
      return (data != null ? _iajc5uk8.SaidDay.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iwvx0u37.TitledOption?>()) {
      return (data != null ? _iwvx0u37.TitledOption.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iigzgt1p.AnswerReportOutcome?>()) {
      return (data != null
              ? _iigzgt1p.AnswerReportOutcome.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_i8k3z77e.AnsweredWrong?>()) {
      return (data != null ? _i8k3z77e.AnsweredWrong.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ieftgd7d.FilesCode?>()) {
      return (data != null ? _ieftgd7d.FilesCode.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i281yib3.FilesEntry?>()) {
      return (data != null ? _i281yib3.FilesEntry.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i6xq80ku.FilesFile?>()) {
      return (data != null ? _i6xq80ku.FilesFile.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ieq95g12.FilesFileEvent?>()) {
      return (data != null ? _ieq95g12.FilesFileEvent.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iqr66206.FilesFileEventKind?>()) {
      return (data != null ? _iqr66206.FilesFileEventKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ipwg6cop.FilesLinked?>()) {
      return (data != null ? _ipwg6cop.FilesLinked.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ip6ybbfe.FilesMatch?>()) {
      return (data != null ? _ip6ybbfe.FilesMatch.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i6qlacaj.FilesMatches?>()) {
      return (data != null ? _i6qlacaj.FilesMatches.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ihh0h2cs.FilesNames?>()) {
      return (data != null ? _ihh0h2cs.FilesNames.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iimcudou.FilesNoteLines?>()) {
      return (data != null ? _iimcudou.FilesNoteLines.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i0tfx8nw.FilesNoted?>()) {
      return (data != null ? _i0tfx8nw.FilesNoted.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ifv2531e.FilesTreeEvent?>()) {
      return (data != null ? _ifv2531e.FilesTreeEvent.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_imzs5doi.FilesTreeEventKind?>()) {
      return (data != null ? _imzs5doi.FilesTreeEventKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iqjan5kk.FilesWorktree?>()) {
      return (data != null ? _iqjan5kk.FilesWorktree.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iebu9ehu.FilesWorktreeKind?>()) {
      return (data != null ? _iebu9ehu.FilesWorktreeKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_irrqoiq9.NamedFile?>()) {
      return (data != null ? _irrqoiq9.NamedFile.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ixohv655.NamedPlace?>()) {
      return (data != null ? _ixohv655.NamedPlace.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i36rypl6.NamedText?>()) {
      return (data != null ? _i36rypl6.NamedText.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_in92y96k.RoutineCallsTimeCameModel?>()) {
      return (data != null
              ? _in92y96k.RoutineCallsTimeCameModel.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_i7qm067u.Collaborator?>()) {
      return (data != null ? _i7qm067u.Collaborator.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i1cnl8b1.CollaboratorLogin?>()) {
      return (data != null ? _i1cnl8b1.CollaboratorLogin.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iq5qxngv.CollaboratorPlace?>()) {
      return (data != null ? _iq5qxngv.CollaboratorPlace.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ibp8tggc.CollaboratorStanding?>()) {
      return (data != null
              ? _ibp8tggc.CollaboratorStanding.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_iniuhj0q.CollaboratorsEvent?>()) {
      return (data != null ? _iniuhj0q.CollaboratorsEvent.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i3fcdrj6.CollaboratorsEventKind?>()) {
      return (data != null
              ? _i3fcdrj6.CollaboratorsEventKind.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_izwj60ty.IssueAgent?>()) {
      return (data != null ? _izwj60ty.IssueAgent.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ipfr0bal.IssueAgentHow?>()) {
      return (data != null ? _ipfr0bal.IssueAgentHow.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iy44j1kq.IssueChat?>()) {
      return (data != null ? _iy44j1kq.IssueChat.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i4hil7kp.IssueComment?>()) {
      return (data != null ? _i4hil7kp.IssueComment.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ibyu4oo4.IssueCopy?>()) {
      return (data != null ? _ibyu4oo4.IssueCopy.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iln68t9t.IssueCopyComment?>()) {
      return (data != null ? _iln68t9t.IssueCopyComment.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ir3plvk2.IssueCopyRead?>()) {
      return (data != null ? _ir3plvk2.IssueCopyRead.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i8w51v2d.IssueFound?>()) {
      return (data != null ? _i8w51v2d.IssueFound.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_idumqfu9.IssueFoundIn?>()) {
      return (data != null ? _idumqfu9.IssueFoundIn.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ixcvq8ny.IssueGiven?>()) {
      return (data != null ? _ixcvq8ny.IssueGiven.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_idvieb44.IssueGlance?>()) {
      return (data != null ? _idvieb44.IssueGlance.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iftmie1b.IssueGroup?>()) {
      return (data != null ? _iftmie1b.IssueGroup.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_impy0val.IssueLooks?>()) {
      return (data != null ? _impy0val.IssueLooks.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_io8tgyrs.IssueNotePlace?>()) {
      return (data != null ? _io8tgyrs.IssueNotePlace.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iz0dxfog.IssuePostSheet?>()) {
      return (data != null ? _iz0dxfog.IssuePostSheet.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ij8h1vzf.IssueReply?>()) {
      return (data != null ? _ij8h1vzf.IssueReply.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ikcpceif.IssueReplyDraft?>()) {
      return (data != null ? _ikcpceif.IssueReplyDraft.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i00ixar5.IssueRow?>()) {
      return (data != null ? _i00ixar5.IssueRow.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iqzkmego.IssueTab?>()) {
      return (data != null ? _iqzkmego.IssueTab.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i3y88x1a.IssueWord?>()) {
      return (data != null ? _i3y88x1a.IssueWord.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i0wxgehl.IssueYours?>()) {
      return (data != null ? _i0wxgehl.IssueYours.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iai7w7ge.IssuesEvent?>()) {
      return (data != null ? _iai7w7ge.IssuesEvent.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ig0eamvc.IssuesEventKind?>()) {
      return (data != null ? _ig0eamvc.IssuesEventKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i6ipkfr8.IssuesFound?>()) {
      return (data != null ? _i6ipkfr8.IssuesFound.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ik93z6nn.PullCopy?>()) {
      return (data != null ? _ik93z6nn.PullCopy.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ig5p5mgy.PullRequestAct?>()) {
      return (data != null ? _ig5p5mgy.PullRequestAct.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i3lfmblc.PullRequestEvent?>()) {
      return (data != null ? _i3lfmblc.PullRequestEvent.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iahhz987.PullRequestEventKind?>()) {
      return (data != null
              ? _iahhz987.PullRequestEventKind.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_i04l6roa.PullRequestIgnore?>()) {
      return (data != null ? _i04l6roa.PullRequestIgnore.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_inr2scs9.PullRequestIssue?>()) {
      return (data != null ? _inr2scs9.PullRequestIssue.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i8gj18a2.PullRequestLane?>()) {
      return (data != null ? _i8gj18a2.PullRequestLane.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i0oanxh2.PullRequestPerson?>()) {
      return (data != null ? _i0oanxh2.PullRequestPerson.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ivx8oo22.PullRequestPin?>()) {
      return (data != null ? _ivx8oo22.PullRequestPin.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iz6lil6r.PullRequestPlace?>()) {
      return (data != null ? _iz6lil6r.PullRequestPlace.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i3n68ty0.PullRequestPrepared?>()) {
      return (data != null
              ? _i3n68ty0.PullRequestPrepared.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_i8691j3s.PullRequestReviewer?>()) {
      return (data != null
              ? _i8691j3s.PullRequestReviewer.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_igofs35x.PullRequestRow?>()) {
      return (data != null ? _igofs35x.PullRequestRow.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ispbi0ed.PullRequestStanding?>()) {
      return (data != null
              ? _ispbi0ed.PullRequestStanding.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_i3inxwxq.PullRequestState?>()) {
      return (data != null ? _i3inxwxq.PullRequestState.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ia1uixvt.UnpostedEvent?>()) {
      return (data != null ? _ia1uixvt.UnpostedEvent.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_io94r724.UnpostedEventKind?>()) {
      return (data != null ? _io94r724.UnpostedEventKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ibsrmlfs.UnpostedKind?>()) {
      return (data != null ? _ibsrmlfs.UnpostedKind.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i0buhxpv.UnpostedRow?>()) {
      return (data != null ? _i0buhxpv.UnpostedRow.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ixfww8wf.UnpostedState?>()) {
      return (data != null ? _ixfww8wf.UnpostedState.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iexmk4ky.AccountWatchers?>()) {
      return (data != null ? _iexmk4ky.AccountWatchers.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i1pfxwxd.AgentSessions?>()) {
      return (data != null ? _i1pfxwxd.AgentSessions.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_igo6q28x.AgentSignIn?>()) {
      return (data != null ? _igo6q28x.AgentSignIn.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i1urz4px.AgentSignInWay?>()) {
      return (data != null ? _i1urz4px.AgentSignInWay.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ig2gi11t.AgentSubscription?>()) {
      return (data != null ? _ig2gi11t.AgentSubscription.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iqilxphf.AwakeHeld?>()) {
      return (data != null ? _iqilxphf.AwakeHeld.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iaf5m9gk.AwakePick?>()) {
      return (data != null ? _iaf5m9gk.AwakePick.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i8yxadr1.DiskEvent?>()) {
      return (data != null ? _i8yxadr1.DiskEvent.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i06nsdye.DiskEventKind?>()) {
      return (data != null ? _i06nsdye.DiskEventKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_isjs505x.DiskOutage?>()) {
      return (data != null ? _isjs505x.DiskOutage.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ihkb8kzr.DiskPart?>()) {
      return (data != null ? _ihkb8kzr.DiskPart.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_in9bwv1r.DiskPartKind?>()) {
      return (data != null ? _in9bwv1r.DiskPartKind.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i5ljpgbt.DiskReading?>()) {
      return (data != null ? _i5ljpgbt.DiskReading.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i4qyehz7.DiskTrouble?>()) {
      return (data != null ? _i4qyehz7.DiskTrouble.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i4apepl4.DiskTroubleKind?>()) {
      return (data != null ? _i4apepl4.DiskTroubleKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ihja130y.Machine?>()) {
      return (data != null ? _ihja130y.Machine.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_idzml7vp.MachineAdding?>()) {
      return (data != null ? _idzml7vp.MachineAdding.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i08xg42k.MachineAwake?>()) {
      return (data != null ? _i08xg42k.MachineAwake.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_irhdi6ve.MachineDrive?>()) {
      return (data != null ? _irhdi6ve.MachineDrive.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ii4j2dhl.MachineEvent?>()) {
      return (data != null ? _ii4j2dhl.MachineEvent.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_icbqejlz.MachineEventKind?>()) {
      return (data != null ? _icbqejlz.MachineEventKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i2lzizib.MachineGap?>()) {
      return (data != null ? _i2lzizib.MachineGap.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ifvsg2r5.MachineGroup?>()) {
      return (data != null ? _ifvsg2r5.MachineGroup.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ittzhzmj.MachineHolder?>()) {
      return (data != null ? _ittzhzmj.MachineHolder.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i9zybpsg.MachineHolderKind?>()) {
      return (data != null ? _i9zybpsg.MachineHolderKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_injglmo5.MachinePart?>()) {
      return (data != null ? _injglmo5.MachinePart.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_izts1xe1.MachinePartKind?>()) {
      return (data != null ? _izts1xe1.MachinePartKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_izoc0qqm.MainReading?>()) {
      return (data != null ? _izoc0qqm.MainReading.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i6czu3bj.ProjectDisk?>()) {
      return (data != null ? _i6czu3bj.ProjectDisk.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ijnubevn.ProviderReadState?>()) {
      return (data != null ? _ijnubevn.ProviderReadState.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_inj1xnrb.ProviderReading?>()) {
      return (data != null ? _inj1xnrb.ProviderReading.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i1vr4tis.ProviderSubscription?>()) {
      return (data != null
              ? _i1vr4tis.ProviderSubscription.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_ilb53s7p.RoomWindow?>()) {
      return (data != null ? _ilb53s7p.RoomWindow.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ie5ocawp.SubscriptionLimit?>()) {
      return (data != null ? _ie5ocawp.SubscriptionLimit.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_im21a5qh.SubscriptionPlan?>()) {
      return (data != null ? _im21a5qh.SubscriptionPlan.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i8oxjd3o.UsageWindow?>()) {
      return (data != null ? _i8oxjd3o.UsageWindow.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ipmz32v8.UsageWindowKind?>()) {
      return (data != null ? _ipmz32v8.UsageWindowKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_izod2o0p.WorktreeDisk?>()) {
      return (data != null ? _izod2o0p.WorktreeDisk.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ilvl13mb.DraftGiven?>()) {
      return (data != null ? _ilvl13mb.DraftGiven.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i5h3fpey.MarkdownChange?>()) {
      return (data != null ? _i5h3fpey.MarkdownChange.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i4cbbxtw.MarkdownSaved?>()) {
      return (data != null ? _i4cbbxtw.MarkdownSaved.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ig0e5iww.Page?>()) {
      return (data != null ? _ig0e5iww.Page.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i9jqdasl.PageEntry?>()) {
      return (data != null ? _i9jqdasl.PageEntry.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iepgrjnw.PageEntryKind?>()) {
      return (data != null ? _iepgrjnw.PageEntryKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ioagwrax.PageEvent?>()) {
      return (data != null ? _ioagwrax.PageEvent.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i7suu64y.PageEventKind?>()) {
      return (data != null ? _i7suu64y.PageEventKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i8dh62eg.PageFilePart?>()) {
      return (data != null ? _i8dh62eg.PageFilePart.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i67crfi2.PageKind?>()) {
      return (data != null ? _i67crfi2.PageKind.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iev1fdm4.PageNotes?>()) {
      return (data != null ? _iev1fdm4.PageNotes.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i3e0tjjv.PageVersion?>()) {
      return (data != null ? _i3e0tjjv.PageVersion.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ifc85y26.PageViewEvent?>()) {
      return (data != null ? _ifc85y26.PageViewEvent.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iz9rjmps.PageViewEventKind?>()) {
      return (data != null ? _iz9rjmps.PageViewEventKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iv05v7cv.PagesStyle?>()) {
      return (data != null ? _iv05v7cv.PagesStyle.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ixninb5k.PagesStyleChoice?>()) {
      return (data != null ? _ixninb5k.PagesStyleChoice.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_idqlo371.SaveLine?>()) {
      return (data != null ? _idqlo371.SaveLine.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_irn7o6bo.PairedDevice?>()) {
      return (data != null ? _irn7o6bo.PairedDevice.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ie08vow4.PairedPhone?>()) {
      return (data != null ? _ie08vow4.PairedPhone.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iomllbds.PairedPhonesEvent?>()) {
      return (data != null ? _iomllbds.PairedPhonesEvent.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ivyil440.PairedPhonesEventKind?>()) {
      return (data != null
              ? _ivyil440.PairedPhonesEventKind.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_iohucy14.PairingCode?>()) {
      return (data != null ? _iohucy14.PairingCode.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i5xdnp6w.PairingQr?>()) {
      return (data != null ? _i5xdnp6w.PairingQr.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i9k9qys9.PairingStand?>()) {
      return (data != null ? _i9k9qys9.PairingStand.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iyyqlhox.PairingState?>()) {
      return (data != null ? _iyyqlhox.PairingState.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iv9l6959.PairingToken?>()) {
      return (data != null ? _iv9l6959.PairingToken.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i0skrqit.PairingWay?>()) {
      return (data != null ? _i0skrqit.PairingWay.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i59hgc8h.PhonePairingEvent?>()) {
      return (data != null ? _i59hgc8h.PhonePairingEvent.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iwtsw11s.PhonePairingEventKind?>()) {
      return (data != null
              ? _iwtsw11s.PhonePairingEventKind.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_i3vc1mrf.ArtifactsEvent?>()) {
      return (data != null ? _i3vc1mrf.ArtifactsEvent.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ild5ak9t.ArtifactsEventKind?>()) {
      return (data != null ? _ild5ak9t.ArtifactsEventKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i36s2wkv.FolderWorkKind?>()) {
      return (data != null ? _i36s2wkv.FolderWorkKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iarn4dbw.FolderWorkView?>()) {
      return (data != null ? _iarn4dbw.FolderWorkView.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i2wxef9x.GitHubFork?>()) {
      return (data != null ? _i2wxef9x.GitHubFork.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iiahb00e.Note?>()) {
      return (data != null ? _iiahb00e.Note.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i2vbbbi4.NoteAuthor?>()) {
      return (data != null ? _i2vbbbi4.NoteAuthor.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iu8v5227.NotePlace?>()) {
      return (data != null ? _iu8v5227.NotePlace.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ihroa95k.NoteView?>()) {
      return (data != null ? _ihroa95k.NoteView.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ibn6w34i.PostedIssue?>()) {
      return (data != null ? _ibn6w34i.PostedIssue.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_il77500d.Project?>()) {
      return (data != null ? _il77500d.Project.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iwzf5evk.ProjectDeletion?>()) {
      return (data != null ? _iwzf5evk.ProjectDeletion.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iei4gihb.ProjectEvent?>()) {
      return (data != null ? _iei4gihb.ProjectEvent.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_isay0ulr.ProjectEventKind?>()) {
      return (data != null ? _isay0ulr.ProjectEventKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i4a693ae.ProjectFit?>()) {
      return (data != null ? _i4a693ae.ProjectFit.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iv2p20wl.ProjectFolder?>()) {
      return (data != null ? _iv2p20wl.ProjectFolder.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i7jarf71.ProjectGone?>()) {
      return (data != null ? _i7jarf71.ProjectGone.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ipfvovj2.ProjectNumbers?>()) {
      return (data != null ? _ipfvovj2.ProjectNumbers.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i2hgiy3s.ProjectNumbersEvent?>()) {
      return (data != null
              ? _i2hgiy3s.ProjectNumbersEvent.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_iaf5tbg4.ProjectNumbersEventKind?>()) {
      return (data != null
              ? _iaf5tbg4.ProjectNumbersEventKind.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_iwd98cku.ProjectPalette?>()) {
      return (data != null ? _iwd98cku.ProjectPalette.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i4z6w5vh.ProjectRenaming?>()) {
      return (data != null ? _i4z6w5vh.ProjectRenaming.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iypac0i1.ProjectStep?>()) {
      return (data != null ? _iypac0i1.ProjectStep.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i9095ikn.ProjectView?>()) {
      return (data != null ? _i9095ikn.ProjectView.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ind04dd7.RepositoryPulls?>()) {
      return (data != null ? _ind04dd7.RepositoryPulls.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ih60ug28.Review?>()) {
      return (data != null ? _ih60ug28.Review.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iky56yb7.ReviewBlame?>()) {
      return (data != null ? _iky56yb7.ReviewBlame.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i4a9wbs7.ReviewBlameCommit?>()) {
      return (data != null ? _i4a9wbs7.ReviewBlameCommit.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iy3zl9t2.ReviewBox?>()) {
      return (data != null ? _iy3zl9t2.ReviewBox.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ilnq2her.ReviewChange?>()) {
      return (data != null ? _ilnq2her.ReviewChange.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ikygpuga.ReviewChangeCommits?>()) {
      return (data != null
              ? _ikygpuga.ReviewChangeCommits.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_iedpuvyy.ReviewChangeWriters?>()) {
      return (data != null
              ? _iedpuvyy.ReviewChangeWriters.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_i5ivrqxz.ReviewChanges?>()) {
      return (data != null ? _i5ivrqxz.ReviewChanges.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_igv4ia1e.ReviewCheck?>()) {
      return (data != null ? _igv4ia1e.ReviewCheck.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_idrhgj5p.ReviewCheckEvent?>()) {
      return (data != null ? _idrhgj5p.ReviewCheckEvent.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iaing1gp.ReviewCheckEventKind?>()) {
      return (data != null
              ? _iaing1gp.ReviewCheckEventKind.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_iyszw5yl.ReviewCheckFound?>()) {
      return (data != null ? _iyszw5yl.ReviewCheckFound.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_igb5iie5.ReviewCheckLine?>()) {
      return (data != null ? _igb5iie5.ReviewCheckLine.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ikndn6u3.ReviewCheckLines?>()) {
      return (data != null ? _ikndn6u3.ReviewCheckLines.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_il2zpxfo.ReviewCheckLog?>()) {
      return (data != null ? _il2zpxfo.ReviewCheckLog.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i1td0afn.ReviewCheckLogState?>()) {
      return (data != null
              ? _i1td0afn.ReviewCheckLogState.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_imiz2jz9.ReviewCheckMark?>()) {
      return (data != null ? _imiz2jz9.ReviewCheckMark.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ief3w3en.ReviewCheckOnBase?>()) {
      return (data != null ? _ief3w3en.ReviewCheckOnBase.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iariqmrx.ReviewCheckStep?>()) {
      return (data != null ? _iariqmrx.ReviewCheckStep.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ia62l3k7.ReviewChecks?>()) {
      return (data != null ? _ia62l3k7.ReviewChecks.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_is4y63tk.ReviewChecksMove?>()) {
      return (data != null ? _is4y63tk.ReviewChecksMove.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_irpl5g74.ReviewChecksRow?>()) {
      return (data != null ? _irpl5g74.ReviewChecksRow.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i2tbzsf3.ReviewChecksState?>()) {
      return (data != null ? _i2tbzsf3.ReviewChecksState.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iv3tka8d.ReviewClose?>()) {
      return (data != null ? _iv3tka8d.ReviewClose.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ioo9tun8.ReviewCode?>()) {
      return (data != null ? _ioo9tun8.ReviewCode.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iv26w7fn.ReviewCodePart?>()) {
      return (data != null ? _iv26w7fn.ReviewCodePart.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ijo948zk.ReviewComing?>()) {
      return (data != null ? _ijo948zk.ReviewComing.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iosy0oca.ReviewComingStep?>()) {
      return (data != null ? _iosy0oca.ReviewComingStep.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i1gvg0tt.ReviewCommit?>()) {
      return (data != null ? _i1gvg0tt.ReviewCommit.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iaz67c0f.ReviewCommitChanges?>()) {
      return (data != null
              ? _iaz67c0f.ReviewCommitChanges.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_iz0152gx.ReviewCommitDiff?>()) {
      return (data != null ? _iz0152gx.ReviewCommitDiff.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i0pv2k4n.ReviewEvent?>()) {
      return (data != null ? _i0pv2k4n.ReviewEvent.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_in0tt7w6.ReviewEventKind?>()) {
      return (data != null ? _in0tt7w6.ReviewEventKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_idwnjs5l.ReviewFile?>()) {
      return (data != null ? _idwnjs5l.ReviewFile.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iafrekxi.ReviewFileStatus?>()) {
      return (data != null ? _iafrekxi.ReviewFileStatus.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ifieldc2.ReviewFolder?>()) {
      return (data != null ? _ifieldc2.ReviewFolder.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_isdmqnj1.ReviewFolderView?>()) {
      return (data != null ? _isdmqnj1.ReviewFolderView.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ijb1a1bk.ReviewFoundSymbol?>()) {
      return (data != null ? _ijb1a1bk.ReviewFoundSymbol.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iwhl2975.ReviewGitHub?>()) {
      return (data != null ? _iwhl2975.ReviewGitHub.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iodztgep.ReviewGitHubComment?>()) {
      return (data != null
              ? _iodztgep.ReviewGitHubComment.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_i9ndl5do.ReviewGitHubThread?>()) {
      return (data != null ? _i9ndl5do.ReviewGitHubThread.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_isoojfr7.ReviewGroup?>()) {
      return (data != null ? _isoojfr7.ReviewGroup.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ijdh77j4.ReviewLanded?>()) {
      return (data != null ? _ijdh77j4.ReviewLanded.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_inq9r5xv.ReviewLine?>()) {
      return (data != null ? _inq9r5xv.ReviewLine.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i62g39y0.ReviewLineKind?>()) {
      return (data != null ? _i62g39y0.ReviewLineKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iigtmeow.ReviewLines?>()) {
      return (data != null ? _iigtmeow.ReviewLines.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iddtv3g7.ReviewLinked?>()) {
      return (data != null ? _iddtv3g7.ReviewLinked.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i98s306x.ReviewMark?>()) {
      return (data != null ? _i98s306x.ReviewMark.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i106tj0i.ReviewNoteCommits?>()) {
      return (data != null ? _i106tj0i.ReviewNoteCommits.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i2g2h1sv.ReviewNoteLines?>()) {
      return (data != null ? _i2g2h1sv.ReviewNoteLines.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i7dhy9d6.ReviewPartMark?>()) {
      return (data != null ? _i7dhy9d6.ReviewPartMark.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ihcdp5m2.ReviewPending?>()) {
      return (data != null ? _ihcdp5m2.ReviewPending.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_isnhsa2j.ReviewPicture?>()) {
      return (data != null ? _isnhsa2j.ReviewPicture.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iuio2prm.ReviewPlace?>()) {
      return (data != null ? _iuio2prm.ReviewPlace.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ip563wxo.ReviewPostComment?>()) {
      return (data != null ? _ip563wxo.ReviewPostComment.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iitm34dz.ReviewPostReply?>()) {
      return (data != null ? _iitm34dz.ReviewPostReply.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_irp4dsap.ReviewPostReview?>()) {
      return (data != null ? _irp4dsap.ReviewPostReview.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iyoi8x4p.ReviewPostSheet?>()) {
      return (data != null ? _iyoi8x4p.ReviewPostSheet.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ij9cqlgd.ReviewPosted?>()) {
      return (data != null ? _ij9cqlgd.ReviewPosted.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_irta6286.ReviewPull?>()) {
      return (data != null ? _irta6286.ReviewPull.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i7vyolpv.ReviewPush?>()) {
      return (data != null ? _i7vyolpv.ReviewPush.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ip6qijdd.ReviewPushView?>()) {
      return (data != null ? _ip6qijdd.ReviewPushView.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ihqrywpl.ReviewRow?>()) {
      return (data != null ? _ihqrywpl.ReviewRow.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ib4pe2cb.ReviewSeen?>()) {
      return (data != null ? _ib4pe2cb.ReviewSeen.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iwnzkj03.ReviewSide?>()) {
      return (data != null ? _iwnzkj03.ReviewSide.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i7mhcepg.ReviewSize?>()) {
      return (data != null ? _i7mhcepg.ReviewSize.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ighdrvox.ReviewSource?>()) {
      return (data != null ? _ighdrvox.ReviewSource.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ijvy3j7o.ReviewState?>()) {
      return (data != null ? _ijvy3j7o.ReviewState.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ix3m44kx.ReviewStateMove?>()) {
      return (data != null ? _ix3m44kx.ReviewStateMove.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iz4mag5x.ReviewSymbol?>()) {
      return (data != null ? _iz4mag5x.ReviewSymbol.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i7lak8g6.ReviewSymbolPlace?>()) {
      return (data != null ? _i7lak8g6.ReviewSymbolPlace.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_in6dn2md.ReviewSymbolUse?>()) {
      return (data != null ? _in6dn2md.ReviewSymbolUse.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ikcajcoq.ReviewTalk?>()) {
      return (data != null ? _ikcajcoq.ReviewTalk.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i6hd6g3u.ReviewTalkKind?>()) {
      return (data != null ? _i6hd6g3u.ReviewTalkKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_io2u0b8o.ReviewTalkState?>()) {
      return (data != null ? _io2u0b8o.ReviewTalkState.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ihod9vqr.ReviewTestCall?>()) {
      return (data != null ? _ihod9vqr.ReviewTestCall.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iunv6nh4.ReviewTestFile?>()) {
      return (data != null ? _iunv6nh4.ReviewTestFile.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i2xm3gm4.ReviewTestKind?>()) {
      return (data != null ? _i2xm3gm4.ReviewTestKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_irvzzkm7.ReviewTestStatus?>()) {
      return (data != null ? _irvzzkm7.ReviewTestStatus.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_isxffccd.ReviewTestWord?>()) {
      return (data != null ? _isxffccd.ReviewTestWord.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ile0005j.ReviewTestWordChange?>()) {
      return (data != null
              ? _ile0005j.ReviewTestWordChange.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_i76fs1b8.ReviewTests?>()) {
      return (data != null ? _i76fs1b8.ReviewTests.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i3vt4tuk.ReviewText?>()) {
      return (data != null ? _i3vt4tuk.ReviewText.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_igzuigd5.ReviewToken?>()) {
      return (data != null ? _igzuigd5.ReviewToken.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iqz0giyj.ReviewTokenKind?>()) {
      return (data != null ? _iqz0giyj.ReviewTokenKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i4zj4y19.ReviewUnit?>()) {
      return (data != null ? _i4zj4y19.ReviewUnit.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_if1pg745.ReviewUnitView?>()) {
      return (data != null ? _if1pg745.ReviewUnitView.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ig2kz3v8.ReviewVerdict?>()) {
      return (data != null ? _ig2kz3v8.ReviewVerdict.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i5q8ky6w.ReviewView?>()) {
      return (data != null ? _i5q8ky6w.ReviewView.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ivdy8d6a.ReviewViewMove?>()) {
      return (data != null ? _ivdy8d6a.ReviewViewMove.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ikmk48kv.ReviewedCommit?>()) {
      return (data != null ? _ikmk48kv.ReviewedCommit.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i2sw5gxi.WorkEvent?>()) {
      return (data != null ? _i2sw5gxi.WorkEvent.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ipltfs0v.WorkEventKind?>()) {
      return (data != null ? _ipltfs0v.WorkEventKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i0cgvr4e.WorkFolder?>()) {
      return (data != null ? _i0cgvr4e.WorkFolder.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iuzxgfz6.WorkKept?>()) {
      return (data != null ? _iuzxgfz6.WorkKept.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_idrp07bl.WorkRow?>()) {
      return (data != null ? _idrp07bl.WorkRow.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ihwt9qy5.WorkRowKind?>()) {
      return (data != null ? _ihwt9qy5.WorkRowKind.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ihuhsxmx.WorkUnit?>()) {
      return (data != null ? _ihuhsxmx.WorkUnit.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ik7i5y50.WorkWaits?>()) {
      return (data != null ? _ik7i5y50.WorkWaits.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i06nx1t9.AgentRole?>()) {
      return (data != null ? _i06nx1t9.AgentRole.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iqirpgzr.RoleTemplate?>()) {
      return (data != null ? _iqirpgzr.RoleTemplate.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_izxbl2c5.RolesEvent?>()) {
      return (data != null ? _izxbl2c5.RolesEvent.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ic1p970h.RolesEventKind?>()) {
      return (data != null ? _ic1p970h.RolesEventKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iwi6nf2z.StartsFresh?>()) {
      return (data != null ? _iwi6nf2z.StartsFresh.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ipqpvh1p.TeamTemplate?>()) {
      return (data != null ? _ipqpvh1p.TeamTemplate.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ie4w1wxq.TeamTemplateAgent?>()) {
      return (data != null ? _ie4w1wxq.TeamTemplateAgent.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ilkcx22a.TemplatePlace?>()) {
      return (data != null ? _ilkcx22a.TemplatePlace.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i30gpul7.Routine?>()) {
      return (data != null ? _i30gpul7.Routine.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ixiauzou.RoutineLine?>()) {
      return (data != null ? _ixiauzou.RoutineLine.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ixypgg50.RoutineMove?>()) {
      return (data != null ? _ixypgg50.RoutineMove.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i4pf9mwz.RoutineStep?>()) {
      return (data != null ? _i4pf9mwz.RoutineStep.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i5u5ef5q.RoutinesEvent?>()) {
      return (data != null ? _i5u5ef5q.RoutinesEvent.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ifvgpy0l.RoutinesEventKind?>()) {
      return (data != null ? _ifvgpy0l.RoutinesEventKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iqhsauip.RowNumber?>()) {
      return (data != null ? _iqhsauip.RowNumber.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_im7gcnvy.RuleRow?>()) {
      return (data != null ? _im7gcnvy.RuleRow.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i23eiuma.RuleRowStatus?>()) {
      return (data != null ? _i23eiuma.RuleRowStatus.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ikipbbku.StarAsk?>()) {
      return (data != null ? _ikipbbku.StarAsk.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iblpr2fo.StarOutcome?>()) {
      return (data != null ? _iblpr2fo.StarOutcome.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i2nxs1bk.EarlierUnits?>()) {
      return (data != null ? _i2nxs1bk.EarlierUnits.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_inzkjam3.StateBlock?>()) {
      return (data != null ? _inzkjam3.StateBlock.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ifyec8zy.StateBlockView?>()) {
      return (data != null ? _ifyec8zy.StateBlockView.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i71jmoo3.StateClosed?>()) {
      return (data != null ? _i71jmoo3.StateClosed.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_idev2tsj.StateEntry?>()) {
      return (data != null ? _idev2tsj.StateEntry.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_isgup22x.StateEntryKind?>()) {
      return (data != null ? _isgup22x.StateEntryKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i9qqlyrr.StateEvent?>()) {
      return (data != null ? _i9qqlyrr.StateEvent.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iupfs36u.StateEventKind?>()) {
      return (data != null ? _iupfs36u.StateEventKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i5nkautg.StateItemKind?>()) {
      return (data != null ? _i5nkautg.StateItemKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i3mw7z9o.StateLand?>()) {
      return (data != null ? _i3mw7z9o.StateLand.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ih6sh00x.StateLandUnit?>()) {
      return (data != null ? _ih6sh00x.StateLandUnit.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ia1gwqkw.StateLine?>()) {
      return (data != null ? _ia1gwqkw.StateLine.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ikcg568c.StateMember?>()) {
      return (data != null ? _ikcg568c.StateMember.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_inwk0r1c.StateNews?>()) {
      return (data != null ? _inwk0r1c.StateNews.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_im4r3kpx.StateOpen?>()) {
      return (data != null ? _im4r3kpx.StateOpen.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_irrpryll.StateSeen?>()) {
      return (data != null ? _irrpryll.StateSeen.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i87ijajv.StateUnit?>()) {
      return (data != null ? _i87ijajv.StateUnit.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iwhaw9mb.StateWait?>()) {
      return (data != null ? _iwhaw9mb.StateWait.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ik0xk59v.HouseLine?>()) {
      return (data != null ? _ik0xk59v.HouseLine.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iijholvw.MemberAsk?>()) {
      return (data != null ? _iijholvw.MemberAsk.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i6x84fa7.TeamMember?>()) {
      return (data != null ? _i6x84fa7.TeamMember.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iz3ib3zs.TeamMemberView?>()) {
      return (data != null ? _iz3ib3zs.TeamMemberView.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ifonk1qt.ChatTerminal?>()) {
      return (data != null ? _ifonk1qt.ChatTerminal.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i7usbpmn.TerminalsEvent?>()) {
      return (data != null ? _i7usbpmn.TerminalsEvent.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i1nm3kow.TerminalsEventKind?>()) {
      return (data != null ? _i1nm3kow.TerminalsEventKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i57mmuz2.ChatThread?>()) {
      return (data != null ? _i57mmuz2.ChatThread.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ioe601xb.QuotedWords?>()) {
      return (data != null ? _ioe601xb.QuotedWords.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ibld1vu0.ThreadEvent?>()) {
      return (data != null ? _ibld1vu0.ThreadEvent.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i5eujt25.ThreadEventKind?>()) {
      return (data != null ? _i5eujt25.ThreadEventKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iyrddyu2.ThreadSpan?>()) {
      return (data != null ? _iyrddyu2.ThreadSpan.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i1ay4d2v.ThreadSpanKind?>()) {
      return (data != null ? _i1ay4d2v.ThreadSpanKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i5xifqr2.ScrollStretch?>()) {
      return (data != null ? _i5xifqr2.ScrollStretch.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ifo5fqqg.ScrolledView?>()) {
      return (data != null ? _ifo5fqqg.ScrolledView.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ikgd41hb.SheetOver?>()) {
      return (data != null ? _ikgd41hb.SheetOver.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ihhxzbxh.AgentSwitch?>()) {
      return (data != null ? _ihhxzbxh.AgentSwitch.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i8luflfn.ArtifactLink?>()) {
      return (data != null ? _i8luflfn.ArtifactLink.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i9o1x8ky.ChatItem?>()) {
      return (data != null ? _i9o1x8ky.ChatItem.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_isft1r15.ChatItemKind?>()) {
      return (data != null ? _isft1r15.ChatItemKind.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i2iyzbpy.ChatLink?>()) {
      return (data != null ? _i2iyzbpy.ChatLink.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_itw8g5u8.ChatLinks?>()) {
      return (data != null ? _itw8g5u8.ChatLinks.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i1d613q3.ChatMap?>()) {
      return (data != null ? _i1d613q3.ChatMap.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_imp8ll7y.ChatPage?>()) {
      return (data != null ? _imp8ll7y.ChatPage.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i2omzmyl.ChatPageLead?>()) {
      return (data != null ? _i2omzmyl.ChatPageLead.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i6c78sgh.ChatTranscript?>()) {
      return (data != null ? _i6c78sgh.ChatTranscript.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_it4fccl7.CompactionCause?>()) {
      return (data != null ? _it4fccl7.CompactionCause.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ihk4ayx9.GoalActor?>()) {
      return (data != null ? _ihk4ayx9.GoalActor.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_is5wx3kk.GoalLine?>()) {
      return (data != null ? _is5wx3kk.GoalLine.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iac4ir0q.GoalStep?>()) {
      return (data != null ? _iac4ir0q.GoalStep.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iu1cflst.HeldWords?>()) {
      return (data != null ? _iu1cflst.HeldWords.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iwjhxx40.KeptScan?>()) {
      return (data != null ? _iwjhxx40.KeptScan.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i6lvuti1.LostConnectionEnd?>()) {
      return (data != null ? _i6lvuti1.LostConnectionEnd.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iv0tgx7g.LostConnectionLine?>()) {
      return (data != null ? _iv0tgx7g.LostConnectionLine.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i5wtag5m.MapDay?>()) {
      return (data != null ? _i5wtag5m.MapDay.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i39r3be9.MapStretch?>()) {
      return (data != null ? _i39r3be9.MapStretch.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_izp3iumo.ScannedCall?>()) {
      return (data != null ? _izp3iumo.ScannedCall.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_imas31zy.ScannedCommand?>()) {
      return (data != null ? _imas31zy.ScannedCommand.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iccn6c22.ScannedRun?>()) {
      return (data != null ? _iccn6c22.ScannedRun.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ie49zq19.ScannedRuns?>()) {
      return (data != null ? _ie49zq19.ScannedRuns.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ix3g5ccn.ScannedScript?>()) {
      return (data != null ? _ix3g5ccn.ScannedScript.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iv1p218m.ScannedSkill?>()) {
      return (data != null ? _iv1p218m.ScannedSkill.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i47bjhfp.ScannedWake?>()) {
      return (data != null ? _i47bjhfp.ScannedWake.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iyno4158.StopLine?>()) {
      return (data != null ? _iyno4158.StopLine.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i9oje0rk.SubscriptionLine?>()) {
      return (data != null ? _i9oje0rk.SubscriptionLine.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ix9yl91h.ToolKind?>()) {
      return (data != null ? _ix9yl91h.ToolKind.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ilp7x3uj.TranscriptPart?>()) {
      return (data != null ? _ilp7x3uj.TranscriptPart.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_igor8ojn.LandEntry?>()) {
      return (data != null ? _igor8ojn.LandEntry.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iab2orfa.LandEntryIndex?>()) {
      return (data != null ? _iab2orfa.LandEntryIndex.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ie1tql5m.LandFlake?>()) {
      return (data != null ? _ie1tql5m.LandFlake.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_imflvbqj.LandPart?>()) {
      return (data != null ? _imflvbqj.LandPart.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i5xd60fo.LandPhase?>()) {
      return (data != null ? _i5xd60fo.LandPhase.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_io7bxb8w.LandPlace?>()) {
      return (data != null ? _io7bxb8w.LandPlace.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i15z8yln.LandPullRequest?>()) {
      return (data != null ? _i15z8yln.LandPullRequest.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_isncf82w.LandRemade?>()) {
      return (data != null ? _isncf82w.LandRemade.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ivp2r9oe.NightlyRun?>()) {
      return (data != null ? _ivp2r9oe.NightlyRun.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i3jseyln.TeamUnit?>()) {
      return (data != null ? _i3jseyln.TeamUnit.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ix6kcl5o.UnitLand?>()) {
      return (data != null ? _ix6kcl5o.UnitLand.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ij5p11qa.UnitLine?>()) {
      return (data != null ? _ij5p11qa.UnitLine.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i2ojpafs.UnitPullRequest?>()) {
      return (data != null ? _i2ojpafs.UnitPullRequest.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ifp8tk3f.UnitStatus?>()) {
      return (data != null ? _ifp8tk3f.UnitStatus.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ilhkkugp.UnitStep?>()) {
      return (data != null ? _ilhkkugp.UnitStep.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ixpy1uf2.UnitStepKind?>()) {
      return (data != null ? _ixpy1uf2.UnitStepKind.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i2h80x4f.UnitTry?>()) {
      return (data != null ? _i2h80x4f.UnitTry.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ii8dchqw.UnreadCause?>()) {
      return (data != null ? _ii8dchqw.UnreadCause.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ixdf9z7o.WakeAsk?>()) {
      return (data != null ? _ixdf9z7o.WakeAsk.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ikwwsa28.WakeKind?>()) {
      return (data != null ? _ikwwsa28.WakeKind.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_imtqc230.MachinePlan?>()) {
      return (data != null ? _imtqc230.MachinePlan.fromJson(data) : null) as T;
    }
    if (t == List<_ifg6cgrg.AgentCan>) {
      return (data as List)
              .map((e) => deserialize<_ifg6cgrg.AgentCan>(e))
              .toList()
          as T;
    }
    if (t == List<String>) {
      return (data as List).map((e) => deserialize<String>(e)).toList() as T;
    }
    if (t == _is.getType<List<String>?>()) {
      return (data != null
              ? (data as List).map((e) => deserialize<String>(e)).toList()
              : null)
          as T;
    }
    if (t == List<_ieu4puon.ListedAgentModel>) {
      return (data as List)
              .map((e) => deserialize<_ieu4puon.ListedAgentModel>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_ieu4puon.ListedAgentModel>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_ieu4puon.ListedAgentModel>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_ivp3ei8d.ApprovalRequest>) {
      return (data as List)
              .map((e) => deserialize<_ivp3ei8d.ApprovalRequest>(e))
              .toList()
          as T;
    }
    if (t == List<_iny3obup.AgentShortcut>) {
      return (data as List)
              .map((e) => deserialize<_iny3obup.AgentShortcut>(e))
              .toList()
          as T;
    }
    if (t == List<_i7toboks.AgentView>) {
      return (data as List)
              .map((e) => deserialize<_i7toboks.AgentView>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_i7toboks.AgentView>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_i7toboks.AgentView>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_iy34ghes.FoundRepository>) {
      return (data as List)
              .map((e) => deserialize<_iy34ghes.FoundRepository>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_iy34ghes.FoundRepository>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_iy34ghes.FoundRepository>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_iz8imw26.FoundAgent>) {
      return (data as List)
              .map((e) => deserialize<_iz8imw26.FoundAgent>(e))
              .toList()
          as T;
    }
    if (t == List<_iiw4xunc.MessageChip>) {
      return (data as List)
              .map((e) => deserialize<_iiw4xunc.MessageChip>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_iiw4xunc.MessageChip>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_iiw4xunc.MessageChip>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_i1ptz1t8.ChatImage>) {
      return (data as List)
              .map((e) => deserialize<_i1ptz1t8.ChatImage>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_i1ptz1t8.ChatImage>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_i1ptz1t8.ChatImage>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<int>) {
      return (data as List).map((e) => deserialize<int>(e)).toList() as T;
    }
    if (t == _is.getType<List<int>?>()) {
      return (data != null
              ? (data as List).map((e) => deserialize<int>(e)).toList()
              : null)
          as T;
    }
    if (t == List<_iao5ak7z.CallNamed>) {
      return (data as List)
              .map((e) => deserialize<_iao5ak7z.CallNamed>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_iao5ak7z.CallNamed>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_iao5ak7z.CallNamed>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == Map<int, String?>) {
      return Map.fromEntries(
            (data as List).map(
              (e) => MapEntry(
                deserialize<int>(e['k']),
                deserialize<String?>(e['v']),
              ),
            ),
          )
          as T;
    }
    if (t == _is.getType<Map<int, String?>?>()) {
      return (data != null
              ? Map.fromEntries(
                  (data as List).map(
                    (e) => MapEntry(
                      deserialize<int>(e['k']),
                      deserialize<String?>(e['v']),
                    ),
                  ),
                )
              : null)
          as T;
    }
    if (t == List<_ir1itzfs.ServerChange>) {
      return (data as List)
              .map((e) => deserialize<_ir1itzfs.ServerChange>(e))
              .toList()
          as T;
    }
    if (t == List<_i6ydh8df.DraftImage>) {
      return (data as List)
              .map((e) => deserialize<_i6ydh8df.DraftImage>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_i6ydh8df.DraftImage>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_i6ydh8df.DraftImage>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_iwdp4nuo.HeldDequeue>) {
      return (data as List)
              .map((e) => deserialize<_iwdp4nuo.HeldDequeue>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_iwdp4nuo.HeldDequeue>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_iwdp4nuo.HeldDequeue>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == Map<String, DateTime>) {
      return (data as Map).map(
            (k, v) =>
                MapEntry(deserialize<String>(k), deserialize<DateTime>(v)),
          )
          as T;
    }
    if (t == _is.getType<Map<String, DateTime>?>()) {
      return (data != null
              ? (data as Map).map(
                  (k, v) => MapEntry(
                    deserialize<String>(k),
                    deserialize<DateTime>(v),
                  ),
                )
              : null)
          as T;
    }
    if (t == List<_iqgrgmcy.StagedMessage>) {
      return (data as List)
              .map((e) => deserialize<_iqgrgmcy.StagedMessage>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_iqgrgmcy.StagedMessage>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_iqgrgmcy.StagedMessage>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_i9o1x8ky.ChatItem>) {
      return (data as List)
              .map((e) => deserialize<_i9o1x8ky.ChatItem>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_i9o1x8ky.ChatItem>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_i9o1x8ky.ChatItem>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == _is.getType<List<_ivp3ei8d.ApprovalRequest>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_ivp3ei8d.ApprovalRequest>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_io99hmrj.ChatFoundItem>) {
      return (data as List)
              .map((e) => deserialize<_io99hmrj.ChatFoundItem>(e))
              .toList()
          as T;
    }
    if (t == List<_it7kkm31.ChatFoundMark>) {
      return (data as List)
              .map((e) => deserialize<_it7kkm31.ChatFoundMark>(e))
              .toList()
          as T;
    }
    if (t == List<_id8excqf.ChatListRow>) {
      return (data as List)
              .map((e) => deserialize<_id8excqf.ChatListRow>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_id8excqf.ChatListRow>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_id8excqf.ChatListRow>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_i4bf1f4d.AgentDescriptor>) {
      return (data as List)
              .map((e) => deserialize<_i4bf1f4d.AgentDescriptor>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_i4bf1f4d.AgentDescriptor>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_i4bf1f4d.AgentDescriptor>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_io54afi8.BackgroundRun>) {
      return (data as List)
              .map((e) => deserialize<_io54afi8.BackgroundRun>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_io54afi8.BackgroundRun>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_io54afi8.BackgroundRun>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_i6x84fa7.TeamMember>) {
      return (data as List)
              .map((e) => deserialize<_i6x84fa7.TeamMember>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_i6x84fa7.TeamMember>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_i6x84fa7.TeamMember>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_i2wdaqwy.AnsweredThread>) {
      return (data as List)
              .map((e) => deserialize<_i2wdaqwy.AnsweredThread>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_i2wdaqwy.AnsweredThread>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_i2wdaqwy.AnsweredThread>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_iobie2lg.ChatPull>) {
      return (data as List)
              .map((e) => deserialize<_iobie2lg.ChatPull>(e))
              .toList()
          as T;
    }
    if (t == List<_i8quhv57.ChatIssue>) {
      return (data as List)
              .map((e) => deserialize<_i8quhv57.ChatIssue>(e))
              .toList()
          as T;
    }
    if (t == Map<String, bool>) {
      return (data as Map).map(
            (k, v) => MapEntry(deserialize<String>(k), deserialize<bool>(v)),
          )
          as T;
    }
    if (t == List<_ihldb9t7.TranscriptMark>) {
      return (data as List)
              .map((e) => deserialize<_ihldb9t7.TranscriptMark>(e))
              .toList()
          as T;
    }
    if (t == List<_i3e20nyr.ChatSaid>) {
      return (data as List)
              .map((e) => deserialize<_i3e20nyr.ChatSaid>(e))
              .toList()
          as T;
    }
    if (t == List<_imlcyme6.PlaceDraft>) {
      return (data as List)
              .map((e) => deserialize<_imlcyme6.PlaceDraft>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_imlcyme6.PlaceDraft>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_imlcyme6.PlaceDraft>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_iir6lv4h.DecisionEntry>) {
      return (data as List)
              .map((e) => deserialize<_iir6lv4h.DecisionEntry>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_iir6lv4h.DecisionEntry>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_iir6lv4h.DecisionEntry>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_itjlei9x.GoalAction>) {
      return (data as List)
              .map((e) => deserialize<_itjlei9x.GoalAction>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_itjlei9x.GoalAction>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_itjlei9x.GoalAction>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_i2qdaurv.ChatDecision>) {
      return (data as List)
              .map((e) => deserialize<_i2qdaurv.ChatDecision>(e))
              .toList()
          as T;
    }
    if (t == List<_itdwluik.ChatPageState>) {
      return (data as List)
              .map((e) => deserialize<_itdwluik.ChatPageState>(e))
              .toList()
          as T;
    }
    if (t == List<_ia7fzy07.ChatModelPart>) {
      return (data as List)
              .map((e) => deserialize<_ia7fzy07.ChatModelPart>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_ia7fzy07.ChatModelPart>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_ia7fzy07.ChatModelPart>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_i57mmuz2.ChatThread>) {
      return (data as List)
              .map((e) => deserialize<_i57mmuz2.ChatThread>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_i57mmuz2.ChatThread>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_i57mmuz2.ChatThread>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_i9jqdasl.PageEntry>) {
      return (data as List)
              .map((e) => deserialize<_i9jqdasl.PageEntry>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_i9jqdasl.PageEntry>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_i9jqdasl.PageEntry>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_ifyec8zy.StateBlockView>) {
      return (data as List)
              .map((e) => deserialize<_ifyec8zy.StateBlockView>(e))
              .toList()
          as T;
    }
    if (t == List<_i87ijajv.StateUnit>) {
      return (data as List)
              .map((e) => deserialize<_i87ijajv.StateUnit>(e))
              .toList()
          as T;
    }
    if (t == List<_i3mw7z9o.StateLand>) {
      return (data as List)
              .map((e) => deserialize<_i3mw7z9o.StateLand>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_i3mw7z9o.StateLand>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_i3mw7z9o.StateLand>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_i33tzfai.SubagentAt>) {
      return (data as List)
              .map((e) => deserialize<_i33tzfai.SubagentAt>(e))
              .toList()
          as T;
    }
    if (t == List<_iwvx0u37.TitledOption>) {
      return (data as List)
              .map((e) => deserialize<_iwvx0u37.TitledOption>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_iwvx0u37.TitledOption>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_iwvx0u37.TitledOption>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_ismbzuvx.Decision>) {
      return (data as List)
              .map((e) => deserialize<_ismbzuvx.Decision>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_ismbzuvx.Decision>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_ismbzuvx.Decision>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_idadqy53.DecisionBlock>) {
      return (data as List)
              .map((e) => deserialize<_idadqy53.DecisionBlock>(e))
              .toList()
          as T;
    }
    if (t == List<_i0am9l1y.CaptureSize>) {
      return (data as List)
              .map((e) => deserialize<_i0am9l1y.CaptureSize>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_i0am9l1y.CaptureSize>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_i0am9l1y.CaptureSize>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_ixxvjhbd.DecisionCode>) {
      return (data as List)
              .map((e) => deserialize<_ixxvjhbd.DecisionCode>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_ixxvjhbd.DecisionCode>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_ixxvjhbd.DecisionCode>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_i2g96knl.DecisionCommit>) {
      return (data as List)
              .map((e) => deserialize<_i2g96knl.DecisionCommit>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_i2g96knl.DecisionCommit>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_i2g96knl.DecisionCommit>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_igzuigd5.ReviewToken>) {
      return (data as List)
              .map((e) => deserialize<_igzuigd5.ReviewToken>(e))
              .toList()
          as T;
    }
    if (t == List<_iz4mag5x.ReviewSymbol>) {
      return (data as List)
              .map((e) => deserialize<_iz4mag5x.ReviewSymbol>(e))
              .toList()
          as T;
    }
    if (t == List<_iv26w7fn.ReviewCodePart>) {
      return (data as List)
              .map((e) => deserialize<_iv26w7fn.ReviewCodePart>(e))
              .toList()
          as T;
    }
    if (t == List<_iimcudou.FilesNoteLines>) {
      return (data as List)
              .map((e) => deserialize<_iimcudou.FilesNoteLines>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_iimcudou.FilesNoteLines>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_iimcudou.FilesNoteLines>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_ip6ybbfe.FilesMatch>) {
      return (data as List)
              .map((e) => deserialize<_ip6ybbfe.FilesMatch>(e))
              .toList()
          as T;
    }
    if (t == List<_i281yib3.FilesEntry>) {
      return (data as List)
              .map((e) => deserialize<_i281yib3.FilesEntry>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_i281yib3.FilesEntry>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_i281yib3.FilesEntry>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_ixohv655.NamedPlace>) {
      return (data as List)
              .map((e) => deserialize<_ixohv655.NamedPlace>(e))
              .toList()
          as T;
    }
    if (t == List<_i7qm067u.Collaborator>) {
      return (data as List)
              .map((e) => deserialize<_i7qm067u.Collaborator>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_i7qm067u.Collaborator>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_i7qm067u.Collaborator>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_i4hil7kp.IssueComment>) {
      return (data as List)
              .map((e) => deserialize<_i4hil7kp.IssueComment>(e))
              .toList()
          as T;
    }
    if (t == List<_izwj60ty.IssueAgent>) {
      return (data as List)
              .map((e) => deserialize<_izwj60ty.IssueAgent>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_izwj60ty.IssueAgent>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_izwj60ty.IssueAgent>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_i00ixar5.IssueRow>) {
      return (data as List)
              .map((e) => deserialize<_i00ixar5.IssueRow>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_i00ixar5.IssueRow>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_i00ixar5.IssueRow>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_i8w51v2d.IssueFound>) {
      return (data as List)
              .map((e) => deserialize<_i8w51v2d.IssueFound>(e))
              .toList()
          as T;
    }
    if (t == List<_inr2scs9.PullRequestIssue>) {
      return (data as List)
              .map((e) => deserialize<_inr2scs9.PullRequestIssue>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_inr2scs9.PullRequestIssue>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_inr2scs9.PullRequestIssue>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_igofs35x.PullRequestRow>) {
      return (data as List)
              .map((e) => deserialize<_igofs35x.PullRequestRow>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_igofs35x.PullRequestRow>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_igofs35x.PullRequestRow>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_ig5p5mgy.PullRequestAct>) {
      return (data as List)
              .map((e) => deserialize<_ig5p5mgy.PullRequestAct>(e))
              .toList()
          as T;
    }
    if (t == List<_i8691j3s.PullRequestReviewer>) {
      return (data as List)
              .map((e) => deserialize<_i8691j3s.PullRequestReviewer>(e))
              .toList()
          as T;
    }
    if (t == List<_i0buhxpv.UnpostedRow>) {
      return (data as List)
              .map((e) => deserialize<_i0buhxpv.UnpostedRow>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_i0buhxpv.UnpostedRow>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_i0buhxpv.UnpostedRow>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_i8oxjd3o.UsageWindow>) {
      return (data as List)
              .map((e) => deserialize<_i8oxjd3o.UsageWindow>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_i8oxjd3o.UsageWindow>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_i8oxjd3o.UsageWindow>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_i6czu3bj.ProjectDisk>) {
      return (data as List)
              .map((e) => deserialize<_i6czu3bj.ProjectDisk>(e))
              .toList()
          as T;
    }
    if (t == List<_inj1xnrb.ProviderReading>) {
      return (data as List)
              .map((e) => deserialize<_inj1xnrb.ProviderReading>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_inj1xnrb.ProviderReading>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_inj1xnrb.ProviderReading>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_i2lzizib.MachineGap>) {
      return (data as List)
              .map((e) => deserialize<_i2lzizib.MachineGap>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_i2lzizib.MachineGap>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_i2lzizib.MachineGap>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_izkpm8ig.AgentKind>) {
      return (data as List)
              .map((e) => deserialize<_izkpm8ig.AgentKind>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_izkpm8ig.AgentKind>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_izkpm8ig.AgentKind>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_igo6q28x.AgentSignIn>) {
      return (data as List)
              .map((e) => deserialize<_igo6q28x.AgentSignIn>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_igo6q28x.AgentSignIn>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_igo6q28x.AgentSignIn>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_i1urz4px.AgentSignInWay>) {
      return (data as List)
              .map((e) => deserialize<_i1urz4px.AgentSignInWay>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_i1urz4px.AgentSignInWay>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_i1urz4px.AgentSignInWay>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_ittzhzmj.MachineHolder>) {
      return (data as List)
              .map((e) => deserialize<_ittzhzmj.MachineHolder>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_ittzhzmj.MachineHolder>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_ittzhzmj.MachineHolder>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_injglmo5.MachinePart>) {
      return (data as List)
              .map((e) => deserialize<_injglmo5.MachinePart>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_injglmo5.MachinePart>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_injglmo5.MachinePart>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_ihkb8kzr.DiskPart>) {
      return (data as List)
              .map((e) => deserialize<_ihkb8kzr.DiskPart>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_ihkb8kzr.DiskPart>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_ihkb8kzr.DiskPart>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_izod2o0p.WorktreeDisk>) {
      return (data as List)
              .map((e) => deserialize<_izod2o0p.WorktreeDisk>(e))
              .toList()
          as T;
    }
    if (t == List<_i1pfxwxd.AgentSessions>) {
      return (data as List)
              .map((e) => deserialize<_i1pfxwxd.AgentSessions>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_i1pfxwxd.AgentSessions>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_i1pfxwxd.AgentSessions>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_i1vr4tis.ProviderSubscription>) {
      return (data as List)
              .map((e) => deserialize<_i1vr4tis.ProviderSubscription>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_i1vr4tis.ProviderSubscription>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_i1vr4tis.ProviderSubscription>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_i5h3fpey.MarkdownChange>) {
      return (data as List)
              .map((e) => deserialize<_i5h3fpey.MarkdownChange>(e))
              .toList()
          as T;
    }
    if (t == List<_ilvl13mb.DraftGiven>) {
      return (data as List)
              .map((e) => deserialize<_ilvl13mb.DraftGiven>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_ilvl13mb.DraftGiven>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_ilvl13mb.DraftGiven>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == _is.getType<List<_i5h3fpey.MarkdownChange>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_i5h3fpey.MarkdownChange>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_ig0e5iww.Page>) {
      return (data as List).map((e) => deserialize<_ig0e5iww.Page>(e)).toList()
          as T;
    }
    if (t == _is.getType<List<_ig0e5iww.Page>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_ig0e5iww.Page>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_ie08vow4.PairedPhone>) {
      return (data as List)
              .map((e) => deserialize<_ie08vow4.PairedPhone>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_ie08vow4.PairedPhone>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_ie08vow4.PairedPhone>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_i8luflfn.ArtifactLink>) {
      return (data as List)
              .map((e) => deserialize<_i8luflfn.ArtifactLink>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_i8luflfn.ArtifactLink>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_i8luflfn.ArtifactLink>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == _is.getType<List<_itdwluik.ChatPageState>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_itdwluik.ChatPageState>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == _is.getType<List<_i2qdaurv.ChatDecision>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_i2qdaurv.ChatDecision>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_i9095ikn.ProjectView>) {
      return (data as List)
              .map((e) => deserialize<_i9095ikn.ProjectView>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_i9095ikn.ProjectView>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_i9095ikn.ProjectView>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_i4a9wbs7.ReviewBlameCommit>) {
      return (data as List)
              .map((e) => deserialize<_i4a9wbs7.ReviewBlameCommit>(e))
              .toList()
          as T;
    }
    if (t == List<_ijdh77j4.ReviewLanded>) {
      return (data as List)
              .map((e) => deserialize<_ijdh77j4.ReviewLanded>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_ijdh77j4.ReviewLanded>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_ijdh77j4.ReviewLanded>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_inq9r5xv.ReviewLine>) {
      return (data as List)
              .map((e) => deserialize<_inq9r5xv.ReviewLine>(e))
              .toList()
          as T;
    }
    if (t == List<_iedpuvyy.ReviewChangeWriters>) {
      return (data as List)
              .map((e) => deserialize<_iedpuvyy.ReviewChangeWriters>(e))
              .toList()
          as T;
    }
    if (t == List<String?>) {
      return (data as List).map((e) => deserialize<String?>(e)).toList() as T;
    }
    if (t == List<_ilnq2her.ReviewChange>) {
      return (data as List)
              .map((e) => deserialize<_ilnq2her.ReviewChange>(e))
              .toList()
          as T;
    }
    if (t == List<_iariqmrx.ReviewCheckStep>) {
      return (data as List)
              .map((e) => deserialize<_iariqmrx.ReviewCheckStep>(e))
              .toList()
          as T;
    }
    if (t == List<_igb5iie5.ReviewCheckLine>) {
      return (data as List)
              .map((e) => deserialize<_igb5iie5.ReviewCheckLine>(e))
              .toList()
          as T;
    }
    if (t == List<_irpl5g74.ReviewChecksRow>) {
      return (data as List)
              .map((e) => deserialize<_irpl5g74.ReviewChecksRow>(e))
              .toList()
          as T;
    }
    if (t == Map<String, String>) {
      return (data as Map).map(
            (k, v) => MapEntry(deserialize<String>(k), deserialize<String>(v)),
          )
          as T;
    }
    if (t == _is.getType<List<_iz4mag5x.ReviewSymbol>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_iz4mag5x.ReviewSymbol>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == _is.getType<List<_iv26w7fn.ReviewCodePart>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_iv26w7fn.ReviewCodePart>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == _is.getType<Map<String, String>?>()) {
      return (data != null
              ? (data as Map).map(
                  (k, v) =>
                      MapEntry(deserialize<String>(k), deserialize<String>(v)),
                )
              : null)
          as T;
    }
    if (t == List<_idwnjs5l.ReviewFile>) {
      return (data as List)
              .map((e) => deserialize<_idwnjs5l.ReviewFile>(e))
              .toList()
          as T;
    }
    if (t == List<_ikcajcoq.ReviewTalk>) {
      return (data as List)
              .map((e) => deserialize<_ikcajcoq.ReviewTalk>(e))
              .toList()
          as T;
    }
    if (t == List<_i9ndl5do.ReviewGitHubThread>) {
      return (data as List)
              .map((e) => deserialize<_i9ndl5do.ReviewGitHubThread>(e))
              .toList()
          as T;
    }
    if (t == List<_iodztgep.ReviewGitHubComment>) {
      return (data as List)
              .map((e) => deserialize<_iodztgep.ReviewGitHubComment>(e))
              .toList()
          as T;
    }
    if (t == List<_ip563wxo.ReviewPostComment>) {
      return (data as List)
              .map((e) => deserialize<_ip563wxo.ReviewPostComment>(e))
              .toList()
          as T;
    }
    if (t == List<_iitm34dz.ReviewPostReply>) {
      return (data as List)
              .map((e) => deserialize<_iitm34dz.ReviewPostReply>(e))
              .toList()
          as T;
    }
    if (t == List<_i1gvg0tt.ReviewCommit>) {
      return (data as List)
              .map((e) => deserialize<_i1gvg0tt.ReviewCommit>(e))
              .toList()
          as T;
    }
    if (t == List<_ib4pe2cb.ReviewSeen>) {
      return (data as List)
              .map((e) => deserialize<_ib4pe2cb.ReviewSeen>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_ib4pe2cb.ReviewSeen>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_ib4pe2cb.ReviewSeen>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_ihqrywpl.ReviewRow>) {
      return (data as List)
              .map((e) => deserialize<_ihqrywpl.ReviewRow>(e))
              .toList()
          as T;
    }
    if (t == List<_i2g2h1sv.ReviewNoteLines>) {
      return (data as List)
              .map((e) => deserialize<_i2g2h1sv.ReviewNoteLines>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_i2g2h1sv.ReviewNoteLines>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_i2g2h1sv.ReviewNoteLines>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == _is.getType<List<_i4a9wbs7.ReviewBlameCommit>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_i4a9wbs7.ReviewBlameCommit>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_isxffccd.ReviewTestWord>) {
      return (data as List)
              .map((e) => deserialize<_isxffccd.ReviewTestWord>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_isxffccd.ReviewTestWord>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_isxffccd.ReviewTestWord>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_ihod9vqr.ReviewTestCall>) {
      return (data as List)
              .map((e) => deserialize<_ihod9vqr.ReviewTestCall>(e))
              .toList()
          as T;
    }
    if (t == List<_iunv6nh4.ReviewTestFile>) {
      return (data as List)
              .map((e) => deserialize<_iunv6nh4.ReviewTestFile>(e))
              .toList()
          as T;
    }
    if (t == List<_isdmqnj1.ReviewFolderView>) {
      return (data as List)
              .map((e) => deserialize<_isdmqnj1.ReviewFolderView>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_isdmqnj1.ReviewFolderView>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_isdmqnj1.ReviewFolderView>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_if1pg745.ReviewUnitView>) {
      return (data as List)
              .map((e) => deserialize<_if1pg745.ReviewUnitView>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_if1pg745.ReviewUnitView>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_if1pg745.ReviewUnitView>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_ip6qijdd.ReviewPushView>) {
      return (data as List)
              .map((e) => deserialize<_ip6qijdd.ReviewPushView>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_ip6qijdd.ReviewPushView>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_ip6qijdd.ReviewPushView>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_idrp07bl.WorkRow>) {
      return (data as List)
              .map((e) => deserialize<_idrp07bl.WorkRow>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_idrp07bl.WorkRow>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_idrp07bl.WorkRow>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_i0cgvr4e.WorkFolder>) {
      return (data as List)
              .map((e) => deserialize<_i0cgvr4e.WorkFolder>(e))
              .toList()
          as T;
    }
    if (t == List<_ihuhsxmx.WorkUnit>) {
      return (data as List)
              .map((e) => deserialize<_ihuhsxmx.WorkUnit>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_ihuhsxmx.WorkUnit>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_ihuhsxmx.WorkUnit>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_ie4w1wxq.TeamTemplateAgent>) {
      return (data as List)
              .map((e) => deserialize<_ie4w1wxq.TeamTemplateAgent>(e))
              .toList()
          as T;
    }
    if (t == List<_i30gpul7.Routine>) {
      return (data as List)
              .map((e) => deserialize<_i30gpul7.Routine>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_i30gpul7.Routine>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_i30gpul7.Routine>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_ikcg568c.StateMember>) {
      return (data as List)
              .map((e) => deserialize<_ikcg568c.StateMember>(e))
              .toList()
          as T;
    }
    if (t == List<_ia1gwqkw.StateLine>) {
      return (data as List)
              .map((e) => deserialize<_ia1gwqkw.StateLine>(e))
              .toList()
          as T;
    }
    if (t == List<_idev2tsj.StateEntry>) {
      return (data as List)
              .map((e) => deserialize<_idev2tsj.StateEntry>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_ifyec8zy.StateBlockView>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_ifyec8zy.StateBlockView>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == _is.getType<List<_i87ijajv.StateUnit>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_i87ijajv.StateUnit>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_ih6sh00x.StateLandUnit>) {
      return (data as List)
              .map((e) => deserialize<_ih6sh00x.StateLandUnit>(e))
              .toList()
          as T;
    }
    if (t == List<_ilhkkugp.UnitStep>) {
      return (data as List)
              .map((e) => deserialize<_ilhkkugp.UnitStep>(e))
              .toList()
          as T;
    }
    if (t == List<_ifonk1qt.ChatTerminal>) {
      return (data as List)
              .map((e) => deserialize<_ifonk1qt.ChatTerminal>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_ifonk1qt.ChatTerminal>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_ifonk1qt.ChatTerminal>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_i2iyzbpy.ChatLink>) {
      return (data as List)
              .map((e) => deserialize<_i2iyzbpy.ChatLink>(e))
              .toList()
          as T;
    }
    if (t == List<_i39r3be9.MapStretch>) {
      return (data as List)
              .map((e) => deserialize<_i39r3be9.MapStretch>(e))
              .toList()
          as T;
    }
    if (t == List<_i5wtag5m.MapDay>) {
      return (data as List)
              .map((e) => deserialize<_i5wtag5m.MapDay>(e))
              .toList()
          as T;
    }
    if (t == List<_ilp7x3uj.TranscriptPart>) {
      return (data as List)
              .map((e) => deserialize<_ilp7x3uj.TranscriptPart>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_ilp7x3uj.TranscriptPart>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_ilp7x3uj.TranscriptPart>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_imas31zy.ScannedCommand>) {
      return (data as List)
              .map((e) => deserialize<_imas31zy.ScannedCommand>(e))
              .toList()
          as T;
    }
    if (t == List<_i47bjhfp.ScannedWake>) {
      return (data as List)
              .map((e) => deserialize<_i47bjhfp.ScannedWake>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_i47bjhfp.ScannedWake>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_i47bjhfp.ScannedWake>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_iv1p218m.ScannedSkill>) {
      return (data as List)
              .map((e) => deserialize<_iv1p218m.ScannedSkill>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_iv1p218m.ScannedSkill>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_iv1p218m.ScannedSkill>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == Map<String, _ix3g5ccn.ScannedScript>) {
      return (data as Map).map(
            (k, v) => MapEntry(
              deserialize<String>(k),
              deserialize<_ix3g5ccn.ScannedScript>(v),
            ),
          )
          as T;
    }
    if (t == _is.getType<Map<String, _ix3g5ccn.ScannedScript>?>()) {
      return (data != null
              ? (data as Map).map(
                  (k, v) => MapEntry(
                    deserialize<String>(k),
                    deserialize<_ix3g5ccn.ScannedScript>(v),
                  ),
                )
              : null)
          as T;
    }
    if (t == Map<String, int>) {
      return (data as Map).map(
            (k, v) => MapEntry(deserialize<String>(k), deserialize<int>(v)),
          )
          as T;
    }
    if (t == _is.getType<Map<String, int>?>()) {
      return (data != null
              ? (data as Map).map(
                  (k, v) =>
                      MapEntry(deserialize<String>(k), deserialize<int>(v)),
                )
              : null)
          as T;
    }
    if (t == Map<String, _izp3iumo.ScannedCall>) {
      return (data as Map).map(
            (k, v) => MapEntry(
              deserialize<String>(k),
              deserialize<_izp3iumo.ScannedCall>(v),
            ),
          )
          as T;
    }
    if (t == _is.getType<Map<String, _izp3iumo.ScannedCall>?>()) {
      return (data != null
              ? (data as Map).map(
                  (k, v) => MapEntry(
                    deserialize<String>(k),
                    deserialize<_izp3iumo.ScannedCall>(v),
                  ),
                )
              : null)
          as T;
    }
    if (t == List<_iccn6c22.ScannedRun>) {
      return (data as List)
              .map((e) => deserialize<_iccn6c22.ScannedRun>(e))
              .toList()
          as T;
    }
    if (t == List<_imflvbqj.LandPart>) {
      return (data as List)
              .map((e) => deserialize<_imflvbqj.LandPart>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_imflvbqj.LandPart>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_imflvbqj.LandPart>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_igor8ojn.LandEntry>) {
      return (data as List)
              .map((e) => deserialize<_igor8ojn.LandEntry>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_igor8ojn.LandEntry>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_igor8ojn.LandEntry>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_ie1tql5m.LandFlake>) {
      return (data as List)
              .map((e) => deserialize<_ie1tql5m.LandFlake>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_ie1tql5m.LandFlake>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_ie1tql5m.LandFlake>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_is60tpj7.AgentDescriptor>) {
      return (data as List)
              .map((e) => deserialize<_is60tpj7.AgentDescriptor>(e))
              .toList()
          as T;
    }
    if (t == List<_ibh8wwow.PulledMessage>) {
      return (data as List)
              .map((e) => deserialize<_ibh8wwow.PulledMessage>(e))
              .toList()
          as T;
    }
    if (t == List<int>) {
      return (data as List).map((e) => deserialize<int>(e)).toList() as T;
    }
    if (t == List<_ic7lec9i.AgentModels>) {
      return (data as List)
              .map((e) => deserialize<_ic7lec9i.AgentModels>(e))
              .toList()
          as T;
    }
    if (t == List<_iq5rt0mt.ChatImage>) {
      return (data as List)
              .map((e) => deserialize<_iq5rt0mt.ChatImage>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_iq5rt0mt.ChatImage>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_iq5rt0mt.ChatImage>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_ihhibz0x.MessageChip>) {
      return (data as List)
              .map((e) => deserialize<_ihhibz0x.MessageChip>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_ihhibz0x.MessageChip>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_ihhibz0x.MessageChip>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_it5512g9.ScrollStretch>) {
      return (data as List)
              .map((e) => deserialize<_it5512g9.ScrollStretch>(e))
              .toList()
          as T;
    }
    if (t == List<_iqihcwyl.DraftImage>) {
      return (data as List)
              .map((e) => deserialize<_iqihcwyl.DraftImage>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_iqihcwyl.DraftImage>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_iqihcwyl.DraftImage>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_iodsdy6r.HeldChat>) {
      return (data as List)
              .map((e) => deserialize<_iodsdy6r.HeldChat>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_iodsdy6r.HeldChat>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_iodsdy6r.HeldChat>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<String>) {
      return (data as List).map((e) => deserialize<String>(e)).toList() as T;
    }
    if (t == List<_i5ci4m4n.DecisionMatch>) {
      return (data as List)
              .map((e) => deserialize<_i5ci4m4n.DecisionMatch>(e))
              .toList()
          as T;
    }
    if (t == List<_ibbbyx05.FilesWorktree>) {
      return (data as List)
              .map((e) => deserialize<_ibbbyx05.FilesWorktree>(e))
              .toList()
          as T;
    }
    if (t == List<_i56rni1b.FilesEntry>) {
      return (data as List)
              .map((e) => deserialize<_i56rni1b.FilesEntry>(e))
              .toList()
          as T;
    }
    if (t == List<_inetmwt8.ReviewSymbolPlace>) {
      return (data as List)
              .map((e) => deserialize<_inetmwt8.ReviewSymbolPlace>(e))
              .toList()
          as T;
    }
    if (t == List<_ii08vbso.ReviewPlace>) {
      return (data as List)
              .map((e) => deserialize<_ii08vbso.ReviewPlace>(e))
              .toList()
          as T;
    }
    if (t == List<_if52gtsk.NamedFile>) {
      return (data as List)
              .map((e) => deserialize<_if52gtsk.NamedFile>(e))
              .toList()
          as T;
    }
    if (t == List<_i48h6zuz.NamedText>) {
      return (data as List)
              .map((e) => deserialize<_i48h6zuz.NamedText>(e))
              .toList()
          as T;
    }
    if (t == List<_i5yo7ogr.MarkdownChange>) {
      return (data as List)
              .map((e) => deserialize<_i5yo7ogr.MarkdownChange>(e))
              .toList()
          as T;
    }
    if (t == List<_it08che0.IssueFound>) {
      return (data as List)
              .map((e) => deserialize<_it08che0.IssueFound>(e))
              .toList()
          as T;
    }
    if (t == List<_ix9n3bvk.PullRequestPerson>) {
      return (data as List)
              .map((e) => deserialize<_ix9n3bvk.PullRequestPerson>(e))
              .toList()
          as T;
    }
    if (t == List<_i0g739lz.NoteView>) {
      return (data as List)
              .map((e) => deserialize<_i0g739lz.NoteView>(e))
              .toList()
          as T;
    }
    if (t == List<_ivib2mdu.NotePlace>) {
      return (data as List)
              .map((e) => deserialize<_ivib2mdu.NotePlace>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_ivib2mdu.NotePlace>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_ivib2mdu.NotePlace>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_i5opgst2.ProjectView>) {
      return (data as List)
              .map((e) => deserialize<_i5opgst2.ProjectView>(e))
              .toList()
          as T;
    }
    if (t == List<_iy62xirw.RepositoryPulls>) {
      return (data as List)
              .map((e) => deserialize<_iy62xirw.RepositoryPulls>(e))
              .toList()
          as T;
    }
    if (t == List<_ig2k17o8.ProjectFolder>) {
      return (data as List)
              .map((e) => deserialize<_ig2k17o8.ProjectFolder>(e))
              .toList()
          as T;
    }
    if (t == List<String?>) {
      return (data as List).map((e) => deserialize<String?>(e)).toList() as T;
    }
    if (t == Map<String, String>) {
      return (data as Map).map(
            (k, v) => MapEntry(deserialize<String>(k), deserialize<String>(v)),
          )
          as T;
    }
    if (t == _is.getType<Map<String, String>?>()) {
      return (data != null
              ? (data as Map).map(
                  (k, v) =>
                      MapEntry(deserialize<String>(k), deserialize<String>(v)),
                )
              : null)
          as T;
    }
    if (t == List<_i10q24wr.ReviewFoundSymbol>) {
      return (data as List)
              .map((e) => deserialize<_i10q24wr.ReviewFoundSymbol>(e))
              .toList()
          as T;
    }
    if (t == List<_ivci8ckf.ReviewCommitChanges>) {
      return (data as List)
              .map((e) => deserialize<_ivci8ckf.ReviewCommitChanges>(e))
              .toList()
          as T;
    }
    if (t == List<_ibmyhy2k.ReviewText>) {
      return (data as List)
              .map((e) => deserialize<_ibmyhy2k.ReviewText>(e))
              .toList()
          as T;
    }
    if (t == List<_inchexlm.AgentRole>) {
      return (data as List)
              .map((e) => deserialize<_inchexlm.AgentRole>(e))
              .toList()
          as T;
    }
    if (t == List<_izi3j5yl.TeamTemplate>) {
      return (data as List)
              .map((e) => deserialize<_izi3j5yl.TeamTemplate>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<String>?>()) {
      return (data != null
              ? (data as List).map((e) => deserialize<String>(e)).toList()
              : null)
          as T;
    }
    if (t == List<_ijv1o7nt.StateUnit>) {
      return (data as List)
              .map((e) => deserialize<_ijv1o7nt.StateUnit>(e))
              .toList()
          as T;
    }
    if (t == List<_iraysovv.TeamMemberView>) {
      return (data as List)
              .map((e) => deserialize<_iraysovv.TeamMemberView>(e))
              .toList()
          as T;
    }
    if (t == _imtqc230.MachinePlan) {
      return _imtqc230.MachinePlan.fromJson(data) as T;
    }
    if (t == _imtqc230.MachinePlanName) {
      return _imtqc230.MachinePlanName.fromJson(data) as T;
    }
    if (t == _imtqc230.MachinePlanCycle) {
      return _imtqc230.MachinePlanCycle.fromJson(data) as T;
    }
    if (t == _imtqc230.SiteLinkPage) {
      return _imtqc230.SiteLinkPage.fromJson(data) as T;
    }
    if (t == _is.getType<_imtqc230.MachinePlan?>()) {
      return (data != null ? _imtqc230.MachinePlan.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_imtqc230.MachinePlanName?>()) {
      return (data != null ? _imtqc230.MachinePlanName.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_imtqc230.MachinePlanCycle?>()) {
      return (data != null ? _imtqc230.MachinePlanCycle.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_imtqc230.SiteLinkPage?>()) {
      return (data != null ? _imtqc230.SiteLinkPage.fromJson(data) : null) as T;
    }
    final modules = deserializationMetadata.modulesForDeserialization(
      t,
      className: rawDataClassName,
    );
    for (final module in modules) {
      try {
        return module.deserialize<T>(data, t);
      } on _is.DeserializationTypeNotFoundException catch (_) {}
    }

    return super.deserialize<T>(data, t);
  }

  static String? getClassNameForType(Type type) {
    return switch (type) {
      _imtqc230.MachinePlan => 'MachinePlan',
      _imtqc230.MachinePlanName => 'MachinePlanName',
      _imtqc230.MachinePlanCycle => 'MachinePlanCycle',
      _imtqc230.SiteLinkPage => 'SiteLinkPage',
      _irb0gbfv.RuddrAccount => 'RuddrAccount',
      _id8disx5.RuddrAccountStage => 'RuddrAccountStage',
      _i7trc162.RuddrPrice => 'RuddrPrice',
      _ifg6cgrg.AgentCan => 'AgentCan',
      _i4bf1f4d.AgentDescriptor => 'AgentDescriptor',
      _itog65rr.AgentErrorKind => 'AgentErrorKind',
      _i5njomxk.AgentException => 'AgentException',
      _izkpm8ig.AgentKind => 'AgentKind',
      _ijrovelc.AgentLog => 'AgentLog',
      _ii2fywgk.AgentModels => 'AgentModels',
      _iy8n6kxv.AgentSession => 'AgentSession',
      _iny3obup.AgentShortcut => 'AgentShortcut',
      _iqpmy2uf.AgentState => 'AgentState',
      _i78drb9x.AgentStatusView => 'AgentStatusView',
      _iezswjo8.AgentStop => 'AgentStop',
      _i7toboks.AgentView => 'AgentView',
      _ivp3ei8d.ApprovalRequest => 'ApprovalRequest',
      _ixn6xgka.BringInOutcome => 'BringInOutcome',
      _i1cj2i24.BringInResult => 'BringInResult',
      _iperzs8b.BringInStart => 'BringInStart',
      _it0ouhcs.ChatColumnsBefore => 'ChatColumnsBefore',
      _iuz2xkt3.ChatFresh => 'ChatFresh',
      _icduexa0.ChatHandover => 'ChatHandover',
      _i77r6q13.ChatLostConnection => 'ChatLostConnection',
      _iz0ttvim.ChatPause => 'ChatPause',
      _iz6dwt1j.ChatPick => 'ChatPick',
      _io1ypd1q.ChatShortcuts => 'ChatShortcuts',
      _ib3gbhvt.ChatStop => 'ChatStop',
      _iid90cel.ChatSwitch => 'ChatSwitch',
      _if6fjrzg.ComingIn => 'ComingIn',
      _i05vqdbu.FleetEvent => 'FleetEvent',
      _ibwbjfb4.FleetEventKind => 'FleetEventKind',
      _iz8imw26.FoundAgent => 'FoundAgent',
      _ie1wktu8.FoundEvent => 'FoundEvent',
      _i64l1ltz.FoundEventKind => 'FoundEventKind',
      _if64mspp.FoundPlace => 'FoundPlace',
      _iy34ghes.FoundRepository => 'FoundRepository',
      _i3bp1x15.FoundVia => 'FoundVia',
      _iwdp4nuo.HeldDequeue => 'HeldDequeue',
      _izmubjjy.HeldMessage => 'HeldMessage',
      _iphg2u0l.HeldState => 'HeldState',
      _i6r409nh.LaunchRequest => 'LaunchRequest',
      _ieu4puon.ListedAgentModel => 'ListedAgentModel',
      _iiw4xunc.MessageChip => 'MessageChip',
      _iq186e3t.MessageChipKind => 'MessageChipKind',
      _i97kj96s.NextAgent => 'NextAgent',
      _ig6ufwoh.PulledMessage => 'PulledMessage',
      _ivy343fl.PulledMessages => 'PulledMessages',
      _i57yxfei.RunsOn => 'RunsOn',
      _iwyenrhc.SendFate => 'SendFate',
      _i1on0z1k.SendFateKind => 'SendFateKind',
      _i74gh3uf.SentMessage => 'SentMessage',
      _igpz21nt.SessionDefault => 'SessionDefault',
      _id82vc12.SessionState => 'SessionState',
      _imtaw5iu.ShortcutKind => 'ShortcutKind',
      _iwv41k9o.ShortcutSource => 'ShortcutSource',
      _ib99fkpd.ShortcutsEvent => 'ShortcutsEvent',
      _iqeuq346.ShortcutsEventKind => 'ShortcutsEventKind',
      _i4ot0f9d.TakenCall => 'TakenCall',
      _isqvmmse.TerminalEvent => 'TerminalEvent',
      _ita8ab23.TerminalEventKind => 'TerminalEventKind',
      _i1klqora.TerminalView => 'TerminalView',
      _i8fkuv63.TerminalViewKind => 'TerminalViewKind',
      _iwng0ffk.VersionMove => 'VersionMove',
      _ie44jpe2.ApprovalAnswer => 'ApprovalAnswer',
      _ip0cqfke.ApprovalEnd => 'ApprovalEnd',
      _i3i9x6ws.ApprovalKind => 'ApprovalKind',
      _i8sno6ia.ApprovalLine => 'ApprovalLine',
      _idbe0abd.ApprovalOutcome => 'ApprovalOutcome',
      _i6b87oad.AppPlace => 'AppPlace',
      _ik0dxo2n.Call => 'Call',
      _inflqq9d.CallEvent => 'CallEvent',
      _ijwqrzzu.CallEventKind => 'CallEventKind',
      _iao5ak7z.CallNamed => 'CallNamed',
      _iskhtoa7.CallShow => 'CallShow',
      _iltlxgot.CallSince => 'CallSince',
      _ihlx01hx.CallType => 'CallType',
      _ir29q5nd.CallView => 'CallView',
      _iecu561z.Device => 'Device',
      _ibbp572x.DevicePlatform => 'DevicePlatform',
      _ir1itzfs.ServerChange => 'ServerChange',
      _i8u3euam.ServerChanges => 'ServerChanges',
      _io54afi8.BackgroundRun => 'BackgroundRun',
      _i8ztw3dw.BackgroundRunKind => 'BackgroundRunKind',
      _ij2ub1xr.BoxDraft => 'BoxDraft',
      _i7rtsbcx.CallRun => 'CallRun',
      _i9taiusw.Chat => 'Chat',
      _iuegxogr.ChatDraft => 'ChatDraft',
      _ixhji1eo.ChatEvent => 'ChatEvent',
      _ieicy4bv.ChatEventKind => 'ChatEventKind',
      _ipenmzk2.ChatFound => 'ChatFound',
      _io99hmrj.ChatFoundItem => 'ChatFoundItem',
      _iaxqba9r.ChatFoundKind => 'ChatFoundKind',
      _it7kkm31.ChatFoundMark => 'ChatFoundMark',
      _i1ptz1t8.ChatImage => 'ChatImage',
      _i8quhv57.ChatIssue => 'ChatIssue',
      _i7aowtra.ChatListEvent => 'ChatListEvent',
      _isty8tfh.ChatListEventKind => 'ChatListEventKind',
      _id8excqf.ChatListRow => 'ChatListRow',
      _ix5id5zz.ChatOn => 'ChatOn',
      _icq36fic.ChatOnKept => 'ChatOnKept',
      _iobie2lg.ChatPull => 'ChatPull',
      _i3s4ensb.ChatRowRead => 'ChatRowRead',
      _i3e20nyr.ChatSaid => 'ChatSaid',
      _iwcvrgwu.ChatStep => 'ChatStep',
      _ituiopa6.ChatStepKind => 'ChatStepKind',
      _iw0jtppu.ChatUnit => 'ChatUnit',
      _ifxh7pdw.ChatsFound => 'ChatsFound',
      _ibibs95h.CommandPrinted => 'CommandPrinted',
      _iyntk669.Compaction => 'Compaction',
      _i6ydh8df.DraftImage => 'DraftImage',
      _iab5fkgq.DraftPlace => 'DraftPlace',
      _i9fj9wtv.DraftPlaceKind => 'DraftPlaceKind',
      _ismtyfze.DraftWrite => 'DraftWrite',
      _iu3d8b2d.DraftsEvent => 'DraftsEvent',
      _ifae4h55.DraftsEventKind => 'DraftsEventKind',
      _iqz4l3vb.Interruption => 'Interruption',
      _i5jtqp51.InterruptionCause => 'InterruptionCause',
      _ilux1cnk.LimitWait => 'LimitWait',
      _iff9ewbf.MetGoal => 'MetGoal',
      _i2qdaurv.ChatDecision => 'ChatDecision',
      _i9c939uf.ChatDecisionMove => 'ChatDecisionMove',
      _i6is0m13.ChatGoal => 'ChatGoal',
      _i9casiav.ChatGoalState => 'ChatGoalState',
      _imhwqpuy.ChatHistory => 'ChatHistory',
      _ivzap185.ChatLoop => 'ChatLoop',
      _iea9m5pi.ChatModel => 'ChatModel',
      _iha5vow1.ChatModelEvent => 'ChatModelEvent',
      _i1ryuxsg.ChatModelEventKind => 'ChatModelEventKind',
      _ia7fzy07.ChatModelPart => 'ChatModelPart',
      _iqgmjyex.ChatPageMove => 'ChatPageMove',
      _itdwluik.ChatPageState => 'ChatPageState',
      _i2ohblrl.ChatReview => 'ChatReview',
      _its2m41i.ChatState => 'ChatState',
      _i8xqkqti.ChatTurn => 'ChatTurn',
      _iaxv24bf.ChatView => 'ChatView',
      _itjlei9x.GoalAction => 'GoalAction',
      _indnx6qs.HeldChat => 'HeldChat',
      _ihhfu33b.NewChatDraft => 'NewChatDraft',
      _i4jwxyjx.PauseAllChoice => 'PauseAllChoice',
      _i3ex02kt.PauseAllTold => 'PauseAllTold',
      _i1pnxl6t.PickPhase => 'PickPhase',
      _ig0cowym.PictureUp => 'PictureUp',
      _imlcyme6.PlaceDraft => 'PlaceDraft',
      _ip2hzpxc.RunEnd => 'RunEnd',
      _is067kxn.RunEnding => 'RunEnding',
      _ix11dsu8.RunRecord => 'RunRecord',
      _iqgrgmcy.StagedMessage => 'StagedMessage',
      _i33tzfai.SubagentAt => 'SubagentAt',
      _ilj8u1ii.SubagentEvent => 'SubagentEvent',
      _ivdw3prz.SubagentRun => 'SubagentRun',
      _i9qy1uxo.SubagentsNow => 'SubagentsNow',
      _igyhimbz.TakenRole => 'TakenRole',
      _ihldb9t7.TranscriptMark => 'TranscriptMark',
      _i2wdaqwy.AnsweredThread => 'AnsweredThread',
      _ifofaywz.AnsweredThreadKind => 'AnsweredThreadKind',
      _i0am9l1y.CaptureSize => 'CaptureSize',
      _ijr8bnqw.CheckAnswer => 'CheckAnswer',
      _ismbzuvx.Decision => 'Decision',
      _idadqy53.DecisionBlock => 'DecisionBlock',
      _ixxvjhbd.DecisionCode => 'DecisionCode',
      _i2g96knl.DecisionCommit => 'DecisionCommit',
      _iir6lv4h.DecisionEntry => 'DecisionEntry',
      _i26xl887.DecisionEntryKind => 'DecisionEntryKind',
      _ivrwypui.DecisionEvent => 'DecisionEvent',
      _ibfjdagy.DecisionEventKind => 'DecisionEventKind',
      _i5b3eafs.DecisionKind => 'DecisionKind',
      _ilqih05k.DecisionMatch => 'DecisionMatch',
      _i5pq6poa.DecisionState => 'DecisionState',
      _iirggyxv.DecisionVersion => 'DecisionVersion',
      _i3fmutsc.DecisionViewEvent => 'DecisionViewEvent',
      _iouhbuty.DecisionViewEventKind => 'DecisionViewEventKind',
      _irdy6fkq.DecisionWaitsOn => 'DecisionWaitsOn',
      _iraho4mw.MatchedIn => 'MatchedIn',
      _iajc5uk8.SaidDay => 'SaidDay',
      _iwvx0u37.TitledOption => 'TitledOption',
      _iigzgt1p.AnswerReportOutcome => 'AnswerReportOutcome',
      _i8k3z77e.AnsweredWrong => 'AnsweredWrong',
      _ieftgd7d.FilesCode => 'FilesCode',
      _i281yib3.FilesEntry => 'FilesEntry',
      _i6xq80ku.FilesFile => 'FilesFile',
      _ieq95g12.FilesFileEvent => 'FilesFileEvent',
      _iqr66206.FilesFileEventKind => 'FilesFileEventKind',
      _ipwg6cop.FilesLinked => 'FilesLinked',
      _ip6ybbfe.FilesMatch => 'FilesMatch',
      _i6qlacaj.FilesMatches => 'FilesMatches',
      _ihh0h2cs.FilesNames => 'FilesNames',
      _iimcudou.FilesNoteLines => 'FilesNoteLines',
      _i0tfx8nw.FilesNoted => 'FilesNoted',
      _ifv2531e.FilesTreeEvent => 'FilesTreeEvent',
      _imzs5doi.FilesTreeEventKind => 'FilesTreeEventKind',
      _iqjan5kk.FilesWorktree => 'FilesWorktree',
      _iebu9ehu.FilesWorktreeKind => 'FilesWorktreeKind',
      _irrqoiq9.NamedFile => 'NamedFile',
      _ixohv655.NamedPlace => 'NamedPlace',
      _i36rypl6.NamedText => 'NamedText',
      _in92y96k.RoutineCallsTimeCameModel => 'RoutineCallsTimeCameModel',
      _i7qm067u.Collaborator => 'Collaborator',
      _i1cnl8b1.CollaboratorLogin => 'CollaboratorLogin',
      _iq5qxngv.CollaboratorPlace => 'CollaboratorPlace',
      _ibp8tggc.CollaboratorStanding => 'CollaboratorStanding',
      _iniuhj0q.CollaboratorsEvent => 'CollaboratorsEvent',
      _i3fcdrj6.CollaboratorsEventKind => 'CollaboratorsEventKind',
      _izwj60ty.IssueAgent => 'IssueAgent',
      _ipfr0bal.IssueAgentHow => 'IssueAgentHow',
      _iy44j1kq.IssueChat => 'IssueChat',
      _i4hil7kp.IssueComment => 'IssueComment',
      _ibyu4oo4.IssueCopy => 'IssueCopy',
      _iln68t9t.IssueCopyComment => 'IssueCopyComment',
      _ir3plvk2.IssueCopyRead => 'IssueCopyRead',
      _i8w51v2d.IssueFound => 'IssueFound',
      _idumqfu9.IssueFoundIn => 'IssueFoundIn',
      _ixcvq8ny.IssueGiven => 'IssueGiven',
      _idvieb44.IssueGlance => 'IssueGlance',
      _iftmie1b.IssueGroup => 'IssueGroup',
      _impy0val.IssueLooks => 'IssueLooks',
      _io8tgyrs.IssueNotePlace => 'IssueNotePlace',
      _iz0dxfog.IssuePostSheet => 'IssuePostSheet',
      _ij8h1vzf.IssueReply => 'IssueReply',
      _ikcpceif.IssueReplyDraft => 'IssueReplyDraft',
      _i00ixar5.IssueRow => 'IssueRow',
      _iqzkmego.IssueTab => 'IssueTab',
      _i3y88x1a.IssueWord => 'IssueWord',
      _i0wxgehl.IssueYours => 'IssueYours',
      _iai7w7ge.IssuesEvent => 'IssuesEvent',
      _ig0eamvc.IssuesEventKind => 'IssuesEventKind',
      _i6ipkfr8.IssuesFound => 'IssuesFound',
      _ik93z6nn.PullCopy => 'PullCopy',
      _ig5p5mgy.PullRequestAct => 'PullRequestAct',
      _i3lfmblc.PullRequestEvent => 'PullRequestEvent',
      _iahhz987.PullRequestEventKind => 'PullRequestEventKind',
      _i04l6roa.PullRequestIgnore => 'PullRequestIgnore',
      _inr2scs9.PullRequestIssue => 'PullRequestIssue',
      _i8gj18a2.PullRequestLane => 'PullRequestLane',
      _i0oanxh2.PullRequestPerson => 'PullRequestPerson',
      _ivx8oo22.PullRequestPin => 'PullRequestPin',
      _iz6lil6r.PullRequestPlace => 'PullRequestPlace',
      _i3n68ty0.PullRequestPrepared => 'PullRequestPrepared',
      _i8691j3s.PullRequestReviewer => 'PullRequestReviewer',
      _igofs35x.PullRequestRow => 'PullRequestRow',
      _ispbi0ed.PullRequestStanding => 'PullRequestStanding',
      _i3inxwxq.PullRequestState => 'PullRequestState',
      _ia1uixvt.UnpostedEvent => 'UnpostedEvent',
      _io94r724.UnpostedEventKind => 'UnpostedEventKind',
      _ibsrmlfs.UnpostedKind => 'UnpostedKind',
      _i0buhxpv.UnpostedRow => 'UnpostedRow',
      _ixfww8wf.UnpostedState => 'UnpostedState',
      _iexmk4ky.AccountWatchers => 'AccountWatchers',
      _i1pfxwxd.AgentSessions => 'AgentSessions',
      _igo6q28x.AgentSignIn => 'AgentSignIn',
      _i1urz4px.AgentSignInWay => 'AgentSignInWay',
      _ig2gi11t.AgentSubscription => 'AgentSubscription',
      _iqilxphf.AwakeHeld => 'AwakeHeld',
      _iaf5m9gk.AwakePick => 'AwakePick',
      _i8yxadr1.DiskEvent => 'DiskEvent',
      _i06nsdye.DiskEventKind => 'DiskEventKind',
      _isjs505x.DiskOutage => 'DiskOutage',
      _ihkb8kzr.DiskPart => 'DiskPart',
      _in9bwv1r.DiskPartKind => 'DiskPartKind',
      _i5ljpgbt.DiskReading => 'DiskReading',
      _i4qyehz7.DiskTrouble => 'DiskTrouble',
      _i4apepl4.DiskTroubleKind => 'DiskTroubleKind',
      _ihja130y.Machine => 'Machine',
      _idzml7vp.MachineAdding => 'MachineAdding',
      _i08xg42k.MachineAwake => 'MachineAwake',
      _irhdi6ve.MachineDrive => 'MachineDrive',
      _ii4j2dhl.MachineEvent => 'MachineEvent',
      _icbqejlz.MachineEventKind => 'MachineEventKind',
      _i2lzizib.MachineGap => 'MachineGap',
      _ifvsg2r5.MachineGroup => 'MachineGroup',
      _ittzhzmj.MachineHolder => 'MachineHolder',
      _i9zybpsg.MachineHolderKind => 'MachineHolderKind',
      _injglmo5.MachinePart => 'MachinePart',
      _izts1xe1.MachinePartKind => 'MachinePartKind',
      _izoc0qqm.MainReading => 'MainReading',
      _i6czu3bj.ProjectDisk => 'ProjectDisk',
      _ijnubevn.ProviderReadState => 'ProviderReadState',
      _inj1xnrb.ProviderReading => 'ProviderReading',
      _i1vr4tis.ProviderSubscription => 'ProviderSubscription',
      _ilb53s7p.RoomWindow => 'RoomWindow',
      _ie5ocawp.SubscriptionLimit => 'SubscriptionLimit',
      _im21a5qh.SubscriptionPlan => 'SubscriptionPlan',
      _i8oxjd3o.UsageWindow => 'UsageWindow',
      _ipmz32v8.UsageWindowKind => 'UsageWindowKind',
      _izod2o0p.WorktreeDisk => 'WorktreeDisk',
      _ilvl13mb.DraftGiven => 'DraftGiven',
      _i5h3fpey.MarkdownChange => 'MarkdownChange',
      _i4cbbxtw.MarkdownSaved => 'MarkdownSaved',
      _ig0e5iww.Page => 'Page',
      _i9jqdasl.PageEntry => 'PageEntry',
      _iepgrjnw.PageEntryKind => 'PageEntryKind',
      _ioagwrax.PageEvent => 'PageEvent',
      _i7suu64y.PageEventKind => 'PageEventKind',
      _i8dh62eg.PageFilePart => 'PageFilePart',
      _i67crfi2.PageKind => 'PageKind',
      _iev1fdm4.PageNotes => 'PageNotes',
      _i3e0tjjv.PageVersion => 'PageVersion',
      _ifc85y26.PageViewEvent => 'PageViewEvent',
      _iz9rjmps.PageViewEventKind => 'PageViewEventKind',
      _iv05v7cv.PagesStyle => 'PagesStyle',
      _ixninb5k.PagesStyleChoice => 'PagesStyleChoice',
      _idqlo371.SaveLine => 'SaveLine',
      _irn7o6bo.PairedDevice => 'PairedDevice',
      _ie08vow4.PairedPhone => 'PairedPhone',
      _iomllbds.PairedPhonesEvent => 'PairedPhonesEvent',
      _ivyil440.PairedPhonesEventKind => 'PairedPhonesEventKind',
      _iohucy14.PairingCode => 'PairingCode',
      _i5xdnp6w.PairingQr => 'PairingQr',
      _i9k9qys9.PairingStand => 'PairingStand',
      _iyyqlhox.PairingState => 'PairingState',
      _iv9l6959.PairingToken => 'PairingToken',
      _i0skrqit.PairingWay => 'PairingWay',
      _i59hgc8h.PhonePairingEvent => 'PhonePairingEvent',
      _iwtsw11s.PhonePairingEventKind => 'PhonePairingEventKind',
      _i3vc1mrf.ArtifactsEvent => 'ArtifactsEvent',
      _ild5ak9t.ArtifactsEventKind => 'ArtifactsEventKind',
      _i36s2wkv.FolderWorkKind => 'FolderWorkKind',
      _iarn4dbw.FolderWorkView => 'FolderWorkView',
      _i2wxef9x.GitHubFork => 'GitHubFork',
      _iiahb00e.Note => 'Note',
      _i2vbbbi4.NoteAuthor => 'NoteAuthor',
      _iu8v5227.NotePlace => 'NotePlace',
      _ihroa95k.NoteView => 'NoteView',
      _ibn6w34i.PostedIssue => 'PostedIssue',
      _il77500d.Project => 'Project',
      _iwzf5evk.ProjectDeletion => 'ProjectDeletion',
      _iei4gihb.ProjectEvent => 'ProjectEvent',
      _isay0ulr.ProjectEventKind => 'ProjectEventKind',
      _i4a693ae.ProjectFit => 'ProjectFit',
      _iv2p20wl.ProjectFolder => 'ProjectFolder',
      _i7jarf71.ProjectGone => 'ProjectGone',
      _ipfvovj2.ProjectNumbers => 'ProjectNumbers',
      _i2hgiy3s.ProjectNumbersEvent => 'ProjectNumbersEvent',
      _iaf5tbg4.ProjectNumbersEventKind => 'ProjectNumbersEventKind',
      _iwd98cku.ProjectPalette => 'ProjectPalette',
      _i4z6w5vh.ProjectRenaming => 'ProjectRenaming',
      _iypac0i1.ProjectStep => 'ProjectStep',
      _i9095ikn.ProjectView => 'ProjectView',
      _ind04dd7.RepositoryPulls => 'RepositoryPulls',
      _ih60ug28.Review => 'Review',
      _iky56yb7.ReviewBlame => 'ReviewBlame',
      _i4a9wbs7.ReviewBlameCommit => 'ReviewBlameCommit',
      _iy3zl9t2.ReviewBox => 'ReviewBox',
      _ilnq2her.ReviewChange => 'ReviewChange',
      _ikygpuga.ReviewChangeCommits => 'ReviewChangeCommits',
      _iedpuvyy.ReviewChangeWriters => 'ReviewChangeWriters',
      _i5ivrqxz.ReviewChanges => 'ReviewChanges',
      _igv4ia1e.ReviewCheck => 'ReviewCheck',
      _idrhgj5p.ReviewCheckEvent => 'ReviewCheckEvent',
      _iaing1gp.ReviewCheckEventKind => 'ReviewCheckEventKind',
      _iyszw5yl.ReviewCheckFound => 'ReviewCheckFound',
      _igb5iie5.ReviewCheckLine => 'ReviewCheckLine',
      _ikndn6u3.ReviewCheckLines => 'ReviewCheckLines',
      _il2zpxfo.ReviewCheckLog => 'ReviewCheckLog',
      _i1td0afn.ReviewCheckLogState => 'ReviewCheckLogState',
      _imiz2jz9.ReviewCheckMark => 'ReviewCheckMark',
      _ief3w3en.ReviewCheckOnBase => 'ReviewCheckOnBase',
      _iariqmrx.ReviewCheckStep => 'ReviewCheckStep',
      _ia62l3k7.ReviewChecks => 'ReviewChecks',
      _is4y63tk.ReviewChecksMove => 'ReviewChecksMove',
      _irpl5g74.ReviewChecksRow => 'ReviewChecksRow',
      _i2tbzsf3.ReviewChecksState => 'ReviewChecksState',
      _iv3tka8d.ReviewClose => 'ReviewClose',
      _ioo9tun8.ReviewCode => 'ReviewCode',
      _iv26w7fn.ReviewCodePart => 'ReviewCodePart',
      _ijo948zk.ReviewComing => 'ReviewComing',
      _iosy0oca.ReviewComingStep => 'ReviewComingStep',
      _i1gvg0tt.ReviewCommit => 'ReviewCommit',
      _iaz67c0f.ReviewCommitChanges => 'ReviewCommitChanges',
      _iz0152gx.ReviewCommitDiff => 'ReviewCommitDiff',
      _i0pv2k4n.ReviewEvent => 'ReviewEvent',
      _in0tt7w6.ReviewEventKind => 'ReviewEventKind',
      _idwnjs5l.ReviewFile => 'ReviewFile',
      _iafrekxi.ReviewFileStatus => 'ReviewFileStatus',
      _ifieldc2.ReviewFolder => 'ReviewFolder',
      _isdmqnj1.ReviewFolderView => 'ReviewFolderView',
      _ijb1a1bk.ReviewFoundSymbol => 'ReviewFoundSymbol',
      _iwhl2975.ReviewGitHub => 'ReviewGitHub',
      _iodztgep.ReviewGitHubComment => 'ReviewGitHubComment',
      _i9ndl5do.ReviewGitHubThread => 'ReviewGitHubThread',
      _isoojfr7.ReviewGroup => 'ReviewGroup',
      _ijdh77j4.ReviewLanded => 'ReviewLanded',
      _inq9r5xv.ReviewLine => 'ReviewLine',
      _i62g39y0.ReviewLineKind => 'ReviewLineKind',
      _iigtmeow.ReviewLines => 'ReviewLines',
      _iddtv3g7.ReviewLinked => 'ReviewLinked',
      _i98s306x.ReviewMark => 'ReviewMark',
      _i106tj0i.ReviewNoteCommits => 'ReviewNoteCommits',
      _i2g2h1sv.ReviewNoteLines => 'ReviewNoteLines',
      _i7dhy9d6.ReviewPartMark => 'ReviewPartMark',
      _ihcdp5m2.ReviewPending => 'ReviewPending',
      _isnhsa2j.ReviewPicture => 'ReviewPicture',
      _iuio2prm.ReviewPlace => 'ReviewPlace',
      _ip563wxo.ReviewPostComment => 'ReviewPostComment',
      _iitm34dz.ReviewPostReply => 'ReviewPostReply',
      _irp4dsap.ReviewPostReview => 'ReviewPostReview',
      _iyoi8x4p.ReviewPostSheet => 'ReviewPostSheet',
      _ij9cqlgd.ReviewPosted => 'ReviewPosted',
      _irta6286.ReviewPull => 'ReviewPull',
      _i7vyolpv.ReviewPush => 'ReviewPush',
      _ip6qijdd.ReviewPushView => 'ReviewPushView',
      _ihqrywpl.ReviewRow => 'ReviewRow',
      _ib4pe2cb.ReviewSeen => 'ReviewSeen',
      _iwnzkj03.ReviewSide => 'ReviewSide',
      _i7mhcepg.ReviewSize => 'ReviewSize',
      _ighdrvox.ReviewSource => 'ReviewSource',
      _ijvy3j7o.ReviewState => 'ReviewState',
      _ix3m44kx.ReviewStateMove => 'ReviewStateMove',
      _iz4mag5x.ReviewSymbol => 'ReviewSymbol',
      _i7lak8g6.ReviewSymbolPlace => 'ReviewSymbolPlace',
      _in6dn2md.ReviewSymbolUse => 'ReviewSymbolUse',
      _ikcajcoq.ReviewTalk => 'ReviewTalk',
      _i6hd6g3u.ReviewTalkKind => 'ReviewTalkKind',
      _io2u0b8o.ReviewTalkState => 'ReviewTalkState',
      _ihod9vqr.ReviewTestCall => 'ReviewTestCall',
      _iunv6nh4.ReviewTestFile => 'ReviewTestFile',
      _i2xm3gm4.ReviewTestKind => 'ReviewTestKind',
      _irvzzkm7.ReviewTestStatus => 'ReviewTestStatus',
      _isxffccd.ReviewTestWord => 'ReviewTestWord',
      _ile0005j.ReviewTestWordChange => 'ReviewTestWordChange',
      _i76fs1b8.ReviewTests => 'ReviewTests',
      _i3vt4tuk.ReviewText => 'ReviewText',
      _igzuigd5.ReviewToken => 'ReviewToken',
      _iqz0giyj.ReviewTokenKind => 'ReviewTokenKind',
      _i4zj4y19.ReviewUnit => 'ReviewUnit',
      _if1pg745.ReviewUnitView => 'ReviewUnitView',
      _ig2kz3v8.ReviewVerdict => 'ReviewVerdict',
      _i5q8ky6w.ReviewView => 'ReviewView',
      _ivdy8d6a.ReviewViewMove => 'ReviewViewMove',
      _ikmk48kv.ReviewedCommit => 'ReviewedCommit',
      _i2sw5gxi.WorkEvent => 'WorkEvent',
      _ipltfs0v.WorkEventKind => 'WorkEventKind',
      _i0cgvr4e.WorkFolder => 'WorkFolder',
      _iuzxgfz6.WorkKept => 'WorkKept',
      _idrp07bl.WorkRow => 'WorkRow',
      _ihwt9qy5.WorkRowKind => 'WorkRowKind',
      _ihuhsxmx.WorkUnit => 'WorkUnit',
      _ik7i5y50.WorkWaits => 'WorkWaits',
      _i06nx1t9.AgentRole => 'AgentRole',
      _iqirpgzr.RoleTemplate => 'RoleTemplate',
      _izxbl2c5.RolesEvent => 'RolesEvent',
      _ic1p970h.RolesEventKind => 'RolesEventKind',
      _iwi6nf2z.StartsFresh => 'StartsFresh',
      _ipqpvh1p.TeamTemplate => 'TeamTemplate',
      _ie4w1wxq.TeamTemplateAgent => 'TeamTemplateAgent',
      _ilkcx22a.TemplatePlace => 'TemplatePlace',
      _i30gpul7.Routine => 'Routine',
      _ixiauzou.RoutineLine => 'RoutineLine',
      _ixypgg50.RoutineMove => 'RoutineMove',
      _i4pf9mwz.RoutineStep => 'RoutineStep',
      _i5u5ef5q.RoutinesEvent => 'RoutinesEvent',
      _ifvgpy0l.RoutinesEventKind => 'RoutinesEventKind',
      _iqhsauip.RowNumber => 'RowNumber',
      _im7gcnvy.RuleRow => 'RuleRow',
      _i23eiuma.RuleRowStatus => 'RuleRowStatus',
      _ikipbbku.StarAsk => 'StarAsk',
      _iblpr2fo.StarOutcome => 'StarOutcome',
      _i2nxs1bk.EarlierUnits => 'EarlierUnits',
      _inzkjam3.StateBlock => 'StateBlock',
      _ifyec8zy.StateBlockView => 'StateBlockView',
      _i71jmoo3.StateClosed => 'StateClosed',
      _idev2tsj.StateEntry => 'StateEntry',
      _isgup22x.StateEntryKind => 'StateEntryKind',
      _i9qqlyrr.StateEvent => 'StateEvent',
      _iupfs36u.StateEventKind => 'StateEventKind',
      _i5nkautg.StateItemKind => 'StateItemKind',
      _i3mw7z9o.StateLand => 'StateLand',
      _ih6sh00x.StateLandUnit => 'StateLandUnit',
      _ia1gwqkw.StateLine => 'StateLine',
      _ikcg568c.StateMember => 'StateMember',
      _inwk0r1c.StateNews => 'StateNews',
      _im4r3kpx.StateOpen => 'StateOpen',
      _irrpryll.StateSeen => 'StateSeen',
      _i87ijajv.StateUnit => 'StateUnit',
      _iwhaw9mb.StateWait => 'StateWait',
      _ik0xk59v.HouseLine => 'HouseLine',
      _iijholvw.MemberAsk => 'MemberAsk',
      _i6x84fa7.TeamMember => 'TeamMember',
      _iz3ib3zs.TeamMemberView => 'TeamMemberView',
      _ifonk1qt.ChatTerminal => 'ChatTerminal',
      _i7usbpmn.TerminalsEvent => 'TerminalsEvent',
      _i1nm3kow.TerminalsEventKind => 'TerminalsEventKind',
      _i57mmuz2.ChatThread => 'ChatThread',
      _ioe601xb.QuotedWords => 'QuotedWords',
      _ibld1vu0.ThreadEvent => 'ThreadEvent',
      _i5eujt25.ThreadEventKind => 'ThreadEventKind',
      _iyrddyu2.ThreadSpan => 'ThreadSpan',
      _i1ay4d2v.ThreadSpanKind => 'ThreadSpanKind',
      _i5xifqr2.ScrollStretch => 'ScrollStretch',
      _ifo5fqqg.ScrolledView => 'ScrolledView',
      _ikgd41hb.SheetOver => 'SheetOver',
      _ihhxzbxh.AgentSwitch => 'AgentSwitch',
      _i8luflfn.ArtifactLink => 'ArtifactLink',
      _i9o1x8ky.ChatItem => 'ChatItem',
      _isft1r15.ChatItemKind => 'ChatItemKind',
      _i2iyzbpy.ChatLink => 'ChatLink',
      _itw8g5u8.ChatLinks => 'ChatLinks',
      _i1d613q3.ChatMap => 'ChatMap',
      _imp8ll7y.ChatPage => 'ChatPage',
      _i2omzmyl.ChatPageLead => 'ChatPageLead',
      _i6c78sgh.ChatTranscript => 'ChatTranscript',
      _it4fccl7.CompactionCause => 'CompactionCause',
      _ihk4ayx9.GoalActor => 'GoalActor',
      _is5wx3kk.GoalLine => 'GoalLine',
      _iac4ir0q.GoalStep => 'GoalStep',
      _iu1cflst.HeldWords => 'HeldWords',
      _iwjhxx40.KeptScan => 'KeptScan',
      _i6lvuti1.LostConnectionEnd => 'LostConnectionEnd',
      _iv0tgx7g.LostConnectionLine => 'LostConnectionLine',
      _i5wtag5m.MapDay => 'MapDay',
      _i39r3be9.MapStretch => 'MapStretch',
      _izp3iumo.ScannedCall => 'ScannedCall',
      _imas31zy.ScannedCommand => 'ScannedCommand',
      _iccn6c22.ScannedRun => 'ScannedRun',
      _ie49zq19.ScannedRuns => 'ScannedRuns',
      _ix3g5ccn.ScannedScript => 'ScannedScript',
      _iv1p218m.ScannedSkill => 'ScannedSkill',
      _i47bjhfp.ScannedWake => 'ScannedWake',
      _iyno4158.StopLine => 'StopLine',
      _i9oje0rk.SubscriptionLine => 'SubscriptionLine',
      _ix9yl91h.ToolKind => 'ToolKind',
      _ilp7x3uj.TranscriptPart => 'TranscriptPart',
      _igor8ojn.LandEntry => 'LandEntry',
      _iab2orfa.LandEntryIndex => 'LandEntryIndex',
      _ie1tql5m.LandFlake => 'LandFlake',
      _imflvbqj.LandPart => 'LandPart',
      _i5xd60fo.LandPhase => 'LandPhase',
      _io7bxb8w.LandPlace => 'LandPlace',
      _i15z8yln.LandPullRequest => 'LandPullRequest',
      _isncf82w.LandRemade => 'LandRemade',
      _ivp2r9oe.NightlyRun => 'NightlyRun',
      _i3jseyln.TeamUnit => 'TeamUnit',
      _ix6kcl5o.UnitLand => 'UnitLand',
      _ij5p11qa.UnitLine => 'UnitLine',
      _i2ojpafs.UnitPullRequest => 'UnitPullRequest',
      _ifp8tk3f.UnitStatus => 'UnitStatus',
      _ilhkkugp.UnitStep => 'UnitStep',
      _ixpy1uf2.UnitStepKind => 'UnitStepKind',
      _i2h80x4f.UnitTry => 'UnitTry',
      _ii8dchqw.UnreadCause => 'UnreadCause',
      _ixdf9z7o.WakeAsk => 'WakeAsk',
      _ikwwsa28.WakeKind => 'WakeKind',
      _ => null,
    };
  }

  @override
  String? getClassNameForObject(Object? data) {
    String? className = super.getClassNameForObject(data);
    if (className != null) return className;

    if (data is Map<String, dynamic> && data['__className__'] is String) {
      return (data['__className__'] as String).replaceFirst('ruddr.', '');
    }

    switch (data) {
      case _imtqc230.MachinePlan():
        return 'MachinePlan';
      case _imtqc230.MachinePlanName():
        return 'MachinePlanName';
      case _imtqc230.MachinePlanCycle():
        return 'MachinePlanCycle';
      case _imtqc230.SiteLinkPage():
        return 'SiteLinkPage';
      case _irb0gbfv.RuddrAccount():
        return 'RuddrAccount';
      case _id8disx5.RuddrAccountStage():
        return 'RuddrAccountStage';
      case _i7trc162.RuddrPrice():
        return 'RuddrPrice';
      case _ifg6cgrg.AgentCan():
        return 'AgentCan';
      case _i4bf1f4d.AgentDescriptor():
        return 'AgentDescriptor';
      case _itog65rr.AgentErrorKind():
        return 'AgentErrorKind';
      case _i5njomxk.AgentException():
        return 'AgentException';
      case _izkpm8ig.AgentKind():
        return 'AgentKind';
      case _ijrovelc.AgentLog():
        return 'AgentLog';
      case _ii2fywgk.AgentModels():
        return 'AgentModels';
      case _iy8n6kxv.AgentSession():
        return 'AgentSession';
      case _iny3obup.AgentShortcut():
        return 'AgentShortcut';
      case _iqpmy2uf.AgentState():
        return 'AgentState';
      case _i78drb9x.AgentStatusView():
        return 'AgentStatusView';
      case _iezswjo8.AgentStop():
        return 'AgentStop';
      case _i7toboks.AgentView():
        return 'AgentView';
      case _ivp3ei8d.ApprovalRequest():
        return 'ApprovalRequest';
      case _ixn6xgka.BringInOutcome():
        return 'BringInOutcome';
      case _i1cj2i24.BringInResult():
        return 'BringInResult';
      case _iperzs8b.BringInStart():
        return 'BringInStart';
      case _it0ouhcs.ChatColumnsBefore():
        return 'ChatColumnsBefore';
      case _iuz2xkt3.ChatFresh():
        return 'ChatFresh';
      case _icduexa0.ChatHandover():
        return 'ChatHandover';
      case _i77r6q13.ChatLostConnection():
        return 'ChatLostConnection';
      case _iz0ttvim.ChatPause():
        return 'ChatPause';
      case _iz6dwt1j.ChatPick():
        return 'ChatPick';
      case _io1ypd1q.ChatShortcuts():
        return 'ChatShortcuts';
      case _ib3gbhvt.ChatStop():
        return 'ChatStop';
      case _iid90cel.ChatSwitch():
        return 'ChatSwitch';
      case _if6fjrzg.ComingIn():
        return 'ComingIn';
      case _i05vqdbu.FleetEvent():
        return 'FleetEvent';
      case _ibwbjfb4.FleetEventKind():
        return 'FleetEventKind';
      case _iz8imw26.FoundAgent():
        return 'FoundAgent';
      case _ie1wktu8.FoundEvent():
        return 'FoundEvent';
      case _i64l1ltz.FoundEventKind():
        return 'FoundEventKind';
      case _if64mspp.FoundPlace():
        return 'FoundPlace';
      case _iy34ghes.FoundRepository():
        return 'FoundRepository';
      case _i3bp1x15.FoundVia():
        return 'FoundVia';
      case _iwdp4nuo.HeldDequeue():
        return 'HeldDequeue';
      case _izmubjjy.HeldMessage():
        return 'HeldMessage';
      case _iphg2u0l.HeldState():
        return 'HeldState';
      case _i6r409nh.LaunchRequest():
        return 'LaunchRequest';
      case _ieu4puon.ListedAgentModel():
        return 'ListedAgentModel';
      case _iiw4xunc.MessageChip():
        return 'MessageChip';
      case _iq186e3t.MessageChipKind():
        return 'MessageChipKind';
      case _i97kj96s.NextAgent():
        return 'NextAgent';
      case _ig6ufwoh.PulledMessage():
        return 'PulledMessage';
      case _ivy343fl.PulledMessages():
        return 'PulledMessages';
      case _i57yxfei.RunsOn():
        return 'RunsOn';
      case _iwyenrhc.SendFate():
        return 'SendFate';
      case _i1on0z1k.SendFateKind():
        return 'SendFateKind';
      case _i74gh3uf.SentMessage():
        return 'SentMessage';
      case _igpz21nt.SessionDefault():
        return 'SessionDefault';
      case _id82vc12.SessionState():
        return 'SessionState';
      case _imtaw5iu.ShortcutKind():
        return 'ShortcutKind';
      case _iwv41k9o.ShortcutSource():
        return 'ShortcutSource';
      case _ib99fkpd.ShortcutsEvent():
        return 'ShortcutsEvent';
      case _iqeuq346.ShortcutsEventKind():
        return 'ShortcutsEventKind';
      case _i4ot0f9d.TakenCall():
        return 'TakenCall';
      case _isqvmmse.TerminalEvent():
        return 'TerminalEvent';
      case _ita8ab23.TerminalEventKind():
        return 'TerminalEventKind';
      case _i1klqora.TerminalView():
        return 'TerminalView';
      case _i8fkuv63.TerminalViewKind():
        return 'TerminalViewKind';
      case _iwng0ffk.VersionMove():
        return 'VersionMove';
      case _ie44jpe2.ApprovalAnswer():
        return 'ApprovalAnswer';
      case _ip0cqfke.ApprovalEnd():
        return 'ApprovalEnd';
      case _i3i9x6ws.ApprovalKind():
        return 'ApprovalKind';
      case _i8sno6ia.ApprovalLine():
        return 'ApprovalLine';
      case _idbe0abd.ApprovalOutcome():
        return 'ApprovalOutcome';
      case _i6b87oad.AppPlace():
        return 'AppPlace';
      case _ik0dxo2n.Call():
        return 'Call';
      case _inflqq9d.CallEvent():
        return 'CallEvent';
      case _ijwqrzzu.CallEventKind():
        return 'CallEventKind';
      case _iao5ak7z.CallNamed():
        return 'CallNamed';
      case _iskhtoa7.CallShow():
        return 'CallShow';
      case _iltlxgot.CallSince():
        return 'CallSince';
      case _ihlx01hx.CallType():
        return 'CallType';
      case _ir29q5nd.CallView():
        return 'CallView';
      case _iecu561z.Device():
        return 'Device';
      case _ibbp572x.DevicePlatform():
        return 'DevicePlatform';
      case _ir1itzfs.ServerChange():
        return 'ServerChange';
      case _i8u3euam.ServerChanges():
        return 'ServerChanges';
      case _io54afi8.BackgroundRun():
        return 'BackgroundRun';
      case _i8ztw3dw.BackgroundRunKind():
        return 'BackgroundRunKind';
      case _ij2ub1xr.BoxDraft():
        return 'BoxDraft';
      case _i7rtsbcx.CallRun():
        return 'CallRun';
      case _i9taiusw.Chat():
        return 'Chat';
      case _iuegxogr.ChatDraft():
        return 'ChatDraft';
      case _ixhji1eo.ChatEvent():
        return 'ChatEvent';
      case _ieicy4bv.ChatEventKind():
        return 'ChatEventKind';
      case _ipenmzk2.ChatFound():
        return 'ChatFound';
      case _io99hmrj.ChatFoundItem():
        return 'ChatFoundItem';
      case _iaxqba9r.ChatFoundKind():
        return 'ChatFoundKind';
      case _it7kkm31.ChatFoundMark():
        return 'ChatFoundMark';
      case _i1ptz1t8.ChatImage():
        return 'ChatImage';
      case _i8quhv57.ChatIssue():
        return 'ChatIssue';
      case _i7aowtra.ChatListEvent():
        return 'ChatListEvent';
      case _isty8tfh.ChatListEventKind():
        return 'ChatListEventKind';
      case _id8excqf.ChatListRow():
        return 'ChatListRow';
      case _ix5id5zz.ChatOn():
        return 'ChatOn';
      case _icq36fic.ChatOnKept():
        return 'ChatOnKept';
      case _iobie2lg.ChatPull():
        return 'ChatPull';
      case _i3s4ensb.ChatRowRead():
        return 'ChatRowRead';
      case _i3e20nyr.ChatSaid():
        return 'ChatSaid';
      case _iwcvrgwu.ChatStep():
        return 'ChatStep';
      case _ituiopa6.ChatStepKind():
        return 'ChatStepKind';
      case _iw0jtppu.ChatUnit():
        return 'ChatUnit';
      case _ifxh7pdw.ChatsFound():
        return 'ChatsFound';
      case _ibibs95h.CommandPrinted():
        return 'CommandPrinted';
      case _iyntk669.Compaction():
        return 'Compaction';
      case _i6ydh8df.DraftImage():
        return 'DraftImage';
      case _iab5fkgq.DraftPlace():
        return 'DraftPlace';
      case _i9fj9wtv.DraftPlaceKind():
        return 'DraftPlaceKind';
      case _ismtyfze.DraftWrite():
        return 'DraftWrite';
      case _iu3d8b2d.DraftsEvent():
        return 'DraftsEvent';
      case _ifae4h55.DraftsEventKind():
        return 'DraftsEventKind';
      case _iqz4l3vb.Interruption():
        return 'Interruption';
      case _i5jtqp51.InterruptionCause():
        return 'InterruptionCause';
      case _ilux1cnk.LimitWait():
        return 'LimitWait';
      case _iff9ewbf.MetGoal():
        return 'MetGoal';
      case _i2qdaurv.ChatDecision():
        return 'ChatDecision';
      case _i9c939uf.ChatDecisionMove():
        return 'ChatDecisionMove';
      case _i6is0m13.ChatGoal():
        return 'ChatGoal';
      case _i9casiav.ChatGoalState():
        return 'ChatGoalState';
      case _imhwqpuy.ChatHistory():
        return 'ChatHistory';
      case _ivzap185.ChatLoop():
        return 'ChatLoop';
      case _iea9m5pi.ChatModel():
        return 'ChatModel';
      case _iha5vow1.ChatModelEvent():
        return 'ChatModelEvent';
      case _i1ryuxsg.ChatModelEventKind():
        return 'ChatModelEventKind';
      case _ia7fzy07.ChatModelPart():
        return 'ChatModelPart';
      case _iqgmjyex.ChatPageMove():
        return 'ChatPageMove';
      case _itdwluik.ChatPageState():
        return 'ChatPageState';
      case _i2ohblrl.ChatReview():
        return 'ChatReview';
      case _its2m41i.ChatState():
        return 'ChatState';
      case _i8xqkqti.ChatTurn():
        return 'ChatTurn';
      case _iaxv24bf.ChatView():
        return 'ChatView';
      case _itjlei9x.GoalAction():
        return 'GoalAction';
      case _indnx6qs.HeldChat():
        return 'HeldChat';
      case _ihhfu33b.NewChatDraft():
        return 'NewChatDraft';
      case _i4jwxyjx.PauseAllChoice():
        return 'PauseAllChoice';
      case _i3ex02kt.PauseAllTold():
        return 'PauseAllTold';
      case _i1pnxl6t.PickPhase():
        return 'PickPhase';
      case _ig0cowym.PictureUp():
        return 'PictureUp';
      case _imlcyme6.PlaceDraft():
        return 'PlaceDraft';
      case _ip2hzpxc.RunEnd():
        return 'RunEnd';
      case _is067kxn.RunEnding():
        return 'RunEnding';
      case _ix11dsu8.RunRecord():
        return 'RunRecord';
      case _iqgrgmcy.StagedMessage():
        return 'StagedMessage';
      case _i33tzfai.SubagentAt():
        return 'SubagentAt';
      case _ilj8u1ii.SubagentEvent():
        return 'SubagentEvent';
      case _ivdw3prz.SubagentRun():
        return 'SubagentRun';
      case _i9qy1uxo.SubagentsNow():
        return 'SubagentsNow';
      case _igyhimbz.TakenRole():
        return 'TakenRole';
      case _ihldb9t7.TranscriptMark():
        return 'TranscriptMark';
      case _i2wdaqwy.AnsweredThread():
        return 'AnsweredThread';
      case _ifofaywz.AnsweredThreadKind():
        return 'AnsweredThreadKind';
      case _i0am9l1y.CaptureSize():
        return 'CaptureSize';
      case _ijr8bnqw.CheckAnswer():
        return 'CheckAnswer';
      case _ismbzuvx.Decision():
        return 'Decision';
      case _idadqy53.DecisionBlock():
        return 'DecisionBlock';
      case _ixxvjhbd.DecisionCode():
        return 'DecisionCode';
      case _i2g96knl.DecisionCommit():
        return 'DecisionCommit';
      case _iir6lv4h.DecisionEntry():
        return 'DecisionEntry';
      case _i26xl887.DecisionEntryKind():
        return 'DecisionEntryKind';
      case _ivrwypui.DecisionEvent():
        return 'DecisionEvent';
      case _ibfjdagy.DecisionEventKind():
        return 'DecisionEventKind';
      case _i5b3eafs.DecisionKind():
        return 'DecisionKind';
      case _ilqih05k.DecisionMatch():
        return 'DecisionMatch';
      case _i5pq6poa.DecisionState():
        return 'DecisionState';
      case _iirggyxv.DecisionVersion():
        return 'DecisionVersion';
      case _i3fmutsc.DecisionViewEvent():
        return 'DecisionViewEvent';
      case _iouhbuty.DecisionViewEventKind():
        return 'DecisionViewEventKind';
      case _irdy6fkq.DecisionWaitsOn():
        return 'DecisionWaitsOn';
      case _iraho4mw.MatchedIn():
        return 'MatchedIn';
      case _iajc5uk8.SaidDay():
        return 'SaidDay';
      case _iwvx0u37.TitledOption():
        return 'TitledOption';
      case _iigzgt1p.AnswerReportOutcome():
        return 'AnswerReportOutcome';
      case _i8k3z77e.AnsweredWrong():
        return 'AnsweredWrong';
      case _ieftgd7d.FilesCode():
        return 'FilesCode';
      case _i281yib3.FilesEntry():
        return 'FilesEntry';
      case _i6xq80ku.FilesFile():
        return 'FilesFile';
      case _ieq95g12.FilesFileEvent():
        return 'FilesFileEvent';
      case _iqr66206.FilesFileEventKind():
        return 'FilesFileEventKind';
      case _ipwg6cop.FilesLinked():
        return 'FilesLinked';
      case _ip6ybbfe.FilesMatch():
        return 'FilesMatch';
      case _i6qlacaj.FilesMatches():
        return 'FilesMatches';
      case _ihh0h2cs.FilesNames():
        return 'FilesNames';
      case _iimcudou.FilesNoteLines():
        return 'FilesNoteLines';
      case _i0tfx8nw.FilesNoted():
        return 'FilesNoted';
      case _ifv2531e.FilesTreeEvent():
        return 'FilesTreeEvent';
      case _imzs5doi.FilesTreeEventKind():
        return 'FilesTreeEventKind';
      case _iqjan5kk.FilesWorktree():
        return 'FilesWorktree';
      case _iebu9ehu.FilesWorktreeKind():
        return 'FilesWorktreeKind';
      case _irrqoiq9.NamedFile():
        return 'NamedFile';
      case _ixohv655.NamedPlace():
        return 'NamedPlace';
      case _i36rypl6.NamedText():
        return 'NamedText';
      case _in92y96k.RoutineCallsTimeCameModel():
        return 'RoutineCallsTimeCameModel';
      case _i7qm067u.Collaborator():
        return 'Collaborator';
      case _i1cnl8b1.CollaboratorLogin():
        return 'CollaboratorLogin';
      case _iq5qxngv.CollaboratorPlace():
        return 'CollaboratorPlace';
      case _ibp8tggc.CollaboratorStanding():
        return 'CollaboratorStanding';
      case _iniuhj0q.CollaboratorsEvent():
        return 'CollaboratorsEvent';
      case _i3fcdrj6.CollaboratorsEventKind():
        return 'CollaboratorsEventKind';
      case _izwj60ty.IssueAgent():
        return 'IssueAgent';
      case _ipfr0bal.IssueAgentHow():
        return 'IssueAgentHow';
      case _iy44j1kq.IssueChat():
        return 'IssueChat';
      case _i4hil7kp.IssueComment():
        return 'IssueComment';
      case _ibyu4oo4.IssueCopy():
        return 'IssueCopy';
      case _iln68t9t.IssueCopyComment():
        return 'IssueCopyComment';
      case _ir3plvk2.IssueCopyRead():
        return 'IssueCopyRead';
      case _i8w51v2d.IssueFound():
        return 'IssueFound';
      case _idumqfu9.IssueFoundIn():
        return 'IssueFoundIn';
      case _ixcvq8ny.IssueGiven():
        return 'IssueGiven';
      case _idvieb44.IssueGlance():
        return 'IssueGlance';
      case _iftmie1b.IssueGroup():
        return 'IssueGroup';
      case _impy0val.IssueLooks():
        return 'IssueLooks';
      case _io8tgyrs.IssueNotePlace():
        return 'IssueNotePlace';
      case _iz0dxfog.IssuePostSheet():
        return 'IssuePostSheet';
      case _ij8h1vzf.IssueReply():
        return 'IssueReply';
      case _ikcpceif.IssueReplyDraft():
        return 'IssueReplyDraft';
      case _i00ixar5.IssueRow():
        return 'IssueRow';
      case _iqzkmego.IssueTab():
        return 'IssueTab';
      case _i3y88x1a.IssueWord():
        return 'IssueWord';
      case _i0wxgehl.IssueYours():
        return 'IssueYours';
      case _iai7w7ge.IssuesEvent():
        return 'IssuesEvent';
      case _ig0eamvc.IssuesEventKind():
        return 'IssuesEventKind';
      case _i6ipkfr8.IssuesFound():
        return 'IssuesFound';
      case _ik93z6nn.PullCopy():
        return 'PullCopy';
      case _ig5p5mgy.PullRequestAct():
        return 'PullRequestAct';
      case _i3lfmblc.PullRequestEvent():
        return 'PullRequestEvent';
      case _iahhz987.PullRequestEventKind():
        return 'PullRequestEventKind';
      case _i04l6roa.PullRequestIgnore():
        return 'PullRequestIgnore';
      case _inr2scs9.PullRequestIssue():
        return 'PullRequestIssue';
      case _i8gj18a2.PullRequestLane():
        return 'PullRequestLane';
      case _i0oanxh2.PullRequestPerson():
        return 'PullRequestPerson';
      case _ivx8oo22.PullRequestPin():
        return 'PullRequestPin';
      case _iz6lil6r.PullRequestPlace():
        return 'PullRequestPlace';
      case _i3n68ty0.PullRequestPrepared():
        return 'PullRequestPrepared';
      case _i8691j3s.PullRequestReviewer():
        return 'PullRequestReviewer';
      case _igofs35x.PullRequestRow():
        return 'PullRequestRow';
      case _ispbi0ed.PullRequestStanding():
        return 'PullRequestStanding';
      case _i3inxwxq.PullRequestState():
        return 'PullRequestState';
      case _ia1uixvt.UnpostedEvent():
        return 'UnpostedEvent';
      case _io94r724.UnpostedEventKind():
        return 'UnpostedEventKind';
      case _ibsrmlfs.UnpostedKind():
        return 'UnpostedKind';
      case _i0buhxpv.UnpostedRow():
        return 'UnpostedRow';
      case _ixfww8wf.UnpostedState():
        return 'UnpostedState';
      case _iexmk4ky.AccountWatchers():
        return 'AccountWatchers';
      case _i1pfxwxd.AgentSessions():
        return 'AgentSessions';
      case _igo6q28x.AgentSignIn():
        return 'AgentSignIn';
      case _i1urz4px.AgentSignInWay():
        return 'AgentSignInWay';
      case _ig2gi11t.AgentSubscription():
        return 'AgentSubscription';
      case _iqilxphf.AwakeHeld():
        return 'AwakeHeld';
      case _iaf5m9gk.AwakePick():
        return 'AwakePick';
      case _i8yxadr1.DiskEvent():
        return 'DiskEvent';
      case _i06nsdye.DiskEventKind():
        return 'DiskEventKind';
      case _isjs505x.DiskOutage():
        return 'DiskOutage';
      case _ihkb8kzr.DiskPart():
        return 'DiskPart';
      case _in9bwv1r.DiskPartKind():
        return 'DiskPartKind';
      case _i5ljpgbt.DiskReading():
        return 'DiskReading';
      case _i4qyehz7.DiskTrouble():
        return 'DiskTrouble';
      case _i4apepl4.DiskTroubleKind():
        return 'DiskTroubleKind';
      case _ihja130y.Machine():
        return 'Machine';
      case _idzml7vp.MachineAdding():
        return 'MachineAdding';
      case _i08xg42k.MachineAwake():
        return 'MachineAwake';
      case _irhdi6ve.MachineDrive():
        return 'MachineDrive';
      case _ii4j2dhl.MachineEvent():
        return 'MachineEvent';
      case _icbqejlz.MachineEventKind():
        return 'MachineEventKind';
      case _i2lzizib.MachineGap():
        return 'MachineGap';
      case _ifvsg2r5.MachineGroup():
        return 'MachineGroup';
      case _ittzhzmj.MachineHolder():
        return 'MachineHolder';
      case _i9zybpsg.MachineHolderKind():
        return 'MachineHolderKind';
      case _injglmo5.MachinePart():
        return 'MachinePart';
      case _izts1xe1.MachinePartKind():
        return 'MachinePartKind';
      case _izoc0qqm.MainReading():
        return 'MainReading';
      case _i6czu3bj.ProjectDisk():
        return 'ProjectDisk';
      case _ijnubevn.ProviderReadState():
        return 'ProviderReadState';
      case _inj1xnrb.ProviderReading():
        return 'ProviderReading';
      case _i1vr4tis.ProviderSubscription():
        return 'ProviderSubscription';
      case _ilb53s7p.RoomWindow():
        return 'RoomWindow';
      case _ie5ocawp.SubscriptionLimit():
        return 'SubscriptionLimit';
      case _im21a5qh.SubscriptionPlan():
        return 'SubscriptionPlan';
      case _i8oxjd3o.UsageWindow():
        return 'UsageWindow';
      case _ipmz32v8.UsageWindowKind():
        return 'UsageWindowKind';
      case _izod2o0p.WorktreeDisk():
        return 'WorktreeDisk';
      case _ilvl13mb.DraftGiven():
        return 'DraftGiven';
      case _i5h3fpey.MarkdownChange():
        return 'MarkdownChange';
      case _i4cbbxtw.MarkdownSaved():
        return 'MarkdownSaved';
      case _ig0e5iww.Page():
        return 'Page';
      case _i9jqdasl.PageEntry():
        return 'PageEntry';
      case _iepgrjnw.PageEntryKind():
        return 'PageEntryKind';
      case _ioagwrax.PageEvent():
        return 'PageEvent';
      case _i7suu64y.PageEventKind():
        return 'PageEventKind';
      case _i8dh62eg.PageFilePart():
        return 'PageFilePart';
      case _i67crfi2.PageKind():
        return 'PageKind';
      case _iev1fdm4.PageNotes():
        return 'PageNotes';
      case _i3e0tjjv.PageVersion():
        return 'PageVersion';
      case _ifc85y26.PageViewEvent():
        return 'PageViewEvent';
      case _iz9rjmps.PageViewEventKind():
        return 'PageViewEventKind';
      case _iv05v7cv.PagesStyle():
        return 'PagesStyle';
      case _ixninb5k.PagesStyleChoice():
        return 'PagesStyleChoice';
      case _idqlo371.SaveLine():
        return 'SaveLine';
      case _irn7o6bo.PairedDevice():
        return 'PairedDevice';
      case _ie08vow4.PairedPhone():
        return 'PairedPhone';
      case _iomllbds.PairedPhonesEvent():
        return 'PairedPhonesEvent';
      case _ivyil440.PairedPhonesEventKind():
        return 'PairedPhonesEventKind';
      case _iohucy14.PairingCode():
        return 'PairingCode';
      case _i5xdnp6w.PairingQr():
        return 'PairingQr';
      case _i9k9qys9.PairingStand():
        return 'PairingStand';
      case _iyyqlhox.PairingState():
        return 'PairingState';
      case _iv9l6959.PairingToken():
        return 'PairingToken';
      case _i0skrqit.PairingWay():
        return 'PairingWay';
      case _i59hgc8h.PhonePairingEvent():
        return 'PhonePairingEvent';
      case _iwtsw11s.PhonePairingEventKind():
        return 'PhonePairingEventKind';
      case _i3vc1mrf.ArtifactsEvent():
        return 'ArtifactsEvent';
      case _ild5ak9t.ArtifactsEventKind():
        return 'ArtifactsEventKind';
      case _i36s2wkv.FolderWorkKind():
        return 'FolderWorkKind';
      case _iarn4dbw.FolderWorkView():
        return 'FolderWorkView';
      case _i2wxef9x.GitHubFork():
        return 'GitHubFork';
      case _iiahb00e.Note():
        return 'Note';
      case _i2vbbbi4.NoteAuthor():
        return 'NoteAuthor';
      case _iu8v5227.NotePlace():
        return 'NotePlace';
      case _ihroa95k.NoteView():
        return 'NoteView';
      case _ibn6w34i.PostedIssue():
        return 'PostedIssue';
      case _il77500d.Project():
        return 'Project';
      case _iwzf5evk.ProjectDeletion():
        return 'ProjectDeletion';
      case _iei4gihb.ProjectEvent():
        return 'ProjectEvent';
      case _isay0ulr.ProjectEventKind():
        return 'ProjectEventKind';
      case _i4a693ae.ProjectFit():
        return 'ProjectFit';
      case _iv2p20wl.ProjectFolder():
        return 'ProjectFolder';
      case _i7jarf71.ProjectGone():
        return 'ProjectGone';
      case _ipfvovj2.ProjectNumbers():
        return 'ProjectNumbers';
      case _i2hgiy3s.ProjectNumbersEvent():
        return 'ProjectNumbersEvent';
      case _iaf5tbg4.ProjectNumbersEventKind():
        return 'ProjectNumbersEventKind';
      case _iwd98cku.ProjectPalette():
        return 'ProjectPalette';
      case _i4z6w5vh.ProjectRenaming():
        return 'ProjectRenaming';
      case _iypac0i1.ProjectStep():
        return 'ProjectStep';
      case _i9095ikn.ProjectView():
        return 'ProjectView';
      case _ind04dd7.RepositoryPulls():
        return 'RepositoryPulls';
      case _ih60ug28.Review():
        return 'Review';
      case _iky56yb7.ReviewBlame():
        return 'ReviewBlame';
      case _i4a9wbs7.ReviewBlameCommit():
        return 'ReviewBlameCommit';
      case _iy3zl9t2.ReviewBox():
        return 'ReviewBox';
      case _ilnq2her.ReviewChange():
        return 'ReviewChange';
      case _ikygpuga.ReviewChangeCommits():
        return 'ReviewChangeCommits';
      case _iedpuvyy.ReviewChangeWriters():
        return 'ReviewChangeWriters';
      case _i5ivrqxz.ReviewChanges():
        return 'ReviewChanges';
      case _igv4ia1e.ReviewCheck():
        return 'ReviewCheck';
      case _idrhgj5p.ReviewCheckEvent():
        return 'ReviewCheckEvent';
      case _iaing1gp.ReviewCheckEventKind():
        return 'ReviewCheckEventKind';
      case _iyszw5yl.ReviewCheckFound():
        return 'ReviewCheckFound';
      case _igb5iie5.ReviewCheckLine():
        return 'ReviewCheckLine';
      case _ikndn6u3.ReviewCheckLines():
        return 'ReviewCheckLines';
      case _il2zpxfo.ReviewCheckLog():
        return 'ReviewCheckLog';
      case _i1td0afn.ReviewCheckLogState():
        return 'ReviewCheckLogState';
      case _imiz2jz9.ReviewCheckMark():
        return 'ReviewCheckMark';
      case _ief3w3en.ReviewCheckOnBase():
        return 'ReviewCheckOnBase';
      case _iariqmrx.ReviewCheckStep():
        return 'ReviewCheckStep';
      case _ia62l3k7.ReviewChecks():
        return 'ReviewChecks';
      case _is4y63tk.ReviewChecksMove():
        return 'ReviewChecksMove';
      case _irpl5g74.ReviewChecksRow():
        return 'ReviewChecksRow';
      case _i2tbzsf3.ReviewChecksState():
        return 'ReviewChecksState';
      case _iv3tka8d.ReviewClose():
        return 'ReviewClose';
      case _ioo9tun8.ReviewCode():
        return 'ReviewCode';
      case _iv26w7fn.ReviewCodePart():
        return 'ReviewCodePart';
      case _ijo948zk.ReviewComing():
        return 'ReviewComing';
      case _iosy0oca.ReviewComingStep():
        return 'ReviewComingStep';
      case _i1gvg0tt.ReviewCommit():
        return 'ReviewCommit';
      case _iaz67c0f.ReviewCommitChanges():
        return 'ReviewCommitChanges';
      case _iz0152gx.ReviewCommitDiff():
        return 'ReviewCommitDiff';
      case _i0pv2k4n.ReviewEvent():
        return 'ReviewEvent';
      case _in0tt7w6.ReviewEventKind():
        return 'ReviewEventKind';
      case _idwnjs5l.ReviewFile():
        return 'ReviewFile';
      case _iafrekxi.ReviewFileStatus():
        return 'ReviewFileStatus';
      case _ifieldc2.ReviewFolder():
        return 'ReviewFolder';
      case _isdmqnj1.ReviewFolderView():
        return 'ReviewFolderView';
      case _ijb1a1bk.ReviewFoundSymbol():
        return 'ReviewFoundSymbol';
      case _iwhl2975.ReviewGitHub():
        return 'ReviewGitHub';
      case _iodztgep.ReviewGitHubComment():
        return 'ReviewGitHubComment';
      case _i9ndl5do.ReviewGitHubThread():
        return 'ReviewGitHubThread';
      case _isoojfr7.ReviewGroup():
        return 'ReviewGroup';
      case _ijdh77j4.ReviewLanded():
        return 'ReviewLanded';
      case _inq9r5xv.ReviewLine():
        return 'ReviewLine';
      case _i62g39y0.ReviewLineKind():
        return 'ReviewLineKind';
      case _iigtmeow.ReviewLines():
        return 'ReviewLines';
      case _iddtv3g7.ReviewLinked():
        return 'ReviewLinked';
      case _i98s306x.ReviewMark():
        return 'ReviewMark';
      case _i106tj0i.ReviewNoteCommits():
        return 'ReviewNoteCommits';
      case _i2g2h1sv.ReviewNoteLines():
        return 'ReviewNoteLines';
      case _i7dhy9d6.ReviewPartMark():
        return 'ReviewPartMark';
      case _ihcdp5m2.ReviewPending():
        return 'ReviewPending';
      case _isnhsa2j.ReviewPicture():
        return 'ReviewPicture';
      case _iuio2prm.ReviewPlace():
        return 'ReviewPlace';
      case _ip563wxo.ReviewPostComment():
        return 'ReviewPostComment';
      case _iitm34dz.ReviewPostReply():
        return 'ReviewPostReply';
      case _irp4dsap.ReviewPostReview():
        return 'ReviewPostReview';
      case _iyoi8x4p.ReviewPostSheet():
        return 'ReviewPostSheet';
      case _ij9cqlgd.ReviewPosted():
        return 'ReviewPosted';
      case _irta6286.ReviewPull():
        return 'ReviewPull';
      case _i7vyolpv.ReviewPush():
        return 'ReviewPush';
      case _ip6qijdd.ReviewPushView():
        return 'ReviewPushView';
      case _ihqrywpl.ReviewRow():
        return 'ReviewRow';
      case _ib4pe2cb.ReviewSeen():
        return 'ReviewSeen';
      case _iwnzkj03.ReviewSide():
        return 'ReviewSide';
      case _i7mhcepg.ReviewSize():
        return 'ReviewSize';
      case _ighdrvox.ReviewSource():
        return 'ReviewSource';
      case _ijvy3j7o.ReviewState():
        return 'ReviewState';
      case _ix3m44kx.ReviewStateMove():
        return 'ReviewStateMove';
      case _iz4mag5x.ReviewSymbol():
        return 'ReviewSymbol';
      case _i7lak8g6.ReviewSymbolPlace():
        return 'ReviewSymbolPlace';
      case _in6dn2md.ReviewSymbolUse():
        return 'ReviewSymbolUse';
      case _ikcajcoq.ReviewTalk():
        return 'ReviewTalk';
      case _i6hd6g3u.ReviewTalkKind():
        return 'ReviewTalkKind';
      case _io2u0b8o.ReviewTalkState():
        return 'ReviewTalkState';
      case _ihod9vqr.ReviewTestCall():
        return 'ReviewTestCall';
      case _iunv6nh4.ReviewTestFile():
        return 'ReviewTestFile';
      case _i2xm3gm4.ReviewTestKind():
        return 'ReviewTestKind';
      case _irvzzkm7.ReviewTestStatus():
        return 'ReviewTestStatus';
      case _isxffccd.ReviewTestWord():
        return 'ReviewTestWord';
      case _ile0005j.ReviewTestWordChange():
        return 'ReviewTestWordChange';
      case _i76fs1b8.ReviewTests():
        return 'ReviewTests';
      case _i3vt4tuk.ReviewText():
        return 'ReviewText';
      case _igzuigd5.ReviewToken():
        return 'ReviewToken';
      case _iqz0giyj.ReviewTokenKind():
        return 'ReviewTokenKind';
      case _i4zj4y19.ReviewUnit():
        return 'ReviewUnit';
      case _if1pg745.ReviewUnitView():
        return 'ReviewUnitView';
      case _ig2kz3v8.ReviewVerdict():
        return 'ReviewVerdict';
      case _i5q8ky6w.ReviewView():
        return 'ReviewView';
      case _ivdy8d6a.ReviewViewMove():
        return 'ReviewViewMove';
      case _ikmk48kv.ReviewedCommit():
        return 'ReviewedCommit';
      case _i2sw5gxi.WorkEvent():
        return 'WorkEvent';
      case _ipltfs0v.WorkEventKind():
        return 'WorkEventKind';
      case _i0cgvr4e.WorkFolder():
        return 'WorkFolder';
      case _iuzxgfz6.WorkKept():
        return 'WorkKept';
      case _idrp07bl.WorkRow():
        return 'WorkRow';
      case _ihwt9qy5.WorkRowKind():
        return 'WorkRowKind';
      case _ihuhsxmx.WorkUnit():
        return 'WorkUnit';
      case _ik7i5y50.WorkWaits():
        return 'WorkWaits';
      case _i06nx1t9.AgentRole():
        return 'AgentRole';
      case _iqirpgzr.RoleTemplate():
        return 'RoleTemplate';
      case _izxbl2c5.RolesEvent():
        return 'RolesEvent';
      case _ic1p970h.RolesEventKind():
        return 'RolesEventKind';
      case _iwi6nf2z.StartsFresh():
        return 'StartsFresh';
      case _ipqpvh1p.TeamTemplate():
        return 'TeamTemplate';
      case _ie4w1wxq.TeamTemplateAgent():
        return 'TeamTemplateAgent';
      case _ilkcx22a.TemplatePlace():
        return 'TemplatePlace';
      case _i30gpul7.Routine():
        return 'Routine';
      case _ixiauzou.RoutineLine():
        return 'RoutineLine';
      case _ixypgg50.RoutineMove():
        return 'RoutineMove';
      case _i4pf9mwz.RoutineStep():
        return 'RoutineStep';
      case _i5u5ef5q.RoutinesEvent():
        return 'RoutinesEvent';
      case _ifvgpy0l.RoutinesEventKind():
        return 'RoutinesEventKind';
      case _iqhsauip.RowNumber():
        return 'RowNumber';
      case _im7gcnvy.RuleRow():
        return 'RuleRow';
      case _i23eiuma.RuleRowStatus():
        return 'RuleRowStatus';
      case _ikipbbku.StarAsk():
        return 'StarAsk';
      case _iblpr2fo.StarOutcome():
        return 'StarOutcome';
      case _i2nxs1bk.EarlierUnits():
        return 'EarlierUnits';
      case _inzkjam3.StateBlock():
        return 'StateBlock';
      case _ifyec8zy.StateBlockView():
        return 'StateBlockView';
      case _i71jmoo3.StateClosed():
        return 'StateClosed';
      case _idev2tsj.StateEntry():
        return 'StateEntry';
      case _isgup22x.StateEntryKind():
        return 'StateEntryKind';
      case _i9qqlyrr.StateEvent():
        return 'StateEvent';
      case _iupfs36u.StateEventKind():
        return 'StateEventKind';
      case _i5nkautg.StateItemKind():
        return 'StateItemKind';
      case _i3mw7z9o.StateLand():
        return 'StateLand';
      case _ih6sh00x.StateLandUnit():
        return 'StateLandUnit';
      case _ia1gwqkw.StateLine():
        return 'StateLine';
      case _ikcg568c.StateMember():
        return 'StateMember';
      case _inwk0r1c.StateNews():
        return 'StateNews';
      case _im4r3kpx.StateOpen():
        return 'StateOpen';
      case _irrpryll.StateSeen():
        return 'StateSeen';
      case _i87ijajv.StateUnit():
        return 'StateUnit';
      case _iwhaw9mb.StateWait():
        return 'StateWait';
      case _ik0xk59v.HouseLine():
        return 'HouseLine';
      case _iijholvw.MemberAsk():
        return 'MemberAsk';
      case _i6x84fa7.TeamMember():
        return 'TeamMember';
      case _iz3ib3zs.TeamMemberView():
        return 'TeamMemberView';
      case _ifonk1qt.ChatTerminal():
        return 'ChatTerminal';
      case _i7usbpmn.TerminalsEvent():
        return 'TerminalsEvent';
      case _i1nm3kow.TerminalsEventKind():
        return 'TerminalsEventKind';
      case _i57mmuz2.ChatThread():
        return 'ChatThread';
      case _ioe601xb.QuotedWords():
        return 'QuotedWords';
      case _ibld1vu0.ThreadEvent():
        return 'ThreadEvent';
      case _i5eujt25.ThreadEventKind():
        return 'ThreadEventKind';
      case _iyrddyu2.ThreadSpan():
        return 'ThreadSpan';
      case _i1ay4d2v.ThreadSpanKind():
        return 'ThreadSpanKind';
      case _i5xifqr2.ScrollStretch():
        return 'ScrollStretch';
      case _ifo5fqqg.ScrolledView():
        return 'ScrolledView';
      case _ikgd41hb.SheetOver():
        return 'SheetOver';
      case _ihhxzbxh.AgentSwitch():
        return 'AgentSwitch';
      case _i8luflfn.ArtifactLink():
        return 'ArtifactLink';
      case _i9o1x8ky.ChatItem():
        return 'ChatItem';
      case _isft1r15.ChatItemKind():
        return 'ChatItemKind';
      case _i2iyzbpy.ChatLink():
        return 'ChatLink';
      case _itw8g5u8.ChatLinks():
        return 'ChatLinks';
      case _i1d613q3.ChatMap():
        return 'ChatMap';
      case _imp8ll7y.ChatPage():
        return 'ChatPage';
      case _i2omzmyl.ChatPageLead():
        return 'ChatPageLead';
      case _i6c78sgh.ChatTranscript():
        return 'ChatTranscript';
      case _it4fccl7.CompactionCause():
        return 'CompactionCause';
      case _ihk4ayx9.GoalActor():
        return 'GoalActor';
      case _is5wx3kk.GoalLine():
        return 'GoalLine';
      case _iac4ir0q.GoalStep():
        return 'GoalStep';
      case _iu1cflst.HeldWords():
        return 'HeldWords';
      case _iwjhxx40.KeptScan():
        return 'KeptScan';
      case _i6lvuti1.LostConnectionEnd():
        return 'LostConnectionEnd';
      case _iv0tgx7g.LostConnectionLine():
        return 'LostConnectionLine';
      case _i5wtag5m.MapDay():
        return 'MapDay';
      case _i39r3be9.MapStretch():
        return 'MapStretch';
      case _izp3iumo.ScannedCall():
        return 'ScannedCall';
      case _imas31zy.ScannedCommand():
        return 'ScannedCommand';
      case _iccn6c22.ScannedRun():
        return 'ScannedRun';
      case _ie49zq19.ScannedRuns():
        return 'ScannedRuns';
      case _ix3g5ccn.ScannedScript():
        return 'ScannedScript';
      case _iv1p218m.ScannedSkill():
        return 'ScannedSkill';
      case _i47bjhfp.ScannedWake():
        return 'ScannedWake';
      case _iyno4158.StopLine():
        return 'StopLine';
      case _i9oje0rk.SubscriptionLine():
        return 'SubscriptionLine';
      case _ix9yl91h.ToolKind():
        return 'ToolKind';
      case _ilp7x3uj.TranscriptPart():
        return 'TranscriptPart';
      case _igor8ojn.LandEntry():
        return 'LandEntry';
      case _iab2orfa.LandEntryIndex():
        return 'LandEntryIndex';
      case _ie1tql5m.LandFlake():
        return 'LandFlake';
      case _imflvbqj.LandPart():
        return 'LandPart';
      case _i5xd60fo.LandPhase():
        return 'LandPhase';
      case _io7bxb8w.LandPlace():
        return 'LandPlace';
      case _i15z8yln.LandPullRequest():
        return 'LandPullRequest';
      case _isncf82w.LandRemade():
        return 'LandRemade';
      case _ivp2r9oe.NightlyRun():
        return 'NightlyRun';
      case _i3jseyln.TeamUnit():
        return 'TeamUnit';
      case _ix6kcl5o.UnitLand():
        return 'UnitLand';
      case _ij5p11qa.UnitLine():
        return 'UnitLine';
      case _i2ojpafs.UnitPullRequest():
        return 'UnitPullRequest';
      case _ifp8tk3f.UnitStatus():
        return 'UnitStatus';
      case _ilhkkugp.UnitStep():
        return 'UnitStep';
      case _ixpy1uf2.UnitStepKind():
        return 'UnitStepKind';
      case _i2h80x4f.UnitTry():
        return 'UnitTry';
      case _ii8dchqw.UnreadCause():
        return 'UnreadCause';
      case _ixdf9z7o.WakeAsk():
        return 'WakeAsk';
      case _ikwwsa28.WakeKind():
        return 'WakeKind';
    }
    className = _isp.Protocol().getClassNameForObject(data);
    if (className != null) {
      return className.contains('.') ? className : 'serverpod.$className';
    }
    return null;
  }

  @override
  dynamic deserializeByClassName(Map<String, dynamic> data) {
    var dataClassName = data['className'];
    if (dataClassName is! String) {
      return super.deserializeByClassName(data);
    }
    if (dataClassName == 'MachinePlan') {
      return deserialize<_imtqc230.MachinePlan>(data['data']);
    }
    if (dataClassName == 'MachinePlanName') {
      return deserialize<_imtqc230.MachinePlanName>(data['data']);
    }
    if (dataClassName == 'MachinePlanCycle') {
      return deserialize<_imtqc230.MachinePlanCycle>(data['data']);
    }
    if (dataClassName == 'SiteLinkPage') {
      return deserialize<_imtqc230.SiteLinkPage>(data['data']);
    }
    if (dataClassName == 'RuddrAccount') {
      return deserialize<_irb0gbfv.RuddrAccount>(data['data']);
    }
    if (dataClassName == 'RuddrAccountStage') {
      return deserialize<_id8disx5.RuddrAccountStage>(data['data']);
    }
    if (dataClassName == 'RuddrPrice') {
      return deserialize<_i7trc162.RuddrPrice>(data['data']);
    }
    if (dataClassName == 'AgentCan') {
      return deserialize<_ifg6cgrg.AgentCan>(data['data']);
    }
    if (dataClassName == 'AgentDescriptor') {
      return deserialize<_i4bf1f4d.AgentDescriptor>(data['data']);
    }
    if (dataClassName == 'AgentErrorKind') {
      return deserialize<_itog65rr.AgentErrorKind>(data['data']);
    }
    if (dataClassName == 'AgentException') {
      return deserialize<_i5njomxk.AgentException>(data['data']);
    }
    if (dataClassName == 'AgentKind') {
      return deserialize<_izkpm8ig.AgentKind>(data['data']);
    }
    if (dataClassName == 'AgentLog') {
      return deserialize<_ijrovelc.AgentLog>(data['data']);
    }
    if (dataClassName == 'AgentModels') {
      return deserialize<_ii2fywgk.AgentModels>(data['data']);
    }
    if (dataClassName == 'AgentSession') {
      return deserialize<_iy8n6kxv.AgentSession>(data['data']);
    }
    if (dataClassName == 'AgentShortcut') {
      return deserialize<_iny3obup.AgentShortcut>(data['data']);
    }
    if (dataClassName == 'AgentState') {
      return deserialize<_iqpmy2uf.AgentState>(data['data']);
    }
    if (dataClassName == 'AgentStatusView') {
      return deserialize<_i78drb9x.AgentStatusView>(data['data']);
    }
    if (dataClassName == 'AgentStop') {
      return deserialize<_iezswjo8.AgentStop>(data['data']);
    }
    if (dataClassName == 'AgentView') {
      return deserialize<_i7toboks.AgentView>(data['data']);
    }
    if (dataClassName == 'ApprovalRequest') {
      return deserialize<_ivp3ei8d.ApprovalRequest>(data['data']);
    }
    if (dataClassName == 'BringInOutcome') {
      return deserialize<_ixn6xgka.BringInOutcome>(data['data']);
    }
    if (dataClassName == 'BringInResult') {
      return deserialize<_i1cj2i24.BringInResult>(data['data']);
    }
    if (dataClassName == 'BringInStart') {
      return deserialize<_iperzs8b.BringInStart>(data['data']);
    }
    if (dataClassName == 'ChatColumnsBefore') {
      return deserialize<_it0ouhcs.ChatColumnsBefore>(data['data']);
    }
    if (dataClassName == 'ChatFresh') {
      return deserialize<_iuz2xkt3.ChatFresh>(data['data']);
    }
    if (dataClassName == 'ChatHandover') {
      return deserialize<_icduexa0.ChatHandover>(data['data']);
    }
    if (dataClassName == 'ChatLostConnection') {
      return deserialize<_i77r6q13.ChatLostConnection>(data['data']);
    }
    if (dataClassName == 'ChatPause') {
      return deserialize<_iz0ttvim.ChatPause>(data['data']);
    }
    if (dataClassName == 'ChatPick') {
      return deserialize<_iz6dwt1j.ChatPick>(data['data']);
    }
    if (dataClassName == 'ChatShortcuts') {
      return deserialize<_io1ypd1q.ChatShortcuts>(data['data']);
    }
    if (dataClassName == 'ChatStop') {
      return deserialize<_ib3gbhvt.ChatStop>(data['data']);
    }
    if (dataClassName == 'ChatSwitch') {
      return deserialize<_iid90cel.ChatSwitch>(data['data']);
    }
    if (dataClassName == 'ComingIn') {
      return deserialize<_if6fjrzg.ComingIn>(data['data']);
    }
    if (dataClassName == 'FleetEvent') {
      return deserialize<_i05vqdbu.FleetEvent>(data['data']);
    }
    if (dataClassName == 'FleetEventKind') {
      return deserialize<_ibwbjfb4.FleetEventKind>(data['data']);
    }
    if (dataClassName == 'FoundAgent') {
      return deserialize<_iz8imw26.FoundAgent>(data['data']);
    }
    if (dataClassName == 'FoundEvent') {
      return deserialize<_ie1wktu8.FoundEvent>(data['data']);
    }
    if (dataClassName == 'FoundEventKind') {
      return deserialize<_i64l1ltz.FoundEventKind>(data['data']);
    }
    if (dataClassName == 'FoundPlace') {
      return deserialize<_if64mspp.FoundPlace>(data['data']);
    }
    if (dataClassName == 'FoundRepository') {
      return deserialize<_iy34ghes.FoundRepository>(data['data']);
    }
    if (dataClassName == 'FoundVia') {
      return deserialize<_i3bp1x15.FoundVia>(data['data']);
    }
    if (dataClassName == 'HeldDequeue') {
      return deserialize<_iwdp4nuo.HeldDequeue>(data['data']);
    }
    if (dataClassName == 'HeldMessage') {
      return deserialize<_izmubjjy.HeldMessage>(data['data']);
    }
    if (dataClassName == 'HeldState') {
      return deserialize<_iphg2u0l.HeldState>(data['data']);
    }
    if (dataClassName == 'LaunchRequest') {
      return deserialize<_i6r409nh.LaunchRequest>(data['data']);
    }
    if (dataClassName == 'ListedAgentModel') {
      return deserialize<_ieu4puon.ListedAgentModel>(data['data']);
    }
    if (dataClassName == 'MessageChip') {
      return deserialize<_iiw4xunc.MessageChip>(data['data']);
    }
    if (dataClassName == 'MessageChipKind') {
      return deserialize<_iq186e3t.MessageChipKind>(data['data']);
    }
    if (dataClassName == 'NextAgent') {
      return deserialize<_i97kj96s.NextAgent>(data['data']);
    }
    if (dataClassName == 'PulledMessage') {
      return deserialize<_ig6ufwoh.PulledMessage>(data['data']);
    }
    if (dataClassName == 'PulledMessages') {
      return deserialize<_ivy343fl.PulledMessages>(data['data']);
    }
    if (dataClassName == 'RunsOn') {
      return deserialize<_i57yxfei.RunsOn>(data['data']);
    }
    if (dataClassName == 'SendFate') {
      return deserialize<_iwyenrhc.SendFate>(data['data']);
    }
    if (dataClassName == 'SendFateKind') {
      return deserialize<_i1on0z1k.SendFateKind>(data['data']);
    }
    if (dataClassName == 'SentMessage') {
      return deserialize<_i74gh3uf.SentMessage>(data['data']);
    }
    if (dataClassName == 'SessionDefault') {
      return deserialize<_igpz21nt.SessionDefault>(data['data']);
    }
    if (dataClassName == 'SessionState') {
      return deserialize<_id82vc12.SessionState>(data['data']);
    }
    if (dataClassName == 'ShortcutKind') {
      return deserialize<_imtaw5iu.ShortcutKind>(data['data']);
    }
    if (dataClassName == 'ShortcutSource') {
      return deserialize<_iwv41k9o.ShortcutSource>(data['data']);
    }
    if (dataClassName == 'ShortcutsEvent') {
      return deserialize<_ib99fkpd.ShortcutsEvent>(data['data']);
    }
    if (dataClassName == 'ShortcutsEventKind') {
      return deserialize<_iqeuq346.ShortcutsEventKind>(data['data']);
    }
    if (dataClassName == 'TakenCall') {
      return deserialize<_i4ot0f9d.TakenCall>(data['data']);
    }
    if (dataClassName == 'TerminalEvent') {
      return deserialize<_isqvmmse.TerminalEvent>(data['data']);
    }
    if (dataClassName == 'TerminalEventKind') {
      return deserialize<_ita8ab23.TerminalEventKind>(data['data']);
    }
    if (dataClassName == 'TerminalView') {
      return deserialize<_i1klqora.TerminalView>(data['data']);
    }
    if (dataClassName == 'TerminalViewKind') {
      return deserialize<_i8fkuv63.TerminalViewKind>(data['data']);
    }
    if (dataClassName == 'VersionMove') {
      return deserialize<_iwng0ffk.VersionMove>(data['data']);
    }
    if (dataClassName == 'ApprovalAnswer') {
      return deserialize<_ie44jpe2.ApprovalAnswer>(data['data']);
    }
    if (dataClassName == 'ApprovalEnd') {
      return deserialize<_ip0cqfke.ApprovalEnd>(data['data']);
    }
    if (dataClassName == 'ApprovalKind') {
      return deserialize<_i3i9x6ws.ApprovalKind>(data['data']);
    }
    if (dataClassName == 'ApprovalLine') {
      return deserialize<_i8sno6ia.ApprovalLine>(data['data']);
    }
    if (dataClassName == 'ApprovalOutcome') {
      return deserialize<_idbe0abd.ApprovalOutcome>(data['data']);
    }
    if (dataClassName == 'AppPlace') {
      return deserialize<_i6b87oad.AppPlace>(data['data']);
    }
    if (dataClassName == 'Call') {
      return deserialize<_ik0dxo2n.Call>(data['data']);
    }
    if (dataClassName == 'CallEvent') {
      return deserialize<_inflqq9d.CallEvent>(data['data']);
    }
    if (dataClassName == 'CallEventKind') {
      return deserialize<_ijwqrzzu.CallEventKind>(data['data']);
    }
    if (dataClassName == 'CallNamed') {
      return deserialize<_iao5ak7z.CallNamed>(data['data']);
    }
    if (dataClassName == 'CallShow') {
      return deserialize<_iskhtoa7.CallShow>(data['data']);
    }
    if (dataClassName == 'CallSince') {
      return deserialize<_iltlxgot.CallSince>(data['data']);
    }
    if (dataClassName == 'CallType') {
      return deserialize<_ihlx01hx.CallType>(data['data']);
    }
    if (dataClassName == 'CallView') {
      return deserialize<_ir29q5nd.CallView>(data['data']);
    }
    if (dataClassName == 'Device') {
      return deserialize<_iecu561z.Device>(data['data']);
    }
    if (dataClassName == 'DevicePlatform') {
      return deserialize<_ibbp572x.DevicePlatform>(data['data']);
    }
    if (dataClassName == 'ServerChange') {
      return deserialize<_ir1itzfs.ServerChange>(data['data']);
    }
    if (dataClassName == 'ServerChanges') {
      return deserialize<_i8u3euam.ServerChanges>(data['data']);
    }
    if (dataClassName == 'BackgroundRun') {
      return deserialize<_io54afi8.BackgroundRun>(data['data']);
    }
    if (dataClassName == 'BackgroundRunKind') {
      return deserialize<_i8ztw3dw.BackgroundRunKind>(data['data']);
    }
    if (dataClassName == 'BoxDraft') {
      return deserialize<_ij2ub1xr.BoxDraft>(data['data']);
    }
    if (dataClassName == 'CallRun') {
      return deserialize<_i7rtsbcx.CallRun>(data['data']);
    }
    if (dataClassName == 'Chat') {
      return deserialize<_i9taiusw.Chat>(data['data']);
    }
    if (dataClassName == 'ChatDraft') {
      return deserialize<_iuegxogr.ChatDraft>(data['data']);
    }
    if (dataClassName == 'ChatEvent') {
      return deserialize<_ixhji1eo.ChatEvent>(data['data']);
    }
    if (dataClassName == 'ChatEventKind') {
      return deserialize<_ieicy4bv.ChatEventKind>(data['data']);
    }
    if (dataClassName == 'ChatFound') {
      return deserialize<_ipenmzk2.ChatFound>(data['data']);
    }
    if (dataClassName == 'ChatFoundItem') {
      return deserialize<_io99hmrj.ChatFoundItem>(data['data']);
    }
    if (dataClassName == 'ChatFoundKind') {
      return deserialize<_iaxqba9r.ChatFoundKind>(data['data']);
    }
    if (dataClassName == 'ChatFoundMark') {
      return deserialize<_it7kkm31.ChatFoundMark>(data['data']);
    }
    if (dataClassName == 'ChatImage') {
      return deserialize<_i1ptz1t8.ChatImage>(data['data']);
    }
    if (dataClassName == 'ChatIssue') {
      return deserialize<_i8quhv57.ChatIssue>(data['data']);
    }
    if (dataClassName == 'ChatListEvent') {
      return deserialize<_i7aowtra.ChatListEvent>(data['data']);
    }
    if (dataClassName == 'ChatListEventKind') {
      return deserialize<_isty8tfh.ChatListEventKind>(data['data']);
    }
    if (dataClassName == 'ChatListRow') {
      return deserialize<_id8excqf.ChatListRow>(data['data']);
    }
    if (dataClassName == 'ChatOn') {
      return deserialize<_ix5id5zz.ChatOn>(data['data']);
    }
    if (dataClassName == 'ChatOnKept') {
      return deserialize<_icq36fic.ChatOnKept>(data['data']);
    }
    if (dataClassName == 'ChatPull') {
      return deserialize<_iobie2lg.ChatPull>(data['data']);
    }
    if (dataClassName == 'ChatRowRead') {
      return deserialize<_i3s4ensb.ChatRowRead>(data['data']);
    }
    if (dataClassName == 'ChatSaid') {
      return deserialize<_i3e20nyr.ChatSaid>(data['data']);
    }
    if (dataClassName == 'ChatStep') {
      return deserialize<_iwcvrgwu.ChatStep>(data['data']);
    }
    if (dataClassName == 'ChatStepKind') {
      return deserialize<_ituiopa6.ChatStepKind>(data['data']);
    }
    if (dataClassName == 'ChatUnit') {
      return deserialize<_iw0jtppu.ChatUnit>(data['data']);
    }
    if (dataClassName == 'ChatsFound') {
      return deserialize<_ifxh7pdw.ChatsFound>(data['data']);
    }
    if (dataClassName == 'CommandPrinted') {
      return deserialize<_ibibs95h.CommandPrinted>(data['data']);
    }
    if (dataClassName == 'Compaction') {
      return deserialize<_iyntk669.Compaction>(data['data']);
    }
    if (dataClassName == 'DraftImage') {
      return deserialize<_i6ydh8df.DraftImage>(data['data']);
    }
    if (dataClassName == 'DraftPlace') {
      return deserialize<_iab5fkgq.DraftPlace>(data['data']);
    }
    if (dataClassName == 'DraftPlaceKind') {
      return deserialize<_i9fj9wtv.DraftPlaceKind>(data['data']);
    }
    if (dataClassName == 'DraftWrite') {
      return deserialize<_ismtyfze.DraftWrite>(data['data']);
    }
    if (dataClassName == 'DraftsEvent') {
      return deserialize<_iu3d8b2d.DraftsEvent>(data['data']);
    }
    if (dataClassName == 'DraftsEventKind') {
      return deserialize<_ifae4h55.DraftsEventKind>(data['data']);
    }
    if (dataClassName == 'Interruption') {
      return deserialize<_iqz4l3vb.Interruption>(data['data']);
    }
    if (dataClassName == 'InterruptionCause') {
      return deserialize<_i5jtqp51.InterruptionCause>(data['data']);
    }
    if (dataClassName == 'LimitWait') {
      return deserialize<_ilux1cnk.LimitWait>(data['data']);
    }
    if (dataClassName == 'MetGoal') {
      return deserialize<_iff9ewbf.MetGoal>(data['data']);
    }
    if (dataClassName == 'ChatDecision') {
      return deserialize<_i2qdaurv.ChatDecision>(data['data']);
    }
    if (dataClassName == 'ChatDecisionMove') {
      return deserialize<_i9c939uf.ChatDecisionMove>(data['data']);
    }
    if (dataClassName == 'ChatGoal') {
      return deserialize<_i6is0m13.ChatGoal>(data['data']);
    }
    if (dataClassName == 'ChatGoalState') {
      return deserialize<_i9casiav.ChatGoalState>(data['data']);
    }
    if (dataClassName == 'ChatHistory') {
      return deserialize<_imhwqpuy.ChatHistory>(data['data']);
    }
    if (dataClassName == 'ChatLoop') {
      return deserialize<_ivzap185.ChatLoop>(data['data']);
    }
    if (dataClassName == 'ChatModel') {
      return deserialize<_iea9m5pi.ChatModel>(data['data']);
    }
    if (dataClassName == 'ChatModelEvent') {
      return deserialize<_iha5vow1.ChatModelEvent>(data['data']);
    }
    if (dataClassName == 'ChatModelEventKind') {
      return deserialize<_i1ryuxsg.ChatModelEventKind>(data['data']);
    }
    if (dataClassName == 'ChatModelPart') {
      return deserialize<_ia7fzy07.ChatModelPart>(data['data']);
    }
    if (dataClassName == 'ChatPageMove') {
      return deserialize<_iqgmjyex.ChatPageMove>(data['data']);
    }
    if (dataClassName == 'ChatPageState') {
      return deserialize<_itdwluik.ChatPageState>(data['data']);
    }
    if (dataClassName == 'ChatReview') {
      return deserialize<_i2ohblrl.ChatReview>(data['data']);
    }
    if (dataClassName == 'ChatState') {
      return deserialize<_its2m41i.ChatState>(data['data']);
    }
    if (dataClassName == 'ChatTurn') {
      return deserialize<_i8xqkqti.ChatTurn>(data['data']);
    }
    if (dataClassName == 'ChatView') {
      return deserialize<_iaxv24bf.ChatView>(data['data']);
    }
    if (dataClassName == 'GoalAction') {
      return deserialize<_itjlei9x.GoalAction>(data['data']);
    }
    if (dataClassName == 'HeldChat') {
      return deserialize<_indnx6qs.HeldChat>(data['data']);
    }
    if (dataClassName == 'NewChatDraft') {
      return deserialize<_ihhfu33b.NewChatDraft>(data['data']);
    }
    if (dataClassName == 'PauseAllChoice') {
      return deserialize<_i4jwxyjx.PauseAllChoice>(data['data']);
    }
    if (dataClassName == 'PauseAllTold') {
      return deserialize<_i3ex02kt.PauseAllTold>(data['data']);
    }
    if (dataClassName == 'PickPhase') {
      return deserialize<_i1pnxl6t.PickPhase>(data['data']);
    }
    if (dataClassName == 'PictureUp') {
      return deserialize<_ig0cowym.PictureUp>(data['data']);
    }
    if (dataClassName == 'PlaceDraft') {
      return deserialize<_imlcyme6.PlaceDraft>(data['data']);
    }
    if (dataClassName == 'RunEnd') {
      return deserialize<_ip2hzpxc.RunEnd>(data['data']);
    }
    if (dataClassName == 'RunEnding') {
      return deserialize<_is067kxn.RunEnding>(data['data']);
    }
    if (dataClassName == 'RunRecord') {
      return deserialize<_ix11dsu8.RunRecord>(data['data']);
    }
    if (dataClassName == 'StagedMessage') {
      return deserialize<_iqgrgmcy.StagedMessage>(data['data']);
    }
    if (dataClassName == 'SubagentAt') {
      return deserialize<_i33tzfai.SubagentAt>(data['data']);
    }
    if (dataClassName == 'SubagentEvent') {
      return deserialize<_ilj8u1ii.SubagentEvent>(data['data']);
    }
    if (dataClassName == 'SubagentRun') {
      return deserialize<_ivdw3prz.SubagentRun>(data['data']);
    }
    if (dataClassName == 'SubagentsNow') {
      return deserialize<_i9qy1uxo.SubagentsNow>(data['data']);
    }
    if (dataClassName == 'TakenRole') {
      return deserialize<_igyhimbz.TakenRole>(data['data']);
    }
    if (dataClassName == 'TranscriptMark') {
      return deserialize<_ihldb9t7.TranscriptMark>(data['data']);
    }
    if (dataClassName == 'AnsweredThread') {
      return deserialize<_i2wdaqwy.AnsweredThread>(data['data']);
    }
    if (dataClassName == 'AnsweredThreadKind') {
      return deserialize<_ifofaywz.AnsweredThreadKind>(data['data']);
    }
    if (dataClassName == 'CaptureSize') {
      return deserialize<_i0am9l1y.CaptureSize>(data['data']);
    }
    if (dataClassName == 'CheckAnswer') {
      return deserialize<_ijr8bnqw.CheckAnswer>(data['data']);
    }
    if (dataClassName == 'Decision') {
      return deserialize<_ismbzuvx.Decision>(data['data']);
    }
    if (dataClassName == 'DecisionBlock') {
      return deserialize<_idadqy53.DecisionBlock>(data['data']);
    }
    if (dataClassName == 'DecisionCode') {
      return deserialize<_ixxvjhbd.DecisionCode>(data['data']);
    }
    if (dataClassName == 'DecisionCommit') {
      return deserialize<_i2g96knl.DecisionCommit>(data['data']);
    }
    if (dataClassName == 'DecisionEntry') {
      return deserialize<_iir6lv4h.DecisionEntry>(data['data']);
    }
    if (dataClassName == 'DecisionEntryKind') {
      return deserialize<_i26xl887.DecisionEntryKind>(data['data']);
    }
    if (dataClassName == 'DecisionEvent') {
      return deserialize<_ivrwypui.DecisionEvent>(data['data']);
    }
    if (dataClassName == 'DecisionEventKind') {
      return deserialize<_ibfjdagy.DecisionEventKind>(data['data']);
    }
    if (dataClassName == 'DecisionKind') {
      return deserialize<_i5b3eafs.DecisionKind>(data['data']);
    }
    if (dataClassName == 'DecisionMatch') {
      return deserialize<_ilqih05k.DecisionMatch>(data['data']);
    }
    if (dataClassName == 'DecisionState') {
      return deserialize<_i5pq6poa.DecisionState>(data['data']);
    }
    if (dataClassName == 'DecisionVersion') {
      return deserialize<_iirggyxv.DecisionVersion>(data['data']);
    }
    if (dataClassName == 'DecisionViewEvent') {
      return deserialize<_i3fmutsc.DecisionViewEvent>(data['data']);
    }
    if (dataClassName == 'DecisionViewEventKind') {
      return deserialize<_iouhbuty.DecisionViewEventKind>(data['data']);
    }
    if (dataClassName == 'DecisionWaitsOn') {
      return deserialize<_irdy6fkq.DecisionWaitsOn>(data['data']);
    }
    if (dataClassName == 'MatchedIn') {
      return deserialize<_iraho4mw.MatchedIn>(data['data']);
    }
    if (dataClassName == 'SaidDay') {
      return deserialize<_iajc5uk8.SaidDay>(data['data']);
    }
    if (dataClassName == 'TitledOption') {
      return deserialize<_iwvx0u37.TitledOption>(data['data']);
    }
    if (dataClassName == 'AnswerReportOutcome') {
      return deserialize<_iigzgt1p.AnswerReportOutcome>(data['data']);
    }
    if (dataClassName == 'AnsweredWrong') {
      return deserialize<_i8k3z77e.AnsweredWrong>(data['data']);
    }
    if (dataClassName == 'FilesCode') {
      return deserialize<_ieftgd7d.FilesCode>(data['data']);
    }
    if (dataClassName == 'FilesEntry') {
      return deserialize<_i281yib3.FilesEntry>(data['data']);
    }
    if (dataClassName == 'FilesFile') {
      return deserialize<_i6xq80ku.FilesFile>(data['data']);
    }
    if (dataClassName == 'FilesFileEvent') {
      return deserialize<_ieq95g12.FilesFileEvent>(data['data']);
    }
    if (dataClassName == 'FilesFileEventKind') {
      return deserialize<_iqr66206.FilesFileEventKind>(data['data']);
    }
    if (dataClassName == 'FilesLinked') {
      return deserialize<_ipwg6cop.FilesLinked>(data['data']);
    }
    if (dataClassName == 'FilesMatch') {
      return deserialize<_ip6ybbfe.FilesMatch>(data['data']);
    }
    if (dataClassName == 'FilesMatches') {
      return deserialize<_i6qlacaj.FilesMatches>(data['data']);
    }
    if (dataClassName == 'FilesNames') {
      return deserialize<_ihh0h2cs.FilesNames>(data['data']);
    }
    if (dataClassName == 'FilesNoteLines') {
      return deserialize<_iimcudou.FilesNoteLines>(data['data']);
    }
    if (dataClassName == 'FilesNoted') {
      return deserialize<_i0tfx8nw.FilesNoted>(data['data']);
    }
    if (dataClassName == 'FilesTreeEvent') {
      return deserialize<_ifv2531e.FilesTreeEvent>(data['data']);
    }
    if (dataClassName == 'FilesTreeEventKind') {
      return deserialize<_imzs5doi.FilesTreeEventKind>(data['data']);
    }
    if (dataClassName == 'FilesWorktree') {
      return deserialize<_iqjan5kk.FilesWorktree>(data['data']);
    }
    if (dataClassName == 'FilesWorktreeKind') {
      return deserialize<_iebu9ehu.FilesWorktreeKind>(data['data']);
    }
    if (dataClassName == 'NamedFile') {
      return deserialize<_irrqoiq9.NamedFile>(data['data']);
    }
    if (dataClassName == 'NamedPlace') {
      return deserialize<_ixohv655.NamedPlace>(data['data']);
    }
    if (dataClassName == 'NamedText') {
      return deserialize<_i36rypl6.NamedText>(data['data']);
    }
    if (dataClassName == 'RoutineCallsTimeCameModel') {
      return deserialize<_in92y96k.RoutineCallsTimeCameModel>(data['data']);
    }
    if (dataClassName == 'Collaborator') {
      return deserialize<_i7qm067u.Collaborator>(data['data']);
    }
    if (dataClassName == 'CollaboratorLogin') {
      return deserialize<_i1cnl8b1.CollaboratorLogin>(data['data']);
    }
    if (dataClassName == 'CollaboratorPlace') {
      return deserialize<_iq5qxngv.CollaboratorPlace>(data['data']);
    }
    if (dataClassName == 'CollaboratorStanding') {
      return deserialize<_ibp8tggc.CollaboratorStanding>(data['data']);
    }
    if (dataClassName == 'CollaboratorsEvent') {
      return deserialize<_iniuhj0q.CollaboratorsEvent>(data['data']);
    }
    if (dataClassName == 'CollaboratorsEventKind') {
      return deserialize<_i3fcdrj6.CollaboratorsEventKind>(data['data']);
    }
    if (dataClassName == 'IssueAgent') {
      return deserialize<_izwj60ty.IssueAgent>(data['data']);
    }
    if (dataClassName == 'IssueAgentHow') {
      return deserialize<_ipfr0bal.IssueAgentHow>(data['data']);
    }
    if (dataClassName == 'IssueChat') {
      return deserialize<_iy44j1kq.IssueChat>(data['data']);
    }
    if (dataClassName == 'IssueComment') {
      return deserialize<_i4hil7kp.IssueComment>(data['data']);
    }
    if (dataClassName == 'IssueCopy') {
      return deserialize<_ibyu4oo4.IssueCopy>(data['data']);
    }
    if (dataClassName == 'IssueCopyComment') {
      return deserialize<_iln68t9t.IssueCopyComment>(data['data']);
    }
    if (dataClassName == 'IssueCopyRead') {
      return deserialize<_ir3plvk2.IssueCopyRead>(data['data']);
    }
    if (dataClassName == 'IssueFound') {
      return deserialize<_i8w51v2d.IssueFound>(data['data']);
    }
    if (dataClassName == 'IssueFoundIn') {
      return deserialize<_idumqfu9.IssueFoundIn>(data['data']);
    }
    if (dataClassName == 'IssueGiven') {
      return deserialize<_ixcvq8ny.IssueGiven>(data['data']);
    }
    if (dataClassName == 'IssueGlance') {
      return deserialize<_idvieb44.IssueGlance>(data['data']);
    }
    if (dataClassName == 'IssueGroup') {
      return deserialize<_iftmie1b.IssueGroup>(data['data']);
    }
    if (dataClassName == 'IssueLooks') {
      return deserialize<_impy0val.IssueLooks>(data['data']);
    }
    if (dataClassName == 'IssueNotePlace') {
      return deserialize<_io8tgyrs.IssueNotePlace>(data['data']);
    }
    if (dataClassName == 'IssuePostSheet') {
      return deserialize<_iz0dxfog.IssuePostSheet>(data['data']);
    }
    if (dataClassName == 'IssueReply') {
      return deserialize<_ij8h1vzf.IssueReply>(data['data']);
    }
    if (dataClassName == 'IssueReplyDraft') {
      return deserialize<_ikcpceif.IssueReplyDraft>(data['data']);
    }
    if (dataClassName == 'IssueRow') {
      return deserialize<_i00ixar5.IssueRow>(data['data']);
    }
    if (dataClassName == 'IssueTab') {
      return deserialize<_iqzkmego.IssueTab>(data['data']);
    }
    if (dataClassName == 'IssueWord') {
      return deserialize<_i3y88x1a.IssueWord>(data['data']);
    }
    if (dataClassName == 'IssueYours') {
      return deserialize<_i0wxgehl.IssueYours>(data['data']);
    }
    if (dataClassName == 'IssuesEvent') {
      return deserialize<_iai7w7ge.IssuesEvent>(data['data']);
    }
    if (dataClassName == 'IssuesEventKind') {
      return deserialize<_ig0eamvc.IssuesEventKind>(data['data']);
    }
    if (dataClassName == 'IssuesFound') {
      return deserialize<_i6ipkfr8.IssuesFound>(data['data']);
    }
    if (dataClassName == 'PullCopy') {
      return deserialize<_ik93z6nn.PullCopy>(data['data']);
    }
    if (dataClassName == 'PullRequestAct') {
      return deserialize<_ig5p5mgy.PullRequestAct>(data['data']);
    }
    if (dataClassName == 'PullRequestEvent') {
      return deserialize<_i3lfmblc.PullRequestEvent>(data['data']);
    }
    if (dataClassName == 'PullRequestEventKind') {
      return deserialize<_iahhz987.PullRequestEventKind>(data['data']);
    }
    if (dataClassName == 'PullRequestIgnore') {
      return deserialize<_i04l6roa.PullRequestIgnore>(data['data']);
    }
    if (dataClassName == 'PullRequestIssue') {
      return deserialize<_inr2scs9.PullRequestIssue>(data['data']);
    }
    if (dataClassName == 'PullRequestLane') {
      return deserialize<_i8gj18a2.PullRequestLane>(data['data']);
    }
    if (dataClassName == 'PullRequestPerson') {
      return deserialize<_i0oanxh2.PullRequestPerson>(data['data']);
    }
    if (dataClassName == 'PullRequestPin') {
      return deserialize<_ivx8oo22.PullRequestPin>(data['data']);
    }
    if (dataClassName == 'PullRequestPlace') {
      return deserialize<_iz6lil6r.PullRequestPlace>(data['data']);
    }
    if (dataClassName == 'PullRequestPrepared') {
      return deserialize<_i3n68ty0.PullRequestPrepared>(data['data']);
    }
    if (dataClassName == 'PullRequestReviewer') {
      return deserialize<_i8691j3s.PullRequestReviewer>(data['data']);
    }
    if (dataClassName == 'PullRequestRow') {
      return deserialize<_igofs35x.PullRequestRow>(data['data']);
    }
    if (dataClassName == 'PullRequestStanding') {
      return deserialize<_ispbi0ed.PullRequestStanding>(data['data']);
    }
    if (dataClassName == 'PullRequestState') {
      return deserialize<_i3inxwxq.PullRequestState>(data['data']);
    }
    if (dataClassName == 'UnpostedEvent') {
      return deserialize<_ia1uixvt.UnpostedEvent>(data['data']);
    }
    if (dataClassName == 'UnpostedEventKind') {
      return deserialize<_io94r724.UnpostedEventKind>(data['data']);
    }
    if (dataClassName == 'UnpostedKind') {
      return deserialize<_ibsrmlfs.UnpostedKind>(data['data']);
    }
    if (dataClassName == 'UnpostedRow') {
      return deserialize<_i0buhxpv.UnpostedRow>(data['data']);
    }
    if (dataClassName == 'UnpostedState') {
      return deserialize<_ixfww8wf.UnpostedState>(data['data']);
    }
    if (dataClassName == 'AccountWatchers') {
      return deserialize<_iexmk4ky.AccountWatchers>(data['data']);
    }
    if (dataClassName == 'AgentSessions') {
      return deserialize<_i1pfxwxd.AgentSessions>(data['data']);
    }
    if (dataClassName == 'AgentSignIn') {
      return deserialize<_igo6q28x.AgentSignIn>(data['data']);
    }
    if (dataClassName == 'AgentSignInWay') {
      return deserialize<_i1urz4px.AgentSignInWay>(data['data']);
    }
    if (dataClassName == 'AgentSubscription') {
      return deserialize<_ig2gi11t.AgentSubscription>(data['data']);
    }
    if (dataClassName == 'AwakeHeld') {
      return deserialize<_iqilxphf.AwakeHeld>(data['data']);
    }
    if (dataClassName == 'AwakePick') {
      return deserialize<_iaf5m9gk.AwakePick>(data['data']);
    }
    if (dataClassName == 'DiskEvent') {
      return deserialize<_i8yxadr1.DiskEvent>(data['data']);
    }
    if (dataClassName == 'DiskEventKind') {
      return deserialize<_i06nsdye.DiskEventKind>(data['data']);
    }
    if (dataClassName == 'DiskOutage') {
      return deserialize<_isjs505x.DiskOutage>(data['data']);
    }
    if (dataClassName == 'DiskPart') {
      return deserialize<_ihkb8kzr.DiskPart>(data['data']);
    }
    if (dataClassName == 'DiskPartKind') {
      return deserialize<_in9bwv1r.DiskPartKind>(data['data']);
    }
    if (dataClassName == 'DiskReading') {
      return deserialize<_i5ljpgbt.DiskReading>(data['data']);
    }
    if (dataClassName == 'DiskTrouble') {
      return deserialize<_i4qyehz7.DiskTrouble>(data['data']);
    }
    if (dataClassName == 'DiskTroubleKind') {
      return deserialize<_i4apepl4.DiskTroubleKind>(data['data']);
    }
    if (dataClassName == 'Machine') {
      return deserialize<_ihja130y.Machine>(data['data']);
    }
    if (dataClassName == 'MachineAdding') {
      return deserialize<_idzml7vp.MachineAdding>(data['data']);
    }
    if (dataClassName == 'MachineAwake') {
      return deserialize<_i08xg42k.MachineAwake>(data['data']);
    }
    if (dataClassName == 'MachineDrive') {
      return deserialize<_irhdi6ve.MachineDrive>(data['data']);
    }
    if (dataClassName == 'MachineEvent') {
      return deserialize<_ii4j2dhl.MachineEvent>(data['data']);
    }
    if (dataClassName == 'MachineEventKind') {
      return deserialize<_icbqejlz.MachineEventKind>(data['data']);
    }
    if (dataClassName == 'MachineGap') {
      return deserialize<_i2lzizib.MachineGap>(data['data']);
    }
    if (dataClassName == 'MachineGroup') {
      return deserialize<_ifvsg2r5.MachineGroup>(data['data']);
    }
    if (dataClassName == 'MachineHolder') {
      return deserialize<_ittzhzmj.MachineHolder>(data['data']);
    }
    if (dataClassName == 'MachineHolderKind') {
      return deserialize<_i9zybpsg.MachineHolderKind>(data['data']);
    }
    if (dataClassName == 'MachinePart') {
      return deserialize<_injglmo5.MachinePart>(data['data']);
    }
    if (dataClassName == 'MachinePartKind') {
      return deserialize<_izts1xe1.MachinePartKind>(data['data']);
    }
    if (dataClassName == 'MainReading') {
      return deserialize<_izoc0qqm.MainReading>(data['data']);
    }
    if (dataClassName == 'ProjectDisk') {
      return deserialize<_i6czu3bj.ProjectDisk>(data['data']);
    }
    if (dataClassName == 'ProviderReadState') {
      return deserialize<_ijnubevn.ProviderReadState>(data['data']);
    }
    if (dataClassName == 'ProviderReading') {
      return deserialize<_inj1xnrb.ProviderReading>(data['data']);
    }
    if (dataClassName == 'ProviderSubscription') {
      return deserialize<_i1vr4tis.ProviderSubscription>(data['data']);
    }
    if (dataClassName == 'RoomWindow') {
      return deserialize<_ilb53s7p.RoomWindow>(data['data']);
    }
    if (dataClassName == 'SubscriptionLimit') {
      return deserialize<_ie5ocawp.SubscriptionLimit>(data['data']);
    }
    if (dataClassName == 'SubscriptionPlan') {
      return deserialize<_im21a5qh.SubscriptionPlan>(data['data']);
    }
    if (dataClassName == 'UsageWindow') {
      return deserialize<_i8oxjd3o.UsageWindow>(data['data']);
    }
    if (dataClassName == 'UsageWindowKind') {
      return deserialize<_ipmz32v8.UsageWindowKind>(data['data']);
    }
    if (dataClassName == 'WorktreeDisk') {
      return deserialize<_izod2o0p.WorktreeDisk>(data['data']);
    }
    if (dataClassName == 'DraftGiven') {
      return deserialize<_ilvl13mb.DraftGiven>(data['data']);
    }
    if (dataClassName == 'MarkdownChange') {
      return deserialize<_i5h3fpey.MarkdownChange>(data['data']);
    }
    if (dataClassName == 'MarkdownSaved') {
      return deserialize<_i4cbbxtw.MarkdownSaved>(data['data']);
    }
    if (dataClassName == 'Page') {
      return deserialize<_ig0e5iww.Page>(data['data']);
    }
    if (dataClassName == 'PageEntry') {
      return deserialize<_i9jqdasl.PageEntry>(data['data']);
    }
    if (dataClassName == 'PageEntryKind') {
      return deserialize<_iepgrjnw.PageEntryKind>(data['data']);
    }
    if (dataClassName == 'PageEvent') {
      return deserialize<_ioagwrax.PageEvent>(data['data']);
    }
    if (dataClassName == 'PageEventKind') {
      return deserialize<_i7suu64y.PageEventKind>(data['data']);
    }
    if (dataClassName == 'PageFilePart') {
      return deserialize<_i8dh62eg.PageFilePart>(data['data']);
    }
    if (dataClassName == 'PageKind') {
      return deserialize<_i67crfi2.PageKind>(data['data']);
    }
    if (dataClassName == 'PageNotes') {
      return deserialize<_iev1fdm4.PageNotes>(data['data']);
    }
    if (dataClassName == 'PageVersion') {
      return deserialize<_i3e0tjjv.PageVersion>(data['data']);
    }
    if (dataClassName == 'PageViewEvent') {
      return deserialize<_ifc85y26.PageViewEvent>(data['data']);
    }
    if (dataClassName == 'PageViewEventKind') {
      return deserialize<_iz9rjmps.PageViewEventKind>(data['data']);
    }
    if (dataClassName == 'PagesStyle') {
      return deserialize<_iv05v7cv.PagesStyle>(data['data']);
    }
    if (dataClassName == 'PagesStyleChoice') {
      return deserialize<_ixninb5k.PagesStyleChoice>(data['data']);
    }
    if (dataClassName == 'SaveLine') {
      return deserialize<_idqlo371.SaveLine>(data['data']);
    }
    if (dataClassName == 'PairedDevice') {
      return deserialize<_irn7o6bo.PairedDevice>(data['data']);
    }
    if (dataClassName == 'PairedPhone') {
      return deserialize<_ie08vow4.PairedPhone>(data['data']);
    }
    if (dataClassName == 'PairedPhonesEvent') {
      return deserialize<_iomllbds.PairedPhonesEvent>(data['data']);
    }
    if (dataClassName == 'PairedPhonesEventKind') {
      return deserialize<_ivyil440.PairedPhonesEventKind>(data['data']);
    }
    if (dataClassName == 'PairingCode') {
      return deserialize<_iohucy14.PairingCode>(data['data']);
    }
    if (dataClassName == 'PairingQr') {
      return deserialize<_i5xdnp6w.PairingQr>(data['data']);
    }
    if (dataClassName == 'PairingStand') {
      return deserialize<_i9k9qys9.PairingStand>(data['data']);
    }
    if (dataClassName == 'PairingState') {
      return deserialize<_iyyqlhox.PairingState>(data['data']);
    }
    if (dataClassName == 'PairingToken') {
      return deserialize<_iv9l6959.PairingToken>(data['data']);
    }
    if (dataClassName == 'PairingWay') {
      return deserialize<_i0skrqit.PairingWay>(data['data']);
    }
    if (dataClassName == 'PhonePairingEvent') {
      return deserialize<_i59hgc8h.PhonePairingEvent>(data['data']);
    }
    if (dataClassName == 'PhonePairingEventKind') {
      return deserialize<_iwtsw11s.PhonePairingEventKind>(data['data']);
    }
    if (dataClassName == 'ArtifactsEvent') {
      return deserialize<_i3vc1mrf.ArtifactsEvent>(data['data']);
    }
    if (dataClassName == 'ArtifactsEventKind') {
      return deserialize<_ild5ak9t.ArtifactsEventKind>(data['data']);
    }
    if (dataClassName == 'FolderWorkKind') {
      return deserialize<_i36s2wkv.FolderWorkKind>(data['data']);
    }
    if (dataClassName == 'FolderWorkView') {
      return deserialize<_iarn4dbw.FolderWorkView>(data['data']);
    }
    if (dataClassName == 'GitHubFork') {
      return deserialize<_i2wxef9x.GitHubFork>(data['data']);
    }
    if (dataClassName == 'Note') {
      return deserialize<_iiahb00e.Note>(data['data']);
    }
    if (dataClassName == 'NoteAuthor') {
      return deserialize<_i2vbbbi4.NoteAuthor>(data['data']);
    }
    if (dataClassName == 'NotePlace') {
      return deserialize<_iu8v5227.NotePlace>(data['data']);
    }
    if (dataClassName == 'NoteView') {
      return deserialize<_ihroa95k.NoteView>(data['data']);
    }
    if (dataClassName == 'PostedIssue') {
      return deserialize<_ibn6w34i.PostedIssue>(data['data']);
    }
    if (dataClassName == 'Project') {
      return deserialize<_il77500d.Project>(data['data']);
    }
    if (dataClassName == 'ProjectDeletion') {
      return deserialize<_iwzf5evk.ProjectDeletion>(data['data']);
    }
    if (dataClassName == 'ProjectEvent') {
      return deserialize<_iei4gihb.ProjectEvent>(data['data']);
    }
    if (dataClassName == 'ProjectEventKind') {
      return deserialize<_isay0ulr.ProjectEventKind>(data['data']);
    }
    if (dataClassName == 'ProjectFit') {
      return deserialize<_i4a693ae.ProjectFit>(data['data']);
    }
    if (dataClassName == 'ProjectFolder') {
      return deserialize<_iv2p20wl.ProjectFolder>(data['data']);
    }
    if (dataClassName == 'ProjectGone') {
      return deserialize<_i7jarf71.ProjectGone>(data['data']);
    }
    if (dataClassName == 'ProjectNumbers') {
      return deserialize<_ipfvovj2.ProjectNumbers>(data['data']);
    }
    if (dataClassName == 'ProjectNumbersEvent') {
      return deserialize<_i2hgiy3s.ProjectNumbersEvent>(data['data']);
    }
    if (dataClassName == 'ProjectNumbersEventKind') {
      return deserialize<_iaf5tbg4.ProjectNumbersEventKind>(data['data']);
    }
    if (dataClassName == 'ProjectPalette') {
      return deserialize<_iwd98cku.ProjectPalette>(data['data']);
    }
    if (dataClassName == 'ProjectRenaming') {
      return deserialize<_i4z6w5vh.ProjectRenaming>(data['data']);
    }
    if (dataClassName == 'ProjectStep') {
      return deserialize<_iypac0i1.ProjectStep>(data['data']);
    }
    if (dataClassName == 'ProjectView') {
      return deserialize<_i9095ikn.ProjectView>(data['data']);
    }
    if (dataClassName == 'RepositoryPulls') {
      return deserialize<_ind04dd7.RepositoryPulls>(data['data']);
    }
    if (dataClassName == 'Review') {
      return deserialize<_ih60ug28.Review>(data['data']);
    }
    if (dataClassName == 'ReviewBlame') {
      return deserialize<_iky56yb7.ReviewBlame>(data['data']);
    }
    if (dataClassName == 'ReviewBlameCommit') {
      return deserialize<_i4a9wbs7.ReviewBlameCommit>(data['data']);
    }
    if (dataClassName == 'ReviewBox') {
      return deserialize<_iy3zl9t2.ReviewBox>(data['data']);
    }
    if (dataClassName == 'ReviewChange') {
      return deserialize<_ilnq2her.ReviewChange>(data['data']);
    }
    if (dataClassName == 'ReviewChangeCommits') {
      return deserialize<_ikygpuga.ReviewChangeCommits>(data['data']);
    }
    if (dataClassName == 'ReviewChangeWriters') {
      return deserialize<_iedpuvyy.ReviewChangeWriters>(data['data']);
    }
    if (dataClassName == 'ReviewChanges') {
      return deserialize<_i5ivrqxz.ReviewChanges>(data['data']);
    }
    if (dataClassName == 'ReviewCheck') {
      return deserialize<_igv4ia1e.ReviewCheck>(data['data']);
    }
    if (dataClassName == 'ReviewCheckEvent') {
      return deserialize<_idrhgj5p.ReviewCheckEvent>(data['data']);
    }
    if (dataClassName == 'ReviewCheckEventKind') {
      return deserialize<_iaing1gp.ReviewCheckEventKind>(data['data']);
    }
    if (dataClassName == 'ReviewCheckFound') {
      return deserialize<_iyszw5yl.ReviewCheckFound>(data['data']);
    }
    if (dataClassName == 'ReviewCheckLine') {
      return deserialize<_igb5iie5.ReviewCheckLine>(data['data']);
    }
    if (dataClassName == 'ReviewCheckLines') {
      return deserialize<_ikndn6u3.ReviewCheckLines>(data['data']);
    }
    if (dataClassName == 'ReviewCheckLog') {
      return deserialize<_il2zpxfo.ReviewCheckLog>(data['data']);
    }
    if (dataClassName == 'ReviewCheckLogState') {
      return deserialize<_i1td0afn.ReviewCheckLogState>(data['data']);
    }
    if (dataClassName == 'ReviewCheckMark') {
      return deserialize<_imiz2jz9.ReviewCheckMark>(data['data']);
    }
    if (dataClassName == 'ReviewCheckOnBase') {
      return deserialize<_ief3w3en.ReviewCheckOnBase>(data['data']);
    }
    if (dataClassName == 'ReviewCheckStep') {
      return deserialize<_iariqmrx.ReviewCheckStep>(data['data']);
    }
    if (dataClassName == 'ReviewChecks') {
      return deserialize<_ia62l3k7.ReviewChecks>(data['data']);
    }
    if (dataClassName == 'ReviewChecksMove') {
      return deserialize<_is4y63tk.ReviewChecksMove>(data['data']);
    }
    if (dataClassName == 'ReviewChecksRow') {
      return deserialize<_irpl5g74.ReviewChecksRow>(data['data']);
    }
    if (dataClassName == 'ReviewChecksState') {
      return deserialize<_i2tbzsf3.ReviewChecksState>(data['data']);
    }
    if (dataClassName == 'ReviewClose') {
      return deserialize<_iv3tka8d.ReviewClose>(data['data']);
    }
    if (dataClassName == 'ReviewCode') {
      return deserialize<_ioo9tun8.ReviewCode>(data['data']);
    }
    if (dataClassName == 'ReviewCodePart') {
      return deserialize<_iv26w7fn.ReviewCodePart>(data['data']);
    }
    if (dataClassName == 'ReviewComing') {
      return deserialize<_ijo948zk.ReviewComing>(data['data']);
    }
    if (dataClassName == 'ReviewComingStep') {
      return deserialize<_iosy0oca.ReviewComingStep>(data['data']);
    }
    if (dataClassName == 'ReviewCommit') {
      return deserialize<_i1gvg0tt.ReviewCommit>(data['data']);
    }
    if (dataClassName == 'ReviewCommitChanges') {
      return deserialize<_iaz67c0f.ReviewCommitChanges>(data['data']);
    }
    if (dataClassName == 'ReviewCommitDiff') {
      return deserialize<_iz0152gx.ReviewCommitDiff>(data['data']);
    }
    if (dataClassName == 'ReviewEvent') {
      return deserialize<_i0pv2k4n.ReviewEvent>(data['data']);
    }
    if (dataClassName == 'ReviewEventKind') {
      return deserialize<_in0tt7w6.ReviewEventKind>(data['data']);
    }
    if (dataClassName == 'ReviewFile') {
      return deserialize<_idwnjs5l.ReviewFile>(data['data']);
    }
    if (dataClassName == 'ReviewFileStatus') {
      return deserialize<_iafrekxi.ReviewFileStatus>(data['data']);
    }
    if (dataClassName == 'ReviewFolder') {
      return deserialize<_ifieldc2.ReviewFolder>(data['data']);
    }
    if (dataClassName == 'ReviewFolderView') {
      return deserialize<_isdmqnj1.ReviewFolderView>(data['data']);
    }
    if (dataClassName == 'ReviewFoundSymbol') {
      return deserialize<_ijb1a1bk.ReviewFoundSymbol>(data['data']);
    }
    if (dataClassName == 'ReviewGitHub') {
      return deserialize<_iwhl2975.ReviewGitHub>(data['data']);
    }
    if (dataClassName == 'ReviewGitHubComment') {
      return deserialize<_iodztgep.ReviewGitHubComment>(data['data']);
    }
    if (dataClassName == 'ReviewGitHubThread') {
      return deserialize<_i9ndl5do.ReviewGitHubThread>(data['data']);
    }
    if (dataClassName == 'ReviewGroup') {
      return deserialize<_isoojfr7.ReviewGroup>(data['data']);
    }
    if (dataClassName == 'ReviewLanded') {
      return deserialize<_ijdh77j4.ReviewLanded>(data['data']);
    }
    if (dataClassName == 'ReviewLine') {
      return deserialize<_inq9r5xv.ReviewLine>(data['data']);
    }
    if (dataClassName == 'ReviewLineKind') {
      return deserialize<_i62g39y0.ReviewLineKind>(data['data']);
    }
    if (dataClassName == 'ReviewLines') {
      return deserialize<_iigtmeow.ReviewLines>(data['data']);
    }
    if (dataClassName == 'ReviewLinked') {
      return deserialize<_iddtv3g7.ReviewLinked>(data['data']);
    }
    if (dataClassName == 'ReviewMark') {
      return deserialize<_i98s306x.ReviewMark>(data['data']);
    }
    if (dataClassName == 'ReviewNoteCommits') {
      return deserialize<_i106tj0i.ReviewNoteCommits>(data['data']);
    }
    if (dataClassName == 'ReviewNoteLines') {
      return deserialize<_i2g2h1sv.ReviewNoteLines>(data['data']);
    }
    if (dataClassName == 'ReviewPartMark') {
      return deserialize<_i7dhy9d6.ReviewPartMark>(data['data']);
    }
    if (dataClassName == 'ReviewPending') {
      return deserialize<_ihcdp5m2.ReviewPending>(data['data']);
    }
    if (dataClassName == 'ReviewPicture') {
      return deserialize<_isnhsa2j.ReviewPicture>(data['data']);
    }
    if (dataClassName == 'ReviewPlace') {
      return deserialize<_iuio2prm.ReviewPlace>(data['data']);
    }
    if (dataClassName == 'ReviewPostComment') {
      return deserialize<_ip563wxo.ReviewPostComment>(data['data']);
    }
    if (dataClassName == 'ReviewPostReply') {
      return deserialize<_iitm34dz.ReviewPostReply>(data['data']);
    }
    if (dataClassName == 'ReviewPostReview') {
      return deserialize<_irp4dsap.ReviewPostReview>(data['data']);
    }
    if (dataClassName == 'ReviewPostSheet') {
      return deserialize<_iyoi8x4p.ReviewPostSheet>(data['data']);
    }
    if (dataClassName == 'ReviewPosted') {
      return deserialize<_ij9cqlgd.ReviewPosted>(data['data']);
    }
    if (dataClassName == 'ReviewPull') {
      return deserialize<_irta6286.ReviewPull>(data['data']);
    }
    if (dataClassName == 'ReviewPush') {
      return deserialize<_i7vyolpv.ReviewPush>(data['data']);
    }
    if (dataClassName == 'ReviewPushView') {
      return deserialize<_ip6qijdd.ReviewPushView>(data['data']);
    }
    if (dataClassName == 'ReviewRow') {
      return deserialize<_ihqrywpl.ReviewRow>(data['data']);
    }
    if (dataClassName == 'ReviewSeen') {
      return deserialize<_ib4pe2cb.ReviewSeen>(data['data']);
    }
    if (dataClassName == 'ReviewSide') {
      return deserialize<_iwnzkj03.ReviewSide>(data['data']);
    }
    if (dataClassName == 'ReviewSize') {
      return deserialize<_i7mhcepg.ReviewSize>(data['data']);
    }
    if (dataClassName == 'ReviewSource') {
      return deserialize<_ighdrvox.ReviewSource>(data['data']);
    }
    if (dataClassName == 'ReviewState') {
      return deserialize<_ijvy3j7o.ReviewState>(data['data']);
    }
    if (dataClassName == 'ReviewStateMove') {
      return deserialize<_ix3m44kx.ReviewStateMove>(data['data']);
    }
    if (dataClassName == 'ReviewSymbol') {
      return deserialize<_iz4mag5x.ReviewSymbol>(data['data']);
    }
    if (dataClassName == 'ReviewSymbolPlace') {
      return deserialize<_i7lak8g6.ReviewSymbolPlace>(data['data']);
    }
    if (dataClassName == 'ReviewSymbolUse') {
      return deserialize<_in6dn2md.ReviewSymbolUse>(data['data']);
    }
    if (dataClassName == 'ReviewTalk') {
      return deserialize<_ikcajcoq.ReviewTalk>(data['data']);
    }
    if (dataClassName == 'ReviewTalkKind') {
      return deserialize<_i6hd6g3u.ReviewTalkKind>(data['data']);
    }
    if (dataClassName == 'ReviewTalkState') {
      return deserialize<_io2u0b8o.ReviewTalkState>(data['data']);
    }
    if (dataClassName == 'ReviewTestCall') {
      return deserialize<_ihod9vqr.ReviewTestCall>(data['data']);
    }
    if (dataClassName == 'ReviewTestFile') {
      return deserialize<_iunv6nh4.ReviewTestFile>(data['data']);
    }
    if (dataClassName == 'ReviewTestKind') {
      return deserialize<_i2xm3gm4.ReviewTestKind>(data['data']);
    }
    if (dataClassName == 'ReviewTestStatus') {
      return deserialize<_irvzzkm7.ReviewTestStatus>(data['data']);
    }
    if (dataClassName == 'ReviewTestWord') {
      return deserialize<_isxffccd.ReviewTestWord>(data['data']);
    }
    if (dataClassName == 'ReviewTestWordChange') {
      return deserialize<_ile0005j.ReviewTestWordChange>(data['data']);
    }
    if (dataClassName == 'ReviewTests') {
      return deserialize<_i76fs1b8.ReviewTests>(data['data']);
    }
    if (dataClassName == 'ReviewText') {
      return deserialize<_i3vt4tuk.ReviewText>(data['data']);
    }
    if (dataClassName == 'ReviewToken') {
      return deserialize<_igzuigd5.ReviewToken>(data['data']);
    }
    if (dataClassName == 'ReviewTokenKind') {
      return deserialize<_iqz0giyj.ReviewTokenKind>(data['data']);
    }
    if (dataClassName == 'ReviewUnit') {
      return deserialize<_i4zj4y19.ReviewUnit>(data['data']);
    }
    if (dataClassName == 'ReviewUnitView') {
      return deserialize<_if1pg745.ReviewUnitView>(data['data']);
    }
    if (dataClassName == 'ReviewVerdict') {
      return deserialize<_ig2kz3v8.ReviewVerdict>(data['data']);
    }
    if (dataClassName == 'ReviewView') {
      return deserialize<_i5q8ky6w.ReviewView>(data['data']);
    }
    if (dataClassName == 'ReviewViewMove') {
      return deserialize<_ivdy8d6a.ReviewViewMove>(data['data']);
    }
    if (dataClassName == 'ReviewedCommit') {
      return deserialize<_ikmk48kv.ReviewedCommit>(data['data']);
    }
    if (dataClassName == 'WorkEvent') {
      return deserialize<_i2sw5gxi.WorkEvent>(data['data']);
    }
    if (dataClassName == 'WorkEventKind') {
      return deserialize<_ipltfs0v.WorkEventKind>(data['data']);
    }
    if (dataClassName == 'WorkFolder') {
      return deserialize<_i0cgvr4e.WorkFolder>(data['data']);
    }
    if (dataClassName == 'WorkKept') {
      return deserialize<_iuzxgfz6.WorkKept>(data['data']);
    }
    if (dataClassName == 'WorkRow') {
      return deserialize<_idrp07bl.WorkRow>(data['data']);
    }
    if (dataClassName == 'WorkRowKind') {
      return deserialize<_ihwt9qy5.WorkRowKind>(data['data']);
    }
    if (dataClassName == 'WorkUnit') {
      return deserialize<_ihuhsxmx.WorkUnit>(data['data']);
    }
    if (dataClassName == 'WorkWaits') {
      return deserialize<_ik7i5y50.WorkWaits>(data['data']);
    }
    if (dataClassName == 'AgentRole') {
      return deserialize<_i06nx1t9.AgentRole>(data['data']);
    }
    if (dataClassName == 'RoleTemplate') {
      return deserialize<_iqirpgzr.RoleTemplate>(data['data']);
    }
    if (dataClassName == 'RolesEvent') {
      return deserialize<_izxbl2c5.RolesEvent>(data['data']);
    }
    if (dataClassName == 'RolesEventKind') {
      return deserialize<_ic1p970h.RolesEventKind>(data['data']);
    }
    if (dataClassName == 'StartsFresh') {
      return deserialize<_iwi6nf2z.StartsFresh>(data['data']);
    }
    if (dataClassName == 'TeamTemplate') {
      return deserialize<_ipqpvh1p.TeamTemplate>(data['data']);
    }
    if (dataClassName == 'TeamTemplateAgent') {
      return deserialize<_ie4w1wxq.TeamTemplateAgent>(data['data']);
    }
    if (dataClassName == 'TemplatePlace') {
      return deserialize<_ilkcx22a.TemplatePlace>(data['data']);
    }
    if (dataClassName == 'Routine') {
      return deserialize<_i30gpul7.Routine>(data['data']);
    }
    if (dataClassName == 'RoutineLine') {
      return deserialize<_ixiauzou.RoutineLine>(data['data']);
    }
    if (dataClassName == 'RoutineMove') {
      return deserialize<_ixypgg50.RoutineMove>(data['data']);
    }
    if (dataClassName == 'RoutineStep') {
      return deserialize<_i4pf9mwz.RoutineStep>(data['data']);
    }
    if (dataClassName == 'RoutinesEvent') {
      return deserialize<_i5u5ef5q.RoutinesEvent>(data['data']);
    }
    if (dataClassName == 'RoutinesEventKind') {
      return deserialize<_ifvgpy0l.RoutinesEventKind>(data['data']);
    }
    if (dataClassName == 'RowNumber') {
      return deserialize<_iqhsauip.RowNumber>(data['data']);
    }
    if (dataClassName == 'RuleRow') {
      return deserialize<_im7gcnvy.RuleRow>(data['data']);
    }
    if (dataClassName == 'RuleRowStatus') {
      return deserialize<_i23eiuma.RuleRowStatus>(data['data']);
    }
    if (dataClassName == 'StarAsk') {
      return deserialize<_ikipbbku.StarAsk>(data['data']);
    }
    if (dataClassName == 'StarOutcome') {
      return deserialize<_iblpr2fo.StarOutcome>(data['data']);
    }
    if (dataClassName == 'EarlierUnits') {
      return deserialize<_i2nxs1bk.EarlierUnits>(data['data']);
    }
    if (dataClassName == 'StateBlock') {
      return deserialize<_inzkjam3.StateBlock>(data['data']);
    }
    if (dataClassName == 'StateBlockView') {
      return deserialize<_ifyec8zy.StateBlockView>(data['data']);
    }
    if (dataClassName == 'StateClosed') {
      return deserialize<_i71jmoo3.StateClosed>(data['data']);
    }
    if (dataClassName == 'StateEntry') {
      return deserialize<_idev2tsj.StateEntry>(data['data']);
    }
    if (dataClassName == 'StateEntryKind') {
      return deserialize<_isgup22x.StateEntryKind>(data['data']);
    }
    if (dataClassName == 'StateEvent') {
      return deserialize<_i9qqlyrr.StateEvent>(data['data']);
    }
    if (dataClassName == 'StateEventKind') {
      return deserialize<_iupfs36u.StateEventKind>(data['data']);
    }
    if (dataClassName == 'StateItemKind') {
      return deserialize<_i5nkautg.StateItemKind>(data['data']);
    }
    if (dataClassName == 'StateLand') {
      return deserialize<_i3mw7z9o.StateLand>(data['data']);
    }
    if (dataClassName == 'StateLandUnit') {
      return deserialize<_ih6sh00x.StateLandUnit>(data['data']);
    }
    if (dataClassName == 'StateLine') {
      return deserialize<_ia1gwqkw.StateLine>(data['data']);
    }
    if (dataClassName == 'StateMember') {
      return deserialize<_ikcg568c.StateMember>(data['data']);
    }
    if (dataClassName == 'StateNews') {
      return deserialize<_inwk0r1c.StateNews>(data['data']);
    }
    if (dataClassName == 'StateOpen') {
      return deserialize<_im4r3kpx.StateOpen>(data['data']);
    }
    if (dataClassName == 'StateSeen') {
      return deserialize<_irrpryll.StateSeen>(data['data']);
    }
    if (dataClassName == 'StateUnit') {
      return deserialize<_i87ijajv.StateUnit>(data['data']);
    }
    if (dataClassName == 'StateWait') {
      return deserialize<_iwhaw9mb.StateWait>(data['data']);
    }
    if (dataClassName == 'HouseLine') {
      return deserialize<_ik0xk59v.HouseLine>(data['data']);
    }
    if (dataClassName == 'MemberAsk') {
      return deserialize<_iijholvw.MemberAsk>(data['data']);
    }
    if (dataClassName == 'TeamMember') {
      return deserialize<_i6x84fa7.TeamMember>(data['data']);
    }
    if (dataClassName == 'TeamMemberView') {
      return deserialize<_iz3ib3zs.TeamMemberView>(data['data']);
    }
    if (dataClassName == 'ChatTerminal') {
      return deserialize<_ifonk1qt.ChatTerminal>(data['data']);
    }
    if (dataClassName == 'TerminalsEvent') {
      return deserialize<_i7usbpmn.TerminalsEvent>(data['data']);
    }
    if (dataClassName == 'TerminalsEventKind') {
      return deserialize<_i1nm3kow.TerminalsEventKind>(data['data']);
    }
    if (dataClassName == 'ChatThread') {
      return deserialize<_i57mmuz2.ChatThread>(data['data']);
    }
    if (dataClassName == 'QuotedWords') {
      return deserialize<_ioe601xb.QuotedWords>(data['data']);
    }
    if (dataClassName == 'ThreadEvent') {
      return deserialize<_ibld1vu0.ThreadEvent>(data['data']);
    }
    if (dataClassName == 'ThreadEventKind') {
      return deserialize<_i5eujt25.ThreadEventKind>(data['data']);
    }
    if (dataClassName == 'ThreadSpan') {
      return deserialize<_iyrddyu2.ThreadSpan>(data['data']);
    }
    if (dataClassName == 'ThreadSpanKind') {
      return deserialize<_i1ay4d2v.ThreadSpanKind>(data['data']);
    }
    if (dataClassName == 'ScrollStretch') {
      return deserialize<_i5xifqr2.ScrollStretch>(data['data']);
    }
    if (dataClassName == 'ScrolledView') {
      return deserialize<_ifo5fqqg.ScrolledView>(data['data']);
    }
    if (dataClassName == 'SheetOver') {
      return deserialize<_ikgd41hb.SheetOver>(data['data']);
    }
    if (dataClassName == 'AgentSwitch') {
      return deserialize<_ihhxzbxh.AgentSwitch>(data['data']);
    }
    if (dataClassName == 'ArtifactLink') {
      return deserialize<_i8luflfn.ArtifactLink>(data['data']);
    }
    if (dataClassName == 'ChatItem') {
      return deserialize<_i9o1x8ky.ChatItem>(data['data']);
    }
    if (dataClassName == 'ChatItemKind') {
      return deserialize<_isft1r15.ChatItemKind>(data['data']);
    }
    if (dataClassName == 'ChatLink') {
      return deserialize<_i2iyzbpy.ChatLink>(data['data']);
    }
    if (dataClassName == 'ChatLinks') {
      return deserialize<_itw8g5u8.ChatLinks>(data['data']);
    }
    if (dataClassName == 'ChatMap') {
      return deserialize<_i1d613q3.ChatMap>(data['data']);
    }
    if (dataClassName == 'ChatPage') {
      return deserialize<_imp8ll7y.ChatPage>(data['data']);
    }
    if (dataClassName == 'ChatPageLead') {
      return deserialize<_i2omzmyl.ChatPageLead>(data['data']);
    }
    if (dataClassName == 'ChatTranscript') {
      return deserialize<_i6c78sgh.ChatTranscript>(data['data']);
    }
    if (dataClassName == 'CompactionCause') {
      return deserialize<_it4fccl7.CompactionCause>(data['data']);
    }
    if (dataClassName == 'GoalActor') {
      return deserialize<_ihk4ayx9.GoalActor>(data['data']);
    }
    if (dataClassName == 'GoalLine') {
      return deserialize<_is5wx3kk.GoalLine>(data['data']);
    }
    if (dataClassName == 'GoalStep') {
      return deserialize<_iac4ir0q.GoalStep>(data['data']);
    }
    if (dataClassName == 'HeldWords') {
      return deserialize<_iu1cflst.HeldWords>(data['data']);
    }
    if (dataClassName == 'KeptScan') {
      return deserialize<_iwjhxx40.KeptScan>(data['data']);
    }
    if (dataClassName == 'LostConnectionEnd') {
      return deserialize<_i6lvuti1.LostConnectionEnd>(data['data']);
    }
    if (dataClassName == 'LostConnectionLine') {
      return deserialize<_iv0tgx7g.LostConnectionLine>(data['data']);
    }
    if (dataClassName == 'MapDay') {
      return deserialize<_i5wtag5m.MapDay>(data['data']);
    }
    if (dataClassName == 'MapStretch') {
      return deserialize<_i39r3be9.MapStretch>(data['data']);
    }
    if (dataClassName == 'ScannedCall') {
      return deserialize<_izp3iumo.ScannedCall>(data['data']);
    }
    if (dataClassName == 'ScannedCommand') {
      return deserialize<_imas31zy.ScannedCommand>(data['data']);
    }
    if (dataClassName == 'ScannedRun') {
      return deserialize<_iccn6c22.ScannedRun>(data['data']);
    }
    if (dataClassName == 'ScannedRuns') {
      return deserialize<_ie49zq19.ScannedRuns>(data['data']);
    }
    if (dataClassName == 'ScannedScript') {
      return deserialize<_ix3g5ccn.ScannedScript>(data['data']);
    }
    if (dataClassName == 'ScannedSkill') {
      return deserialize<_iv1p218m.ScannedSkill>(data['data']);
    }
    if (dataClassName == 'ScannedWake') {
      return deserialize<_i47bjhfp.ScannedWake>(data['data']);
    }
    if (dataClassName == 'StopLine') {
      return deserialize<_iyno4158.StopLine>(data['data']);
    }
    if (dataClassName == 'SubscriptionLine') {
      return deserialize<_i9oje0rk.SubscriptionLine>(data['data']);
    }
    if (dataClassName == 'ToolKind') {
      return deserialize<_ix9yl91h.ToolKind>(data['data']);
    }
    if (dataClassName == 'TranscriptPart') {
      return deserialize<_ilp7x3uj.TranscriptPart>(data['data']);
    }
    if (dataClassName == 'LandEntry') {
      return deserialize<_igor8ojn.LandEntry>(data['data']);
    }
    if (dataClassName == 'LandEntryIndex') {
      return deserialize<_iab2orfa.LandEntryIndex>(data['data']);
    }
    if (dataClassName == 'LandFlake') {
      return deserialize<_ie1tql5m.LandFlake>(data['data']);
    }
    if (dataClassName == 'LandPart') {
      return deserialize<_imflvbqj.LandPart>(data['data']);
    }
    if (dataClassName == 'LandPhase') {
      return deserialize<_i5xd60fo.LandPhase>(data['data']);
    }
    if (dataClassName == 'LandPlace') {
      return deserialize<_io7bxb8w.LandPlace>(data['data']);
    }
    if (dataClassName == 'LandPullRequest') {
      return deserialize<_i15z8yln.LandPullRequest>(data['data']);
    }
    if (dataClassName == 'LandRemade') {
      return deserialize<_isncf82w.LandRemade>(data['data']);
    }
    if (dataClassName == 'NightlyRun') {
      return deserialize<_ivp2r9oe.NightlyRun>(data['data']);
    }
    if (dataClassName == 'TeamUnit') {
      return deserialize<_i3jseyln.TeamUnit>(data['data']);
    }
    if (dataClassName == 'UnitLand') {
      return deserialize<_ix6kcl5o.UnitLand>(data['data']);
    }
    if (dataClassName == 'UnitLine') {
      return deserialize<_ij5p11qa.UnitLine>(data['data']);
    }
    if (dataClassName == 'UnitPullRequest') {
      return deserialize<_i2ojpafs.UnitPullRequest>(data['data']);
    }
    if (dataClassName == 'UnitStatus') {
      return deserialize<_ifp8tk3f.UnitStatus>(data['data']);
    }
    if (dataClassName == 'UnitStep') {
      return deserialize<_ilhkkugp.UnitStep>(data['data']);
    }
    if (dataClassName == 'UnitStepKind') {
      return deserialize<_ixpy1uf2.UnitStepKind>(data['data']);
    }
    if (dataClassName == 'UnitTry') {
      return deserialize<_i2h80x4f.UnitTry>(data['data']);
    }
    if (dataClassName == 'UnreadCause') {
      return deserialize<_ii8dchqw.UnreadCause>(data['data']);
    }
    if (dataClassName == 'WakeAsk') {
      return deserialize<_ixdf9z7o.WakeAsk>(data['data']);
    }
    if (dataClassName == 'WakeKind') {
      return deserialize<_ikwwsa28.WakeKind>(data['data']);
    }
    if (dataClassName.startsWith('serverpod.')) {
      return _isp.Protocol().deserializeByClassName({
        ...data,
        'className': dataClassName.substring(10),
      });
    }
    return super.deserializeByClassName(data);
  }

  @override
  _is.Table? getTableForType(Type t) {
    {
      var table = _isp.Protocol().getTableForType(t);
      if (table != null) {
        return table;
      }
    }
    switch (t) {
      case _ijrovelc.AgentLog:
        return _ijrovelc.AgentLog.t;
      case _iuz2xkt3.ChatFresh:
        return _iuz2xkt3.ChatFresh.t;
      case _icduexa0.ChatHandover:
        return _icduexa0.ChatHandover.t;
      case _i77r6q13.ChatLostConnection:
        return _i77r6q13.ChatLostConnection.t;
      case _iz0ttvim.ChatPause:
        return _iz0ttvim.ChatPause.t;
      case _iz6dwt1j.ChatPick:
        return _iz6dwt1j.ChatPick.t;
      case _ib3gbhvt.ChatStop:
        return _ib3gbhvt.ChatStop.t;
      case _iid90cel.ChatSwitch:
        return _iid90cel.ChatSwitch.t;
      case _izmubjjy.HeldMessage:
        return _izmubjjy.HeldMessage.t;
      case _i74gh3uf.SentMessage:
        return _i74gh3uf.SentMessage.t;
      case _igpz21nt.SessionDefault:
        return _igpz21nt.SessionDefault.t;
      case _i4ot0f9d.TakenCall:
        return _i4ot0f9d.TakenCall.t;
      case _iwng0ffk.VersionMove:
        return _iwng0ffk.VersionMove.t;
      case _i8sno6ia.ApprovalLine:
        return _i8sno6ia.ApprovalLine.t;
      case _ik0dxo2n.Call:
        return _ik0dxo2n.Call.t;
      case _iltlxgot.CallSince:
        return _iltlxgot.CallSince.t;
      case _iecu561z.Device:
        return _iecu561z.Device.t;
      case _ij2ub1xr.BoxDraft:
        return _ij2ub1xr.BoxDraft.t;
      case _i9taiusw.Chat:
        return _i9taiusw.Chat.t;
      case _icq36fic.ChatOnKept:
        return _icq36fic.ChatOnKept.t;
      case _i3s4ensb.ChatRowRead:
        return _i3s4ensb.ChatRowRead.t;
      case _iyntk669.Compaction:
        return _iyntk669.Compaction.t;
      case _iff9ewbf.MetGoal:
        return _iff9ewbf.MetGoal.t;
      case _i4jwxyjx.PauseAllChoice:
        return _i4jwxyjx.PauseAllChoice.t;
      case _ismbzuvx.Decision:
        return _ismbzuvx.Decision.t;
      case _i1cnl8b1.CollaboratorLogin:
        return _i1cnl8b1.CollaboratorLogin.t;
      case _iy44j1kq.IssueChat:
        return _iy44j1kq.IssueChat.t;
      case _ibyu4oo4.IssueCopy:
        return _ibyu4oo4.IssueCopy.t;
      case _iln68t9t.IssueCopyComment:
        return _iln68t9t.IssueCopyComment.t;
      case _ir3plvk2.IssueCopyRead:
        return _ir3plvk2.IssueCopyRead.t;
      case _io8tgyrs.IssueNotePlace:
        return _io8tgyrs.IssueNotePlace.t;
      case _ikcpceif.IssueReplyDraft:
        return _ikcpceif.IssueReplyDraft.t;
      case _i0wxgehl.IssueYours:
        return _i0wxgehl.IssueYours.t;
      case _ik93z6nn.PullCopy:
        return _ik93z6nn.PullCopy.t;
      case _i04l6roa.PullRequestIgnore:
        return _i04l6roa.PullRequestIgnore.t;
      case _ivx8oo22.PullRequestPin:
        return _ivx8oo22.PullRequestPin.t;
      case _i3n68ty0.PullRequestPrepared:
        return _i3n68ty0.PullRequestPrepared.t;
      case _ig2gi11t.AgentSubscription:
        return _ig2gi11t.AgentSubscription.t;
      case _isjs505x.DiskOutage:
        return _isjs505x.DiskOutage.t;
      case _izoc0qqm.MainReading:
        return _izoc0qqm.MainReading.t;
      case _ie5ocawp.SubscriptionLimit:
        return _ie5ocawp.SubscriptionLimit.t;
      case _ig0e5iww.Page:
        return _ig0e5iww.Page.t;
      case _ixninb5k.PagesStyleChoice:
        return _ixninb5k.PagesStyleChoice.t;
      case _idqlo371.SaveLine:
        return _idqlo371.SaveLine.t;
      case _irn7o6bo.PairedDevice:
        return _irn7o6bo.PairedDevice.t;
      case _iohucy14.PairingCode:
        return _iohucy14.PairingCode.t;
      case _iiahb00e.Note:
        return _iiahb00e.Note.t;
      case _il77500d.Project:
        return _il77500d.Project.t;
      case _ih60ug28.Review:
        return _ih60ug28.Review.t;
      case _ifieldc2.ReviewFolder:
        return _ifieldc2.ReviewFolder.t;
      case _i98s306x.ReviewMark:
        return _i98s306x.ReviewMark.t;
      case _i106tj0i.ReviewNoteCommits:
        return _i106tj0i.ReviewNoteCommits.t;
      case _i7dhy9d6.ReviewPartMark:
        return _i7dhy9d6.ReviewPartMark.t;
      case _i7vyolpv.ReviewPush:
        return _i7vyolpv.ReviewPush.t;
      case _i4zj4y19.ReviewUnit:
        return _i4zj4y19.ReviewUnit.t;
      case _ikmk48kv.ReviewedCommit:
        return _ikmk48kv.ReviewedCommit.t;
      case _iuzxgfz6.WorkKept:
        return _iuzxgfz6.WorkKept.t;
      case _i30gpul7.Routine:
        return _i30gpul7.Routine.t;
      case _ixypgg50.RoutineMove:
        return _ixypgg50.RoutineMove.t;
      case _iqhsauip.RowNumber:
        return _iqhsauip.RowNumber.t;
      case _im7gcnvy.RuleRow:
        return _im7gcnvy.RuleRow.t;
      case _inzkjam3.StateBlock:
        return _inzkjam3.StateBlock.t;
      case _i71jmoo3.StateClosed:
        return _i71jmoo3.StateClosed.t;
      case _im4r3kpx.StateOpen:
        return _im4r3kpx.StateOpen.t;
      case _irrpryll.StateSeen:
        return _irrpryll.StateSeen.t;
      case _ik0xk59v.HouseLine:
        return _ik0xk59v.HouseLine.t;
      case _iijholvw.MemberAsk:
        return _iijholvw.MemberAsk.t;
      case _i57mmuz2.ChatThread:
        return _i57mmuz2.ChatThread.t;
      case _iyrddyu2.ThreadSpan:
        return _iyrddyu2.ThreadSpan.t;
      case _i6c78sgh.ChatTranscript:
        return _i6c78sgh.ChatTranscript.t;
      case _iu1cflst.HeldWords:
        return _iu1cflst.HeldWords.t;
      case _iwjhxx40.KeptScan:
        return _iwjhxx40.KeptScan.t;
      case _iab2orfa.LandEntryIndex:
        return _iab2orfa.LandEntryIndex.t;
      case _ivp2r9oe.NightlyRun:
        return _ivp2r9oe.NightlyRun.t;
      case _i3jseyln.TeamUnit:
        return _i3jseyln.TeamUnit.t;
      case _ix6kcl5o.UnitLand:
        return _ix6kcl5o.UnitLand.t;
      case _ij5p11qa.UnitLine:
        return _ij5p11qa.UnitLine.t;
      case _ilhkkugp.UnitStep:
        return _ilhkkugp.UnitStep.t;
      case _i2h80x4f.UnitTry:
        return _i2h80x4f.UnitTry.t;
      case _ixdf9z7o.WakeAsk:
        return _ixdf9z7o.WakeAsk.t;
    }
    return null;
  }

  @override
  List<_isp.TableDefinition> getTargetTableDefinitions() =>
      targetTableDefinitions;

  @override
  List<_isp.TableDefinition> getOwnTableDefinitions() => _ownTableDefinitions;

  @override
  String getModuleName() => 'ruddr';

  /// Maps any `Record`s known to this [Protocol] to their JSON representation
  ///
  /// Throws in case the record type is not known.
  ///
  /// This method will return `null` (only) for `null` inputs.
  Map<String, dynamic>? mapRecordToJson(Record? record) {
    if (record == null) {
      return null;
    }
    try {
      return _isp.Protocol().mapRecordToJson(record);
    } catch (_) {}
    throw Exception('Unsupported record type ${record.runtimeType}');
  }
}
