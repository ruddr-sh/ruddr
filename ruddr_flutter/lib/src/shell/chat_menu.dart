import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/acts.dart';
import '../backend/backend.dart';
import '../model/agents.dart';
import '../model/chat.dart';
import '../model/chat_model.dart' show ChatModel;
import '../model/live_terminal.dart' show ChatTerminal;
import '../model/machine.dart' show Subscription;
import '../model/page.dart' show PageId;
import '../model/project.dart' show ProjectId;
import '../model/role.dart';
import '../model/routine.dart';
import '../phone/phone_shell.dart';
import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/as_it_stood.dart';
import '../widgets/buttons.dart';
import '../widgets/fold.dart';
import '../widgets/glide_column.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/reported.dart';
import '../widgets/state_fade.dart';
import '../widgets/toast.dart';
import '../widgets/touch_target.dart';
import '../widgets/wheel_glide.dart' show KeptInSight;
import '../widgets/zoom.dart';
import 'agent_card.dart' show pickRefusalProvider;
import 'call_toast.dart';
import 'attention.dart' show stopRefusalsProvider;
import 'chat_acts.dart';
import 'chat_draws.dart';
import 'chat_find_view.dart' show ChatFindField;
import 'chat_list.dart';
import 'chat_models.dart' show chatModelsProvider;
import 'chat_threads.dart' show newThreadAskProvider;
import 'composer.dart' show composerDraftsProvider;
import 'chat_terminals.dart'
    show
        chatTerminalsProvider,
        startingTerminalProvider,
        nextTerminal,
        shownTerminalProvider,
        shownTerminalsProvider,
        terminalKeysAskProvider;
import 'delete_sheet.dart';
import 'live_terminal.dart' show hasLiveTerminal;
import 'decisions_state.dart'
    show
        PageNoteShows,
        panelOwnerProvider,
        sidePanelProvider,
        sidePanelsProvider;
import 'rail_state.dart' show ProjectPage, railProvider;
import 'open_chat.dart';
import 'pages_state.dart' show agentPageProvider;
import 'pause.dart';
import 'project_acts.dart' show bringingBack;
import 'project_prs.dart' show projectPullRequestsProvider;
import 'menu_toast.dart';
import 'new_chat.dart' show NewChat, chatKeysProvider, newChatDraftsProvider;
import 'review_state.dart' show reviewPlaceProvider, reviewSentProvider;
import 'roles_view.dart';
import 'routines_state.dart';
import 'sent_once.dart' show pressUntilAnswered;
import 'status_bar.dart';
import 'team.dart';
import 'thread_state.dart' show boxOf;
import 'time.dart';
import 'trail.dart';
import 'web_page_pane.dart' show LiveNewPage, liveNewPageProvider;
import 'warm_chat.dart' show OverList;
import 'window_keys.dart' show Keys;

// A chat's menu and what it does (agents.md, *A chat's menu*; design pages
// 17 and 118): New's thread, page and terminal, Rename, Start fresh with its
// toast, Agent's terminal, Pause asking first, Archive, and Delete with its
// sheet, and the archived chats at the list's foot, each with Reopen. A
// chat's role is picked on its agent's card (L215).

/// Asks a chat's name to open as its field, as Rename in its menu does: the
/// chat, until its name in its header takes the ask ([ChatName]).
final renameAskProvider = NotifierProvider<RenameAsk, ChatId?>(RenameAsk.new);

class RenameAsk extends Notifier<ChatId?> {
  @override
  ChatId? build() => null;

  /// Asks [chat]'s name to open as its field.
  void ask(ChatId chat) => state = chat;

  /// [chat]'s name took the ask.
  void taken(ChatId chat) {
    if (state == chat) state = null;
  }
}

/// The chat whose Start fresh's toast shows, while it does, with how many
/// times one has, so that another fresh start shows its own. It shows as
/// the chat's line of it comes, for a Start fresh you asked here, at once
/// or once its agent's shells ended (L445).
final freshToastProvider =
    NotifierProvider<FreshToast, ({ChatId chat, int shown})?>(FreshToast.new);

class FreshToast extends Notifier<({ChatId chat, int shown})?> {
  var _shown = 0;

  /// The chats whose Start fresh you asked, each with the fresh lines its
  /// model held as you did, and the waiting toast it showed, if any.
  final _asked = <ChatId, ({Set<String> lines, int? waits})>{};

  @override
  ({ChatId chat, int shown})? build() {
    ref.listen(chatModelsProvider, (_, models) => _heard(models));
    return null;
  }

  /// You asked [chat]'s Start fresh: its toast shows once its line comes.
  void asked(ChatId chat) => _asked[chat] = (
    lines: freshLinesOf(ref.read(chatModelsProvider)[chat]),
    waits: null,
  );

  /// [chat]'s Start fresh was refused: no line of it comes.
  void refused(ChatId chat) => _asked.remove(chat);

  /// [chat]'s Start fresh waits for its agent's shells to end (L445): the
  /// toast that says so, which its line's takes down, unless the line came
  /// first.
  void waits(ChatId chat) {
    final asked = _asked[chat];
    if (asked == null) return;
    _asked[chat] = (
      lines: asked.lines,
      waits: ref.read(menuToastProvider.notifier).showFreshAtRest(chat),
    );
  }

  /// A new fresh line in a chat whose Start fresh you asked shows its
  /// toast, in place of the one that said it waits.
  void _heard(Map<ChatId, ChatModel> models) {
    for (final MapEntry(key: chat, value: asked) in [..._asked.entries]) {
      if (freshLinesOf(models[chat]).difference(asked.lines).isEmpty) {
        continue;
      }
      _asked.remove(chat);
      if (asked.waits case final waits?) {
        ref.read(menuToastProvider.notifier).gone(waits);
      }
      show(chat);
    }
  }

  /// Shows [chat]'s toast.
  void show(ChatId chat) => state = (chat: chat, shown: ++_shown);

  /// Takes [chat]'s toast down, if it shows.
  void hide(ChatId chat) {
    if (state?.chat == chat) state = null;
  }
}

/// What a chat's menu asks of the server, each refusal said in the menu's
/// toast and reported.
final chatActionsProvider = Provider<ChatActions>(ChatActions.new);

class ChatActions {
  ChatActions(this._ref) {
    _ref.onDispose(_closed.complete);
  }

  final Ref _ref;

  /// Once the window closed, which its acts go with.
  final _closed = Completer<void>();

  /// A new session in [chat], its name, face, place and role kept:
  /// "Starting fresh…" stands at its thread's foot and on its row from the
  /// frame you ask ([startingFresh]; A426), until its line comes, as the
  /// server started it, and its toast with it. One whose agent's shells
  /// run on starts fresh once they end (L445): "Starting fresh…" leaves as
  /// the server says it waits, and the toast that says so stands alone,
  /// the row showing its agent's own lines until it starts (A426's answer
  /// 2 of round 1). One the server refuses takes its line away, and its
  /// toast says why.
  void startFresh(ChatId chat) {
    final fresh = _ref.read(freshToastProvider.notifier)..asked(chat);
    var waits = false;
    _act(
      chat,
      startingFresh(
        chat,
        lines: freshLinesOf(_ref.read(chatModelsProvider)[chat]),
        at: _now(),
      ),
      (backend) async => waits = await backend.startFresh(chat),
      'while starting a chat fresh',
      landed: () => waits ? const [] : null,
      then: () {
        if (waits) fresh.waits(chat);
      },
      failed: (refusal) {
        if (refusal != null) fresh.refused(chat);
      },
    );
  }

  /// Takes [chat]'s latest Start fresh back, its earlier session resuming,
  /// and its toast down.
  void undoFresh(ChatId chat) {
    _ref.read(freshToastProvider.notifier).hide(chat);
    _ask(
      chat,
      (backend) => backend.undoFresh(chat),
      "while undoing a chat's fresh start",
    );
  }

