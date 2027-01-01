import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart' show ChatId;
import '../model/chat_on.dart';
import '../model/project.dart' show Project;
import 'chat_menu.dart' show chatActionsProvider;
import 'decisions_state.dart' show sidePanelProvider;
import 'glance_pane.dart' show GlancePane;
import 'kept_follow.dart';
import 'message_text.dart' show openWebPage;
import 'project_prs.dart' show glancesPull;
import 'trail.dart' show PlaceHere;

// What a chat is on, on GitHub (S1027; review.md, *What a chat is on*), as its
// Code door and its own Code show it, and what a click on one of them opens.

/// What each chat was last told to be on, by its id, kept in memory for the
/// window's life: a chat that comes back shows its door as it left it.
final chatOnKeptProvider = Provider<Map<ChatId, ChatOn>>((_) => {});

/// What chat [ChatId] is on, on its way until the server says. It's followed
/// only while something of the chat in front reads it: a chat that is kept built
/// out of sight asks for nothing, and what it was last told stands.
final chatOnProvider = NotifierProvider.autoDispose
    .family<ChatOnNow, AsyncValue<ChatOn>, ChatId>(ChatOnNow.new);

class ChatOnNow extends KeptFollow<ChatId, ChatOn> {
  ChatOnNow(super.key);

  @override
  Map<ChatId, ChatOn> get kept => ref.read(chatOnKeptProvider);

  @override
  Stream<ChatOn> follow() {
    final backend = ref.watch(backendProvider);
    return Stream.multi((listener) {
      StreamSubscription<ChatOn>? told;
      void opens() => told ??= backend
          .watchOn(key)
          .listen(listener.add, onError: listener.addError);
      void closes() {
        told?.cancel();
        told = null;
      }

      opens();
      ref
        ..onCancel(closes)
        ..onResume(opens);
      listener.onCancel = closes;
    });
  }
}

/// Opens [pull], one of what chat [chat] is on, as its row in Code does: its
/// review beside the chat, at what waits on you while it does; one that no chat
/// reviews, in the project that reads its repository; and on GitHub where none
/// does. ‹ comes back to where [context] stands. With Shift held, its page on GitHub
/// opens at a glance over the pane it stands in ([glancesPull]; A808).
void openPullOn(
  BuildContext context,
  WidgetRef ref,
  ChatId chat,
  ChatPull pull,
) {
  if (glancesPull(ref, pull.repository, pull.number)) return;
  final chats = ref.read(chatActionsProvider);
  final here = PlaceHere.of(context, ref);
  if (pull.page case final page?) {
    return chats.reviewWork(
      pull.member ?? chat,
      page: page,
      expand: false,
      waiting: pull.waitsOnYou,
      from: here,
    );
  }
  switch (_projectOf(ref, pull.repository)) {
    case final project?:
      chats.reviewPull(project.id, pull.number, from: here);
    case null:
      _opensOnGitHub(context, ref, pull.repository, 'pull/${pull.number}');
  }
}

/// Opens [issue], one of what a chat is on, beside the chat, on the phone on its
/// own screen; one of a repository that no project of yours reads, on GitHub. With
/// Shift held, either at a glance over the pane it stands in ([GlancePane]; A808).
void openIssueOn(BuildContext context, WidgetRef ref, ChatIssue issue) =>
    openIssueOf(context, ref, issue.repository, issue.number);

/// Opens issue [number] of [repository], as `owner/name`, as [openIssueOn] does.
void openIssueOf(
  BuildContext context,
  WidgetRef ref,
  String repository,
  int number,
) {
  switch (_projectOf(ref, repository)) {
    case final project?:
      if (GlancePane.asked(context, ref) case final here?) {
        return here.issue(project.id, number);
      }
      ref
          .read(sidePanelProvider.notifier)
          .openIssue(project.id, number, from: PlaceHere.of(context, ref));
    case null:
      _opensOnGitHub(context, ref, repository, 'issues/$number');
  }
}

/// The project of yours that reads [repository], if any.
Project? _projectOf(WidgetRef ref, String repository) => ref
    .read(projectsProvider)
    .value
    ?.where((each) => each.gitHub?.toLowerCase() == repository.toLowerCase())
    .firstOrNull;

void _opensOnGitHub(
  BuildContext context,
  WidgetRef ref,
  String repository,
  String at,
) => openWebPage(context, ref, Uri.https('github.com', '/$repository/$at'));