  /// Archives [chat], its agent paused, a coordinator's members with it:
  /// each goes to the list's foot from the frame you archive it
  /// ([archiving]), and one the server refuses comes back in its place.
  void archive(ChatId chat) => _act(
    chat,
    archiving(chat, _ref.read(chatsProvider).value, at: _now()),
    (backend) => backend.archive(chat),
    'while archiving a chat',
  );

  /// Reopens archived [chat], resuming its session, back in its place from
  /// the frame you reopen it ([reopening]); an archived project of its comes
  /// back with it, and with it alone (agents.md, *A project you're done
  /// with*).
  void reopen(ChatId chat) {
    final chats = _ref.read(chatsProvider).value;
    final project = _chatIn(chats, chat)?.projectId;
    _act(
      chat,
      [
        ...reopening(chat, chats),
        if (project != null &&
            _ref.read(archivedProjectsProvider).contains(project))
          bringingBack(project),
      ],
      (backend) => backend.reopen(chat),
      'while reopening a chat',
    );
  }

  /// Has Ruddr forget [chat], a coordinator's members with it: each leaves
  /// from the frame you delete it ([deleting]), and one the server refuses
  /// comes back in its place.
  void delete(ChatId chat) => _act(
    chat,
    deleting(chat, _ref.read(chatsProvider).value),
    (backend) => backend.deleteChat(chat),
    'while deleting a chat',
  );

  /// Renames [chat] [name], folded, or, blank, clears your name for it, its
  /// agent's latest title showing again ([naming]): the name shows wherever
  /// the chat does from the frame you keep it, and the row's again if the
  /// server refuses it, the chat's toast saying why, with nothing in the
  /// error log.
  void rename(ChatId chat, String name) {
    final yours = name.isEmpty ? null : name;
    _act(
      chat,
      [naming(chat, yours)],
      (backend) => backend.rename(chat, yours),
      'while renaming a chat',
      quiet: true,
    );
  }

  /// Turns [chat]'s idle rule [on], or off ([turningIdleRule]).
  void turnIdleRule(ChatId chat, {required bool on}) => _act(
    chat,
    [turningIdleRule(chat, on: on)],
    (backend) => backend.setAutoCompact(chat, on: on),
    'while turning the idle rule',
    toasts: false,
  );

  /// Pauses [chat]'s agent once its turn ends (SPEC §21), a coordinator's
  /// running members with it: pausing from the frame you ask ([pausing]).
  /// The members' rows are an act of their own on the same answer, so that
  /// each settles as its rows say, and a refusal takes both back.
  void pause(ChatId chat) {
    final touches = pausing(chat, _ref.read(chatsProvider).value);
    late final Future<void> asked;
    _act(chat, touches.take(1).toList(), (backend) {
      return asked = backend.pause(chat);
    }, "while pausing or resuming a chat's agent");
    if (touches.length < 2) return;
    _act(
      chat,
      touches.skip(1).toList(),
      (_) => asked,
      "while pausing a team's members",
      toasts: false,
      quiet: true,
    );
  }

  /// Resumes [chat]'s paused agent with its session: resuming from the
  /// frame you ask ([resuming]).
  void resume(ChatId chat) => _act(
    chat,
    [resuming(chat)],
    (backend) => backend.resume(chat),
    "while pausing or resuming a chat's agent",
  );

  /// Presses the stop key of [chat]'s agent, as Esc does in the TUI (SPEC
  /// §9.6): Claude sends what you queued as the next turn. The live line
  /// says "Stopping…" from the frame you press it ([stoppingTurn]; A519).
  /// Pressed again before the server answers, it's the same press; after it,
  /// while its turn runs on, it presses the key again, for an agent that
  /// didn't take the first.
  void stopTurn(ChatId chat) {
    final what = (stopTurn: chat);
    final going = _ref
        .read(actsProvider)
        .any((act) => act.what == what && !act.answered && !act.lost);
    if (going) return;
    final row = _chatIn(_ref.read(chatsProvider).value, chat);
    _act(
      chat,
      [stoppingTurn(chat, since: row?.turnSince)],
      (backend) => backend.interrupt(chat),
      'while pressing the stop key',
      what: what,
    );
  }

  /// Compacts [chat]'s agent at its next rest, as Compact now does
  /// (compaction.md, *Each compactor*): its donut says so from the frame you
  /// ask, and the live line, at rest ([compactingNow]; A519). Asked again
  /// before it starts, it's the same one.
  void compactNow(ChatId chat) {
    final row = _chatIn(_ref.read(chatsProvider).value, chat);
    if (row == null || row.compactAsked) return;
    _act(
      chat,
      [compactingNow(row)],
      (backend) => backend.compact(chat),
      'while compacting a chat',
    );
  }

  /// Resumes [chat]'s agent on its session from the card of its [stop]
  /// (unbuilt/p1 (4)): the card takes no other press until it goes, as its
  /// agent runs ([resumingStop]); one the server refuses says why under the
  /// card ([stopRefusalsProvider]).
  void resumeStop(ChatId chat, String stop) {
    final refusals = _ref.read(stopRefusalsProvider.notifier)..clear(stop);
    _act(
      chat,
      [resumingStop(chat)],
      (backend) => backend.resume(chat),
      'while resuming a stopped agent',
      what: (stop: stop),
      toasts: false,
      failed: (refusal) {
        if (refusal != null) refusals.say(stop, refusal.reason);
      },
    );
  }

  /// Has [chat]'s agent run on [runsOn] ([picking]; [Backend.pick]).
  void pick(ChatId chat, RunsOn runsOn) => _onCard(
    chat,
    picking(chat, runsOn),
    (backend) => backend.pick(chat, runsOn),
    "while picking what a chat's agent runs on",
  );

  /// Gives [chat] [role], a role's name or null for none ([givingRole];
  /// [Backend.setRole]): its agent takes it at its next idle moment, or as
  /// it resumes; its own role again calls off one waiting.
  void giveRole(ChatId chat, String? role) => _onCard(
    chat,
    givingRole(chat, role),
    (backend) => backend.setRole(chat, role),
    'while giving a chat a role',
  );

  /// Has [chat]'s agent move to [subscription] at its next rest
  /// ([movingTo]; [Backend.pickSubscription]).
  void moveTo(ChatId chat, Subscription subscription) => _onCard(
    chat,
    movingTo(chat, subscription.name),
    (backend) => backend.pickSubscription(chat, subscription),
    "while moving a chat's agent to another subscription",
  );

  /// Pins [chat] to the subscription its agent runs on, or, not [pinned],
  /// unpins it ([pinning]; [Backend.pinSubscription]).
  void pin(ChatId chat, {required bool pinned}) => _onCard(
    chat,
    pinning(chat, pinned: pinned, at: _now()),
    (backend) => backend.pinSubscription(chat, pinned: pinned),
    'while pinning a chat to its subscription',
  );

  /// The last agent pick of each chat, sent in turn, which the next one
  /// waits for.
  final _agentPicks = <ChatId, Future<void>>{};

  /// Has [next] take [chat] over with its next message ([pickingAgent];
  /// [Backend.pickAgent]), each pick sent after the one before it, so that
  /// the last one stands, however the server's answers come.
  void pickAgent(ChatId chat, NextAgent next) {
    final before = _agentPicks[chat] ?? Future<void>.value();
    final sent = before.then(
      (_) => _ref.read(backendProvider).pickAgent(chat, next),
    );
    final turn = _agentPicks[chat] = sent.then<void>(
      (_) {},
      onError: (Object _) {},
    );
    unawaited(
      turn.whenComplete(() {
        if (identical(_agentPicks[chat], turn)) _agentPicks.remove(chat);
      }),
    );
    _onCard(
      chat,
      pickingAgent(chat, next),
      (_) => sent,
      'while picking the agent that takes a chat over',
    );
  }

  /// A pick of yours on [chat]'s card, sent as [_act] sends it: one the
  /// server refuses goes back to what it was, and the card's foot says why
  /// ([pickRefusalProvider]; A526).
  void _onCard(
    ChatId chat,
    Touch<Chat> touch,
    Future<void> Function(Backend backend) call,
    String doing,
  ) {
    final refusal = pickRefusalProvider(chat);
    final pick = _ref.read(refusal.notifier).picked();
    _act(
      chat,
      [touch],
      call,
      doing,
      toasts: false,
      failed: (refused) {
        if (refused == null) return;
        _ref.read(refusal.notifier).refused(pick, refused.reason);
      },
    );
  }

  /// Answers [chat]'s Allow? [approval], [allow] or not (SPEC §10): it
  /// leaves from the frame you answer it, every count with it
  /// ([answeringAllow]); one answer, however often Allow and Deny are
  /// pressed; one the server refuses comes back in its place, and the
  /// chat's toast says why (A426's answer 3). One lost on the way goes again
  /// once the server is heard, as from a phone that opened on what it kept
  /// with no signal (phone-open/p3 A): the server takes one answer to each
  /// Allow?, by its id, so that one it had already, and one its agent asks no
  /// more, answer nothing. The chat's toast says so then: "Already denied",
  /// "Already allowed", or "It no longer asks"; and so it does where the first
  /// was yours, its answer lost on the way, as the server tells what was
  /// answered, never by which press.
  void answer(ChatId chat, Approval approval, {required bool allow}) {
    final what = (chat: chat, approval: approval.id);
    if (_ref.read(actsProvider).any((act) => act.what == what)) return;
    ApprovalEnd? before;
    _act(
      chat,
      [answeringAllow(chat, approval)],
      (backend) async =>
          before = await backend.answer(chat, approval, allow: allow),
      'while answering an Allow?',
      what: what,
      goesAgain: true,
      then: () {
        final words = switch (before) {
          null => null,
          ApprovalEnd.allowed => 'Already allowed',
          ApprovalEnd.denied => 'Already denied',
          ApprovalEnd.noAnswer => 'It no longer asks',
        };
        if (words == null) return;
        _ref.read(menuToastProvider.notifier).showOf(chat, words);
      },
    );
  }

  DateTime _now() => _ref.read(clockProvider).now();

  /// Your act on [chat], as [touches] make it, in the frame you act, sent
  /// with [call] ([Acts.act]): one the server refuses takes back what it
  /// set, and says why in the chat's toast, in the server's words, under
  /// its name as its row has it (L320), unless it [toasts] none, and
  /// [failed] hears it; one whose answer was lost stays on its way, its row
  /// saying so past [Acts.wait], and [failed] hears it with no refusal, unless
  /// it [goesAgain], as what the server takes once however often it goes: one
  /// the connection lost, or that the server can't take yet, goes again then
  /// ([pressUntilAnswered]).
  /// Every failure goes to the error log, as [doing], but for one that's
  /// [quiet], and none once the window has gone. Once the server answered
  /// it, what it touches from then on is what [landed] says, where it
  /// says it ([Acts.act]), and then [then].
  void _act(
    ChatId chat,
    List<Touch<Object>> touches,
    Future<void> Function(Backend backend) call,
    String doing, {
    Object? what,
    bool toasts = true,
    bool quiet = false,
    bool goesAgain = false,
    List<Touch<Object>>? Function()? landed,
    VoidCallback? then,
    void Function(Refused? refusal)? failed,
  }) => unawaited(
    _ref
        .read(actsProvider.notifier)
        .actThatWaits<void>(
          touches,
          (waits) {
            final backend = _ref.read(backendProvider);
            return goesAgain
                ? pressUntilAnswered(
                    backend.reach,
                    () => call(backend),
                    ended: _closed.future,
                    waits: waits,
                  )
                : call(backend);
          },
          what: what,
          landed: landed == null ? null : (_) => landed(),
        )
        .then(
          (_) {
            if (_ref.mounted) then?.call();
          },
          onError: (Object error, StackTrace stack) {
            if (!_ref.mounted) return;
            final refusal = error is Refused ? error : null;
            failed?.call(refusal);
            if (refusal != null && toasts) {
              _ref.read(menuToastProvider.notifier).showRefused(chat, refusal);
            }
            if (quiet) return;
            reportError(error, stack, doing);
          },
        ),
  );

  /// New thread (threads.md, *Threads is the chat's third door*; L162):
  /// shows [chat], then its Threads at the list, as its door opens it, the
  /// box at the foot asked to take the cursor; on the phone, the chat's
  /// threads screen. With no thread yet, the list is empty over the box.
  void newThread(ChatId chat) {
    _ref.read(openChatIdProvider.notifier).open(chat);
    _ref.read(sidePanelProvider.notifier).listThreads(chat);
    _ref.read(newThreadAskProvider.notifier).ask(chat);
  }

  /// New page (design page 23, Menus): shows [chat], then asks for a new
  /// page in it, as Ctrl+T there and + in the head of its Pages do
  /// ([LiveNewPage.ask]).
  void newPage(ChatId chat) {
    _ref.read(openChatIdProvider.notifier).open(chat);
    _ref.read(liveNewPageProvider.notifier).ask(chat);
  }

  /// New terminal (A257; terminal.md, *A chat's own terminals*), as
  /// Ctrl+Shift+` and + in its terminals' head do too: shows [chat], its
  /// door's terminals docked beside it, or on the phone its sheet, on the
  /// face that says one starts, from the frame you ask (A519); then the new
  /// one there once the server lists it, however late, so that no other one
  /// shows in its place meanwhile, watched, as though you had looked at it,
  /// its view taking the keys when [keys]. A tab you pick meanwhile stays,
  /// and another press while one starts goes back to its face, starting no
  /// second. One the server refuses gives the panel back what it showed, and
  /// says why in the menu's toast.
  void newTerminal(ChatId chat, {bool keys = true}) {
    _ref.read(openChatIdProvider.notifier).open(chat);
    final tabs = _ref.read(shownTerminalsProvider.notifier);
    final going = _ref.read(startingTerminalProvider(chat));
    final owner = _ref.read(panelOwnerProvider);
    final panelWas = _ref.read(sidePanelProvider);
    if (going != null) tabs.show(chat, going);
    final (:tab, :was) = going == null
        ? tabs.starts(chat)
        : (tab: going, was: null);
    _ref.read(sidePanelProvider.notifier).showTerminals(chat);
    if (going != null) return;
    final panelShown = _ref.read(sidePanelProvider);
    late final ChatTerminal started;
    Touch<ChatTerminal> comes(String address) => Touch(
      chatTerminalActs,
      address,
      makes: (held) => held,
      shows: (_) => true,
    );
    _act(
      chat,
      [comes(tab)],
      (backend) async => started = await backend.startChatTerminal(chat),
      'while starting a terminal',
      what: (chat: chat, tab: tab),
      landed: () => [comes(started.address)],
      then: () async {
        final listed = await _until(
          chatTerminalsProvider(chat),
          (listed) => listed.any((each) => each.address == started.address),
          within: null,
        );
        if (!listed || !_ref.mounted) return;
        if (tabs.take(chat, tab: tab, address: started.address) && keys) {
          _ref.read(terminalKeysAskProvider.notifier).ask(started.address);
        }
      },
      failed: (refusal) {
        if (refusal == null) return;
        if (!tabs.take(chat, tab: tab, address: was)) return;
        _ref
            .read(sidePanelsProvider.notifier)
            .backTo(owner, shown: panelShown, was: panelWas);
      },
    );
  }

  /// A tab's × (A257): ends [terminal], its chat [chat]'s. Shown, the tab
  /// after it shows in its place from the click, else the one before; one
  /// the server refuses comes back, and says why in the chat's toast. Its
  /// last one gone from their list, the panel and the phone's sheet let
  /// them go ([TerminalsShows], [TerminalsSheet]).
  void endTerminal(ChatId chat, ChatTerminal terminal) {
    final shown =
        _ref.read(shownTerminalProvider(chat))?.address == terminal.address;
    final picks = _ref.read(shownTerminalsProvider.notifier);
    if (shown) {
      final listed =
          _ref.read(chatTerminalsProvider(chat)).value ??
          const <ChatTerminal>[];
      if (nextTerminal(listed, terminal) case final next?) {
        picks.show(chat, next.address);
      }
    }
    _ask(
      chat,
      (backend) => backend.endChatTerminal(terminal.address),
      'while ending a terminal',
      failed: () {
        if (shown) picks.show(chat, terminal.address);
      },
    );
  }

  /// A routine's switch (routines.md, *In its chat*): turns [routine], its
  /// chat's, on or off, from the click. One the server refuses goes back,
  /// and says why in the chat's toast.
  void turnRoutine(Routine routine, {required bool active}) => _askRoutine(
    routine,
    (project) => RoutineAsk(project: project, active: active),
    (backend) => backend.setRoutineActive(routine.id, active: active),
    'while turning a routine on or off',
  );

  /// Delete on a routine (routines.md, *In its chat*): [routine] goes at
  /// once, and the toast says so, its Undo bringing it back once the server
  /// has deleted it. One the server refuses comes back, and says why.
  void deleteRoutine(Routine routine) {
    final deleted = _askRoutine(
      routine,
      (project) => RoutineAsk(project: project, gone: true),
      (backend) => backend.deleteRoutine(routine.id),
      'while deleting a routine',
    );
    _ref
        .read(menuToastProvider.notifier)
        .show(
          'Routine deleted',
          line: routine.name,
          action: (
            label: 'Undo',
            onTap: () => _ask(routine.chat, (backend) async {
              if (await deleted) await backend.undeleteRoutine(routine.id);
            }, 'while bringing a routine back'),
          ),
        );
  }

  /// Asks the server for what [ask] says of [routine], in the project
  /// whose routines hold it, shown from now until the server says it, by
  /// [call]; whether it took it.
  Future<bool> _askRoutine(
    Routine routine,
    RoutineAsk Function(ProjectId? project) ask,
    Future<void> Function(Backend backend) call,
    String doing,
  ) {
    final asks = _ref.read(routineAsksProvider.notifier);
    final project = _chatIn(
      _ref.read(chatsProvider).value,
      routine.chat,
    )?.projectId;
    final asked = ask(project);
    final took = Completer<bool>();
    asks.ask(routine.id, asked);
    _ask(
      routine.chat,
      call,
      doing,
      then: () {
        asks.took(routine.id, asked);
        took.complete(true);
      },
      failed: () {
        asks.drop(routine.id, asked);
        took.complete(false);
      },
    );
    return took.future;
  }

  /// Edit on a routine (routines.md, *In its chat*): starts your message to
  /// [routine]'s agent in its chat's own box, the routine already named in
  /// it, after what you had written there, and puts you after it. Nothing
  /// goes until you send it.
  void editRoutine(Routine routine) {
    final box = boxOf(routine.chat, null, _ref.read(chatKeysProvider));
    final drafts = _ref.read(composerDraftsProvider.notifier);
    final written = _ref.read(composerDraftsProvider)[box] ?? '';
    final lead = 'Change your routine “${routine.name}”: ';
    if (!written.endsWith(lead)) {
      drafts.write(
        box,
        written.trim().isEmpty ? lead : '${written.trimRight()}\n\n$lead',
      );
    }
    _ref.read(typeInProvider.notifier).ask(routine.chat);
  }

  /// Agent's terminal (A124; shell.md, *The agent's live terminal*): shows
  /// [chat], then its agent's live terminal in its thread's place, as Open
  /// screen on an Allow?'s card does, on both devices.
  void terminal(ChatId chat) {
    _ref.read(openChatIdProvider.notifier).open(chat);
    _ref.read(openScreenProvider.notifier).open(chat);
  }

  /// Review on a unit's card in the state strip (A117; review.md, *Round
  /// 4*: "A unit's card in the state strip opens its row"): opens
  /// coordinator [chat]'s team's review given the window in its project's
  /// Code (A156), as Expand gives a review the window, on unit [unit]'s
  /// row, its files in the code; a chat of no project's, behind its Code
  /// door. On the [phone], over the chat, as a chat's review opens there.
  void reviewUnit(ChatId chat, String unit, {bool phone = false}) {
    final project = _chatIn(_ref.read(chatsProvider).value, chat)?.projectId;
    if (!phone &&
        project != null &&
        _ref
            .read(railProvider.notifier)
            .openProjectPage(project, ProjectPage.code)) {
      return _reviewIn(
        chat,
        expand: true,
        unit: unit,
        from: (PlaceKind.chat, chat),
        open: (backend) => backend.openReview(chat),
        doing: "while opening a team's review",
      );
    }
    _openReview(chat, unit: unit);
  }

  /// Opens the review of [chat]'s work behind its Code door, the chat
  /// shown first, on [unit]'s row; one the server refuses says why in the
  /// menu's toast.
  void _openReview(ChatId chat, {required String unit}) {
    _ref.read(openChatIdProvider.notifier).open(chat);
    _reviewIn(
      chat,
      expand: false,
      unit: unit,
      open: (backend) => backend.openReview(chat),
      doing: "while opening a chat's review",
    );
  }

  /// Opens a review of [chat]'s, the one [open] gives, in the panel it's
  /// asked in, the chat's or Code's: its place there says it's on its way
  /// meanwhile, given the window first when [expand], as the opening's
  /// own request (A132). Its answer lands in that panel, shown or not, as
  /// wide as it is then, on [unit]'s row when given, at what waits on you
  /// while [waiting] (A230), at [commit] in History when given (L364), or at
  /// [note]'s thread; it
  /// goes back to where it was opened [from], what the panel stands over for
  /// null, a PR's row naming its number, [pull], in [project], for what the
  /// row knows of it to stand at once (A662). One the server refuses says
  /// why in the menu's toast. Once its panel
  /// closed, or a page, a web page or another review took its place, or a Back
  /// left it, its answer, a refusal too, lands nowhere.
  void _reviewIn(
    ChatId? chat, {
    required bool expand,
    String? unit,
    bool waiting = false,
    String? commit,
    String? note,
    int? pull,
    ProjectId? project,
    required Future<PageId> Function(Backend backend) open,
    required String doing,
    String? refused,
    Place? from,
  }) {
    final toast = _ref.read(menuToastProvider.notifier);
    final asked = _ref
        .read(sidePanelProvider.notifier)
        .reviewOnItsWay(
          chat,
          expand: expand,
          pull: pull,
          project: project,
          from: from,
        );
    bool lands({PageId? page}) => _ref
        .read(sidePanelProvider.notifier)
        .reviewLands(asked, page: page, note: note);
    _ask(chat, (backend) async {
      final PageId page;
      try {
        page = await open(backend);
      } on Refused catch (refusal) {
        if (!lands()) return;
        final name = chat == null
            ? null
            : _chatIn(_ref.read(chatsProvider).value, chat)?.name;
        toast.show(
          refused ?? 'No review of ${name ?? 'this chat'} yet',
          line: refusal.reason,
        );
        return;
      } on Object {
        lands();
        rethrow;
      }
      // Its row, which says it's a review, comes with the pages' list.
      await _listed(page);
      if (!lands(page: page)) return;
      if (unit != null) {
        _ref.read(reviewPlaceProvider(page).notifier).showUnit(unit);
      }
      if (waiting) _ref.read(reviewPlaceProvider(page).notifier).showWaiting();
      if (commit != null) {
        _ref
            .read(reviewPlaceProvider(page).notifier)
            .showHistory(commit: commit);
      }
    }, doing);
  }

  /// A row of a project's Code (A115; review.md, *Round 3*): opens its
  /// review given the window, in Code's own panel, whose ‹ comes back to
  /// Code, or to where it was opened [from]: [page], once one is open, else the
  /// review of [chat]'s work, which the server opens; one it refuses says why
  /// in the menu's toast, as Review's does. A row of a chat's Code door opens
  /// it in the door, beside the chat, with no [expand] (A156). Its answer lands
  /// in the panel it was asked in, shown or not, unless that panel closed, or a
  /// later row's opening took its place ([_reviewIn]): the last one asked for
  /// stays, whichever the server answers first. One that waits on you opens at
  /// what does, once it's [waiting] (A230); one asked for a [commit], at that
  /// commit in History (L364); and a team's asked for a [unit], at that unit's own
  /// changes (A800).
  void reviewWork(
    ChatId chat, {
    PageId? page,
    bool expand = true,
    bool waiting = false,
    String? commit,
    String? unit,
    Place? from,
  }) => _reviewIn(
    chat,
    from: from,
    expand: expand,
    waiting: waiting,
    unit: unit,
    commit: commit,
    open: (backend) async => page ?? await backend.openReview(chat),
    doing: "while opening a work's review",
  );

  /// × on pull request or issue [number] of [repository], as `owner/name`, that
  /// you linked in chat [chat] (review.md, *What a chat is on*): the chat is on it
  /// no more, until you link it again.
  void takeOff(ChatId chat, String repository, int number) => _ask(
    chat,
    (backend) => backend.unlink(chat, repository, number),
    'while taking a link off a chat',
  );

  /// A PR's row in its project's PRs (github-prs/p3 A; S567): opens its
  /// review beside the lane, as a page opens beside Pages' list (the owner,
  /// 2026-12-28; A659), in the PRs view's own panel, whose ‹ comes back to
  /// the lane as you left it, or to the issue it was opened [from]: the one
  /// project [project] has of PR [number], as it stands, or one no chat
  /// holds, yours alone, which starts nothing. One the server refuses says
  /// why in the menu's toast. One that stands there, or is on its way, stays
  /// as it is, as a page does as its row is clicked again.
  void reviewPull(ProjectId project, int number, {Place? from}) {
    if (_pullStands(project, number)) return;
    _reviewIn(
      null,
      from: from,
      expand: false,
      pull: number,
      project: project,
      open: (backend) async => (await backend.openPull(project, number)).id,
      doing: "while opening a PR's review",
      refused: 'No review of #$number',
    );
  }

  /// Whether the review of project [project]'s PR [number] stands in the panel,
  /// or is on its way there.
  bool _pullStands(ProjectId project, int number) => _ref
      .read(sidePanelProvider)
      .showsPull(project, number, owner: _ref.read(panelOwnerProvider));

  /// Whether project [project] has an open pull request [number], as its list
  /// says once it's read; not where it can't be read, or isn't in time
  /// ([_until]).
  Future<bool> pullIsOpen(ProjectId project, int number) async {
    var open = false;
    await _until(projectPullRequestsProvider(project), (told) {
      open = told.rows.any((pull) => pull.number == number);
      return open || told.read;
    });
    return open;
  }

  /// Where the pull request that [page] reviews is on GitHub, as its review
  /// says once it's read; null for a branch's, which has none, and for one that
  /// can't be read, or isn't in time ([_until]).
  Future<Uri?> pullAddress(PageId page) async {
    Uri? address;
    await _until(reviewSentProvider(page), (review) {
      address = switch (review.url) {
        final url? => Uri.tryParse(url),
        null => null,
      };
      return true;
    });
    return address;
  }

  /// A row of what you haven't posted on pull request [number] (A398): opens
  /// [page], the review that holds it, as [reviewPull] opens one, one
  /// closed with its pull request too, which stays closed. A comment of it, on
  /// Post's card there (A725), opens it at [note]'s thread, or takes the one
  /// that stands there to it.
  void reviewPage(PageId page, int number, {String? note}) {
    final project = _ref.read(agentPageProvider(page))?.project;
    final stands = project == null
        ? _ref.read(sidePanelProvider).pullShown == number
        : _pullStands(project, number);
    if (stands) {
      if (note != null) {
        _ref.read(sidePanelProvider.notifier).showOnPage(PageNoteShows(note));
      }
      return;
    }
    _reviewIn(
      null,
      expand: false,
      note: note,
      pull: number,
      open: (_) async => page,
      doing: "while opening a review that isn't posted",
    );
  }

  /// Writes coordinator [chat]'s team as team template [name] in [place];
  /// Roles and teams, while it shows, lists it once it's written, and New
  /// team's From as it opens.
  void saveAsTemplate(ChatId chat, String name, TemplatePlace place) => _ask(
    chat,
    (backend) => backend.saveTeamFrom(chat, name, place),
    'while saving a team as a template',
    then: () => _ref.read(rolesViewProvider.notifier).reread(),
  );

  /// Once the pages' list holds [page], at most 5 s on.
  Future<void> _listed(PageId page) => _until(
    agentPagesProvider,
    (pages) => pages.any((each) => each.id == page),
  );

  /// Once [list] holds what [holds] looks for, at most [within] on, none
  /// for as long as it takes: the pages' list a page the server opened, or
  /// a chat's terminals one it started. Gives whether it held it; not once
  /// the list fails, or [within] passed.
  Future<bool> _until<T>(
    ProviderListenable<AsyncValue<T>> list,
    bool Function(T listed) holds, {
    Duration? within = const Duration(seconds: 5),
  }) async {
    final listed = Completer<bool>();
    final listening = _ref.listen(list, (_, now) {
      if (listed.isCompleted) return;
      if (now case AsyncValue(
        :final T value,
        hasValue: true,
      ) when holds(value)) {
        listed.complete(true);
      } else if (now.hasError) {
        listed.complete(false);
      }
    }, fireImmediately: true);
    try {
      return await switch (within) {
        final within? => listed.future.timeout(within, onTimeout: () => false),
        null => listed.future,
      };
    } finally {
      listening.close();
    }
  }

  /// Asks the server [call] for [chat], then [then] once it's done. One it
  /// refuses says why in the menu's toast, in the server's words, under
  /// [chat]'s name as its row has it (L320); every failure, a refusal too,
  /// goes to the error log, as [doing].
  void _ask(
    ChatId? chat,
    Future<void> Function(Backend backend) call,
    String doing, {
    VoidCallback? then,
    VoidCallback? failed,
  }) => unawaited(
    call(_ref.read(backendProvider)).then(
      (_) => then?.call(),
      onError: (Object error, StackTrace stack) {
        failed?.call();
        if (error is Refused) {
          final toast = _ref.read(menuToastProvider.notifier);
          chat == null
              ? toast.show(error.reason)
              : toast.showRefused(chat, error);
        }
        reportError(error, stack, doing);
      },
    ),
  );
}

/// [chat] among [chats], when it is there.
Chat? _chatIn(List<Chat>? chats, ChatId chat) =>
    chats?.where((each) => each.id == chat).firstOrNull;

/// A chat's menu (agents.md, *A chat's menu*; small-r4/p2 A, design page
/// 118's `#menu` and `#phone`), from its row, its header and the phone's ⋮
/// alike, the same items in the same groups on both devices ([menuGroups];
/// navigation.md, *Doors, menus and keys*, rule 2): New, a row of three,
/// a thread (threads.md, L162), a page and a terminal of yours (A257);
/// under a line, Rename but for a member, whose name is its team's (L232),
/// Start fresh, Agent's terminal while its agent has one (A124), and,
/// where it [pauses], Pause…, which asks first ([onPause]; [pauseOrAsk]),
/// or Resume, which asks nothing, as its header's Pause offers them; under
/// another, Archive, and Delete… in red, which asks in Delete's sheet first
/// ([onDelete]). An archived chat's holds Reopen and Delete… (the
/// Overview's `.arm`). Each item closes it. On the phone's sheet the
/// chat's name and its project title it (design page 21, A menu; L128).
/// It reads the chat itself, as the phone's sheet comes a frame after the
/// control that opened it, and shows it as it last was once it's gone.
class ChatMenuPanel extends HookConsumerWidget {
  const ChatMenuPanel({
    super.key,
    required this.chat,
    required this.close,
    required this.onDelete,
    required this.onPause,
    this.pauses = true,
  });

  final ChatId chat;
  final VoidCallback close;

  /// Opens Delete's sheet.
  final VoidCallback onDelete;

  /// Asks Pause's question ([PauseAsk]).
  final VoidCallback onPause;

  /// Whether it holds Pause, or Resume: not where Pause stands beside it,
  /// as in a chat's head on the desktop (navigation.md, rule 2).
  final bool pauses;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final listed = ref.watch(
      chatsProvider.select((chats) => _chatIn(chats.value, this.chat)),
    );
    final chat = useAsItStood(listed, leaving: listed == null);
    if (chat == null) return const MenuPanel(children: []);
    // The routines Delete's question names, asked for as the menu opens, so
    // that they're in it as it asks ([chatDeletion]).
    ref.listen(routinesWithProvider(chat.id), (_, _) {});
    final actions = ref.read(chatActionsProvider);
    final rename = ref.read(renameAskProvider.notifier);
    final opening = ref.read(openChatIdProvider.notifier);
    VoidCallback then(VoidCallback does) => () {
      close();
      does();
    };
    // On the phone's sheet, its name over its items, its project under it
    // (design page 21, A menu): none for a chat in no project.
    final title = SheetTitle(
      title: Text(chat.name),
      under: chat.project.isEmpty ? null : TextSpan(text: chat.project),
    );
    final delete = MenuItem(
      glyph: Glyphs.trash,
      label: 'Delete…',
      negative: true,
      onTap: then(onDelete),
    );
    if (chat.archived) {
      return MenuPanel(
        sheetTitle: title,
        children: [
          MenuItem(
            glyph: Glyphs.archive,
            label: 'Reopen',
            onTap: then(() => actions.reopen(chat.id)),
          ),
          const MenuDivider(),
          delete,
        ],
      );
    }
    final pause = switch (pauses ? pauseOfferOf(chat) : PauseOffer.none) {
      PauseOffer.pause => MenuItem(
        glyph: Glyphs.pause,
        label: 'Pause…',
        onTap: then(() => pauseOrAsk(ref, chat.id, onPause)),
      ),
      PauseOffer.resume => MenuItem(
        glyph: Glyphs.resume,
        label: 'Resume',
        onTap: then(() => actions.resume(chat.id)),
      ),
      PauseOffer.pausing => const MenuItem(
        glyph: Glyphs.pause,
        label: 'Pausing',
      ),
      PauseOffer.resuming => const MenuItem(
        glyph: Glyphs.resume,
        label: 'Resuming',
      ),
      PauseOffer.none => null,
    };
    // A thread, a page and a terminal of yours, its team's, behind the
    // chat's door (A257), each named with its key in its tip: they need a
    // place here, as a door shows only once there's something behind it.
    final made = MenuButtonsRow(
      label: 'New',
      buttons: [
        MenuButton(
          glyph: Glyphs.thread,
          label: 'New thread',
          onTap: then(() => actions.newThread(chat.id)),
        ),
        MenuButton(
          glyph: Glyphs.web,
          label: 'New page',
          keys: Keys.newPage,
          onTap: then(() => actions.newPage(chat.id)),
        ),
        MenuButton(
          glyph: Glyphs.terminal,
          label: 'New terminal',
          keys: Keys.newTerminal,
          onTap: then(() => actions.newTerminal(chat.id)),
        ),
      ],
    );
    final own = [
      // A member's name is its team's, its coordinator's address for it,
      // not the app's to change (L232).
      if (chat.memberName == null)
        MenuItem(
          glyph: Glyphs.rename,
          label: 'Rename',
          keys: Keys.rename,
          onTap: then(() {
            // It shows the chat first, whose header's name takes the ask:
            // from its row, opening it, and from behind a project's view or
            // its agent's screen, which leave it, as opening it does.
            opening.open(chat.id);
            rename.ask(chat.id);
          }),
        ),
      // What was said in it (A550), its key beside it on the desktop.
      MenuItem(
        glyph: Glyphs.search,
        label: ChatFindField.hint,
        keys: Keys.find,
        onTap: then(() {
          opening.open(chat.id);
          ref.read(sidePanelProvider.notifier).openFind(chat.id);
        }),
      ),
      MenuItem(
        glyph: Glyphs.fresh,
        label: 'Start fresh',
        onTap: then(() => actions.startFresh(chat.id)),
      ),
      // The terminal its agent works in, while it has one (A124), beside
      // New's, which is yours.
      if (hasLiveTerminal(chat))
        MenuItem(
          glyph: Glyphs.terminal,
          label: "Agent's terminal",
          keys: Keys.terminal,
          onTap: then(() => actions.terminal(chat.id)),
        ),
      ?pause,
    ];
    final archive = MenuItem(
      glyph: Glyphs.archive,
      label: 'Archive',
      onTap: then(() => actions.archive(chat.id)),
    );
    return MenuPanel(
      sheetTitle: title,
      children: menuGroups([
        [made],
        own,
        [archive, delete],
      ]),
    );
  }
}

/// A chat's one menu ([ChatMenuPanel]; navigation.md, *Doors, menus and
/// keys*, rule 2), with the questions its Delete… and Pause… ask, growing
/// from where it stands: opened by [anchor]'s toggle, as its header's ⋯
/// and the phone's ⋮ open it, or with none, under the pointer as [openOn]
/// changes, as a right-click on its row does. It holds Pause where it
/// [pauses]. It tells [onOpen] while it or one of its questions shows, as
/// the row keeps its ground then.
class ChatMenu extends HookWidget {
  const ChatMenu({
    super.key,
    required this.chat,
    this.anchor,
    this.openOn,
    this.onOpen,
    this.pauses = true,
  });

  final ChatId chat;
  final Widget Function(BuildContext context, VoidCallback toggle)? anchor;
  final Object? openOn;
  final ValueChanged<bool>? onOpen;

  /// [ChatMenuPanel.pauses].
  final bool pauses;

  @override
  Widget build(BuildContext context) {
    final deleting = useState(0);
    final asking = useState(0);
    final menu = useRef(false);
    final sheet = useRef(false);
    final pause = useRef(false);
    void told() => onOpen?.call(menu.value || sheet.value || pause.value);
    final anchor = this.anchor;
    final chatMenu = Popover(
      toEnd: anchor != null,
      openOn: openOn,
      onOpen: (open) {
        menu.value = open;
        told();
      },
      anchor: anchor ?? (context, toggle) => const SizedBox.shrink(),
      panel: (context, close) => ChatMenuPanel(
        chat: chat,
        close: close,
        pauses: pauses,
        onDelete: () => deleting.value++,
        onPause: () => asking.value++,
      ),
    );
    // Its questions, built once their item is chosen (A318).
    final parts = [
      chatMenu,
      AskedFor(
        asked: deleting.value,
        builder: (context, asked) => DeleteSheetPopover(
          asksOf: (ref) => chatDeletion(ref, chat),
          onDelete: (ref) => ref.read(chatActionsProvider).delete(chat),
          asked: asked,
          onOpen: (open) {
            sheet.value = open;
            told();
          },
        ),
      ),
      AskedFor(
        asked: asking.value,
        builder: (context, asked) => PauseAsk(
          chat: chat,
          openOn: asked,
          onOpen: (open) {
            pause.value = open;
            told();
          },
        ),
      ),
    ];
    return anchor != null
        ? Row(mainAxisSize: MainAxisSize.min, children: parts)
        : Stack(clipBehavior: Clip.none, children: parts);
  }
}

/// The menu of the row of a new chat you left with words in its box,
/// [draft] (shell.md, *A new chat's draft keeps its row*; A206): Discard the
/// draft alone, which takes its row and its words away. A click on the row
/// opens it, as a chat's does (n15), and its first message starts its
/// agent, the chat's own items with it (n5). It opens under the pointer as
/// [openOn] changes, as a right-click on the row does, or on the phone's
/// sheet, its name and its project titling it, and tells [onOpen] while
/// it shows.
class DraftMenu extends StatelessWidget {
  const DraftMenu({super.key, required this.draft, this.openOn, this.onOpen});

  final NewChat draft;
  final Object? openOn;
  final ValueChanged<bool>? onOpen;

  @override
  Widget build(BuildContext context) => Popover(
    openOn: openOn,
    onOpen: onOpen,
    anchor: (context, toggle) => const SizedBox.shrink(),
    panel: (context, close) => Consumer(
      builder: (context, ref, _) {
        final chat = draft.chat;
        return MenuPanel(
          sheetTitle: SheetTitle(
            title: Text(chat.name),
            under: chat.project.isEmpty ? null : TextSpan(text: chat.project),
          ),
          children: [
            MenuItem(
              glyph: Glyphs.trash,
              label: 'Discard the draft',
              negative: true,
              onTap: () {
                close();
                ref.read(newChatDraftsProvider.notifier).discard(draft.key);
              },
            ),
          ],
        );
      },
    ),
  );
}

/// ⋯ at a chat's header's end, and ⋮ in the phone's app bar ([appBar]),
/// which opens its menu under it, its end on the button's, or the phone's
/// sheet ([ChatMenu]); Delete… in it opens Delete's sheet, growing from the
/// button.
class ChatMenuButton extends StatelessWidget {
  const ChatMenuButton({
    super.key,
    required this.chat,
    this.appBar = false,
    this.pauses = true,
  });

  final ChatId chat;

  /// Whether it is in the phone's app bar, at the bar's buttons' size.
  final bool appBar;

  /// [ChatMenuPanel.pauses].
  final bool pauses;

  @override
  Widget build(BuildContext context) => ChatMenu(
    chat: chat,
    pauses: pauses,
    anchor: (context, toggle) => IconButtonGhost(
      glyph: Glyphs.more,
      label: 'More',
      small: !appBar,
      onPressed: toggle,
    ),
  );
}

/// A name a little longer than the longest a routine takes, the server's
/// 80 characters, for the room its words keep.
final _longestRoutine = List.filled(6, 'a routine name').join(' ');

/// What Delete asks of chat [id] ([DeleteSheet]; design page 17, delete;
/// agents.md, *Delete*): its title by the chat's name, what Ruddr forgets of
/// it, and of a coordinator's members with it, the routines that go with it
/// (L620) and what stays with its project, and that its sessions stay
/// their agents', where Bring in finds them; none once the chat is gone. It
/// never waits for its routines (S745): while the server hasn't said which
/// go, it asks without them, in the room they'd take at their longest, but
/// for a chat with none to come: open, as its members are, with none on its
/// row.
Deletion? chatDeletion(WidgetRef ref, ChatId id) {
  final chats = ref.watch(chatsProvider).value;
  final chat = _chatIn(chats, id);
  if (chat == null) return null;
  final members = membersOf(chat, chats ?? const []);
  // Its agents' by their descriptors' names, in the registry's order
  // (A147): "Claude's", "Claude's and Codex's".
  final whose = (ref.watch(agentsProvider).value ?? Agents.none).namesOf([
    chat.kind,
    for (final member in members) member.kind,
  ], suffix: "'s");
  // A chat in no project, which has no members, keeps its folder as it is
  // (agents.md, *Chats with no project*).
  final kept = chat.inNoProject
      ? 'Its folder stays as it is, with its files.'
      : 'Its pages and decisions stay with ${chat.project}.';
  // Its routines, and its members', which go with it: one by its name,
  // more by their count.
  String goesOf(List<String> routines) => switch ((routines, members)) {
    ([], _) => '',
    ([final one], []) => 'Its routine, $one, goes with it. ',
    ([final one], _) => 'Their routine, $one, goes with them. ',
    (final all, []) => 'Its ${all.length} routines go with it. ',
    (final all, _) => 'Their ${all.length} routines go with them. ',
  };
  String forgetsWith(List<String> routines) => members.isEmpty
      ? 'Ruddr forgets the chat: its messages here, its name and its '
            'avatar. ${goesOf(routines)}$kept'
      : 'Ruddr forgets the chat and '
            '${members.length == 1 ? 'its member' : 'its ${members.length} members'}: '
            'their messages here, their names and their avatars. '
            '${goesOf(routines)}Their pages and decisions stay with '
            '${chat.project}.';
  final routines = ref.watch(routinesWithProvider(id));
  final mayCome = [
    chat,
    ...members,
  ].any((each) => each.hasRoutines || each.archived);
  return (
    title: 'Delete ${chat.name}?',
    forgets: forgetsWith([
      for (final routine in routines.value ?? const <Routine>[]) routine.name,
    ]),
    stays: members.isEmpty
        ? 'Its session stays $whose, where it ran, and Bring in can find '
              'it again.'
        : 'Their sessions stay $whose, where they ran, and Bring in can '
              'find them again.',
    room: routines is AsyncLoading && mayCome
        ? forgetsWith([_longestRoutine])
        : null,
    waits: false,
  );
}

/// The toast of a chat started fresh (design page 17, fresh): that it did,
/// that its earlier session stays its agent's, and Undo, which takes the
/// fresh start back, its earlier session resuming. At the window's foot, at
/// its end, over the status bar, as drawn; on the phone where a call's
/// stands, under the app bar. It rises in and fades out as a call's does,
/// after as long.
class FreshToastLayer extends ConsumerWidget {
  const FreshToastLayer({super.key});

  /// Its room from the window's end and from the status bar, as drawn.
  static const margin = 10.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final sizes = Sizes.of(context);
    final fresh = ref.watch(freshToastProvider);
    // What it says of its chat, by the name its head has.
    final chat = switch (fresh?.chat) {
      final id? => (
        name: ref.watch(headOf(id).select((head) => head?.name)),
        kind: ref.watch(drawnOf(id, (chat) => chat.kind)),
      ),
      null => null,
    };
    final showing = chat?.kind == null
        ? null
        : ValueKey(('fresh', fresh!.shown));
    final toast = ToastSwitcher(
      showing: showing,
      alignment: Alignment.bottomRight,
      child: switch (chat) {
        (:final name?, :final kind?) => ToastStay(
          key: showing,
          shown: fresh!.shown,
          onGone: () => ref.read(freshToastProvider.notifier).hide(fresh.chat),
          child: ToastFrame(
            child: ToastBody(
              head: Text(
                '$name started fresh',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: sizes.rowName,
                  fontWeight: FontWeight.w600,
                  color: palette.ink,
                ),
              ),
              line: Text(
                "Its earlier session stays "
                "${ref.watch(agentProvider(kind)).name}'s.",
                maxLines: TextSize.larger(context) ? 3 : 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: sizes.rowText, color: palette.ink3),
              ),
              action: 'Undo',
              onOpen: () => ref.read(chatActionsProvider).undoFresh(fresh.chat),
            ),
          ),
        ),
        _ => const SizedBox.shrink(),
      },
    );
    return placedAtFoot(context, ref, toast);
  }

  /// [toast], a toast of something you just did, where Start fresh's
  /// stands: at the window's foot, at its end, over the status bar, as
  /// drawn, clear of a review's bar ([ToastAtFoot]); on the phone where a
  /// call's stands, under the app bar. A deleted note's stands there too
  /// (L133).
  static Widget placedAtFoot(
    BuildContext context,
    WidgetRef ref,
    ToastSwitcher toast,
  ) {
    if (FormFactor.of(context) == FormFactor.phone) {
      return Positioned(
        top: phoneToastTop(context, ref),
        left: CallToastLayer.phoneMargin,
        right: CallToastLayer.phoneMargin,
        child: Zoom(factor: PhoneShell.zoom, child: toast),
      );
    }
    return ToastAtFoot(
      end: margin,
      foot: StatusBar.height + margin,
      toast: toast,
    );
  }
}

/// What an archived chat holds at its foot in place of the composer
/// (design page 17's `.arch-bar`): when it was archived, that Reopen
/// resumes its session where it stopped, a coordinator's with its members',
/// and Reopen.
class ArchivedBar extends HookConsumerWidget {
  const ArchivedBar({super.key, required this.chat});

  final ChatId chat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final now = useTime(ref.watch(clockProvider), archivedLabelChanges);
    // As it was, while it goes as its chat reopens.
    final row = useDrawn(
      ref,
      drawnOf(
        chat,
        (chat) => chat.archived
            ? (at: chat.archivedAt, team: chat.members.isNotEmpty)
            : null,
      ),
    );
    final at = row?.at ?? now;
    final team = row?.team ?? false;
    return Padding(
      padding: EdgeInsets.fromLTRB(phone ? 12 : 24, 0, phone ? 12 : 24, 14),
      // As tall as it is, the thread taking the rest above it.
      child: Align(
        alignment: Alignment.bottomCenter,
        heightFactor: 1,
        child: ConstrainedBox(
          // As wide as the thread over it.
          constraints: BoxConstraints(
            maxWidth: Sizes.of(context).threadColumn ?? double.infinity,
          ),
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            decoration: BoxDecoration(
              color: palette.well,
              borderRadius: BorderRadius.circular(Radii.card),
            ),
            child: Row(
              spacing: 12,
              children: [
                Glyph(Glyphs.archive, size: 14, color: palette.ink3),
                Expanded(
                  child: Text(
                    'Archived ${archivedAgoLabel(at, now)}. Reopen resumes '
                    '${team ? 'their sessions where they' : 'its session where it'} '
                    'stopped.',
                    style: TextStyle(
                      fontSize: FontSizes.s,
                      color: palette.ink3,
                    ),
                  ),
                ),
                Button(
                  label: 'Reopen',
                  look: ButtonLook.primary,
                  tall: phone,
                  onPressed: () => ref.read(chatActionsProvider).reopen(chat),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The archived of [chats] as their list shows them at its foot: the last
/// archived first, a member's coordinator's row standing for it.
List<Chat> archivedIn(List<Chat> chats) => [
  for (final chat in listedChats(chats))
    if (chat.archivedAt != null) chat,
]..sort((a, b) => b.archivedAt!.compareTo(a.archivedAt!));

/// The archived chats at the list's foot (design page 17, archived;
/// agents.md, *Archived chats wait at the list's foot*): Archived and how
/// many, which a click opens downward, the latest archived first, each a
/// row as the list's, its avatar dimmed as a paused one's, with when it was
/// archived, and folds back up. The open chat's row is selected, the
/// selection gliding to it. A chat archived opens in at its place, one
/// reopened or deleted folds away, and none archived, it folds away whole.
/// In Projects, it holds the open [project]'s, their rows without its name
/// as the list's are, and folds back up as another project opens, or Chats
/// does (the owner, 2026-11-15, L143). As it opens, its rows come into sight
/// under its foot, which stays in sight over them, as in a project's Overview
/// (L362, L641).
class ArchivedChats extends HookConsumerWidget {
  const ArchivedChats({
    super.key,
    required this.chats,
    this.project,
    this.finding = false,
    this.under = 0,
    this.picked,
  });

  /// The chats the list shows, members among them: every one in Chats, the
  /// open project's in Projects.
  final List<Chat> chats;

  /// The project open in Projects, whose chats [chats] are; null in Chats.
  final ProjectId? project;

  /// How much room its list fades out under its last row.
  final double under;

  /// Whether a Find narrows [chats]: those archived it found show then,
  /// open, with nothing to fold, and fold back as it's cleared, unless you
  /// had them open (L642).
  final bool finding;

  /// While a Find looks, the chat Enter opens, selected where it stands here.
  final ChatId? picked;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The list it was opened in, so that another's starts folded.
    final openIn = useState<({ProjectId? project})?>(null);
    final opened = openIn.value == (project: project);
    final open = finding || opened;
    final openChat = ref.watch(openChatIdProvider);
    final archived = archivedIn(chats);
    final selected = archived
        .where((chat) => chat.id == (finding ? picked : openChat))
        .firstOrNull;
    return Fold(
      fades: true,
      child: archived.isEmpty
          ? null
          // Its foot and its rows are the list's too (L532).
          : OverList(
              child: KeptInSight(
                kept: opened,
                under: under,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ArchivedFoot(
                      count: archived.length,
                      open: open,
                      onTap: finding
                          ? null
                          : () => openIn.value = opened
                                ? null
                                : (project: project),
                    ),
                    Fold(
                      child: open
                          ? ProjectNames(
                              shown: project == null,
                              child: GlideColumn(
                                gap: Sizes.of(context).rowsGap,
                                selected: selected == null
                                    ? null
                                    : ValueKey(selected.id),
                                selection: const RowSelection(),
                                children: [
                                  for (final chat in archived)
                                    ListedRow(
                                      key: ValueKey(chat.id),
                                      chat: chat.id,
                                      selected: chat.id == selected?.id,
                                      picked:
                                          finding && chat.id == selected?.id,
                                    ),
                                ],
                              ),
                            )
                          : null,
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

/// The archived chats' foot (design page 17's `.lfoot`): the archive's
/// icon, Archived, and how many at its end, or beside it where
/// [countBeside], then a chevron down while it is [open], its words in the
/// second ink then; on the hover's ground under the pointer. With no
/// [onTap], nothing to press, and no chevron.
class ArchivedFoot extends HookWidget {
  const ArchivedFoot({
    super.key,
    required this.count,
    required this.open,
    required this.onTap,
    this.countBeside = false,
  });

  final int count;
  final bool open;
  final VoidCallback? onTap;

  /// Whether how many stands beside Archived, its chevron after it, as in
  /// a project's Overview, as wide as the window (L362), rather than at the
  /// foot's end, as the list's.
  final bool countBeside;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: TouchTarget(
        active: onTap != null,
        child: MouseRegion(
          cursor: onTap == null ? MouseCursor.defer : SystemMouseCursors.click,
          onEnter: (_) => hovered.value = true,
          onExit: (_) => hovered.value = false,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Semantics(
              button: onTap != null,
              expanded: open,
              child: StateFade(
                on: hovered.value && onTap != null,
                builder: (context, t, row) => Container(
                  height: 36,
                  padding: const EdgeInsets.fromLTRB(16, 0, 10, 0),
                  decoration: BoxDecoration(
                    color: palette.hoverRaised.withValues(
                      alpha: palette.hoverRaised.a * t,
                    ),
                    borderRadius: BorderRadius.circular(Radii.control(36)),
                  ),
                  child: row,
                ),
                child: Row(
                  children: [
                    Flexible(
                      fit: countBeside ? FlexFit.loose : FlexFit.tight,
                      child: StateFade(
                        on: open,
                        builder: (context, t, _) {
                          final ink = Color.lerp(
                            palette.ink3,
                            palette.ink2,
                            t,
                          )!;
                          return Row(
                            mainAxisSize: countBeside
                                ? MainAxisSize.min
                                : MainAxisSize.max,
                            children: [
                              Glyph(Glyphs.archive, size: 14, color: ink),
                              const SizedBox(width: 10),
                              Text(
                                'Archived',
                                style: TextStyle(
                                  fontSize: FontSizes.s,
                                  color: ink,
                                ),
                              ),
                              if (countBeside)
                                const SizedBox(width: 10)
                              else
                                const Spacer(),
                              Text(
                                '$count',
                                style: TextStyle(
                                  fontSize: FontSizes.s,
                                  fontWeight: FontWeight.w500,
                                  color: ink,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          );
                        },
                        child: const SizedBox.shrink(),
                      ),
                    ),
                    // Its chevron opens in after the count as it opens, and
                    // folds away as it closes.
                    Fold(
                      axis: Axis.horizontal,
                      fades: true,
                      child: open && onTap != null
                          ? Padding(
                              padding: const EdgeInsets.only(left: 12),
                              child: Glyph(
                                Glyphs.chevronDown,
                                size: 12,
                                color: palette.ink3,
                              ),
                            )
                          : null,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
