import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart' show Refused, chatsProvider;
import '../model/chat.dart';
import '../model/chat_thread.dart';
import '../model/thread.dart';
import 'composer.dart';
import 'new_chat.dart';
import 'pause.dart' show HeldLine, WaitLine;
import 'queue_back.dart' show editNotSent;
import 'thread_state.dart';

/// What a message of yours that wasn't sent says under it, in place of
/// Queued and Interrupt and send (chat.md, *Your message shows as you send
/// it*; A557): Not sent, and why where the server says, as for one that
/// waited for an agent that ended first ([YourMessage.notSent]; S766), or
/// alone for one on its way none of whose came in the 10 s after its send
/// went through. Then Send again, which sends it as it was, and Edit, which
/// takes it back into the box it was written in ([editNotSent]); in an
/// archived chat neither, until you reopen it.
///
/// A Send again the server refuses leaves one it keeps Not sent, with why;
/// one this window alone holds leaves the thread, its words and its images
/// back in the composer, as a refused send's. In one of the chat's threads
/// ([thread]), it sends again there, and comes back to the thread's box.
class NotSentLine extends ConsumerWidget {
  const NotSentLine({
    super.key,
    required this.chat,
    this.thread,
    required this.message,
  });

  /// The chat whose thread it is in.
  final ChatId chat;

  /// The chat's thread it is in, if one; null for the chat's own.
  final ChatThreadId? thread;

  final YourMessage message;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void sendAgain() {
      final drafts = ref.read(composerDraftsProvider.notifier);
      // The composer of the chat it is in, whichever is open when it fails,
      // or the thread's box.
      final composer = boxOf(chat, thread, ref.read(chatKeysProvider));
      unawaited(
        messagesOf(ref, chat, thread).sendAgain(message.id).catchError((
          Object error,
          StackTrace stack,
        ) {
          // A refusal says why under the box, as a send's does (A228).
          drafts.restore(
            composer,
            message.text,
            images: message.sending?.images ?? const [],
            why: error is Refused ? error.reason : null,
          );
          if (error is Refused) return;
          FlutterError.reportError(
            FlutterErrorDetails(
              exception: error,
              stack: stack,
              library: 'ruddr',
              context: ErrorDescription('while sending a message again'),
            ),
          );
        }),
      );
    }

    final archived = ref.watch(
      chatsProvider.select(
        (chats) =>
            chats.value?.any((each) => each.id == chat && each.archived) ??
            false,
      ),
    );
    return WaitLine(
      label: switch (message.notSent) {
        final why? => MessageBox.notSentWords(why),
        null => 'Not sent',
      },
      cuts: true,
      acts: [
        if (!archived) ...[
          (label: 'Send again', onTap: sendAgain),
          (
            label: 'Edit',
            onTap: () =>
                unawaited(editNotSent(ref, chat, message, thread: thread)),
          ),
        ],
      ],
    );
  }
}

/// What a message of yours says under it while it waits for the server
/// (A515; chat.md, *Your message shows as you send it*): On its way, then
/// Cancel, which puts it back in the box it was written in, or, for one
/// that went again from Not sent, leaves it so. In one of the chat's
/// threads ([thread]), that thread's box.
class OnItsWayLine extends ConsumerWidget {
  const OnItsWayLine({
    super.key,
    required this.chat,
    this.thread,
    required this.message,
  });

  /// The chat whose thread it is in.
  final ChatId chat;

  /// The chat's thread it is in, if one; null for the chat's own.
  final ChatThreadId? thread;

  final YourMessage message;

  @override
  Widget build(BuildContext context, WidgetRef ref) => WaitLine(
    label: 'On its way',
    acts: [
      (
        label: 'Cancel',
        onTap: () => messagesOf(ref, chat, thread).cancelSend(message.id),
      ),
    ],
  );
}

/// What a message of yours that isn't in yet says under it, in [chat], or in
/// its [thread] if in one: what it waits for, while the server keeps it for
/// its agent; that it waits for the server; or that it wasn't sent. Null for
/// one that says nothing, or that waits in its agent's own queue.
Widget? sendingLineOf(ChatId chat, Bubble bubble, {ChatThreadId? thread}) =>
    switch (bubble.blocks) {
      [
        final YourMessage message &&
            (YourMessage(notSent: _?) ||
                YourMessage(sending: Sending(notSent: true))),
      ] =>
        NotSentLine(chat: chat, thread: thread, message: message),
      [
        final YourMessage message && YourMessage(sending: Sending(waits: true)),
      ] =>
        OnItsWayLine(chat: chat, thread: thread, message: message),
      [final YourMessage message && YourMessage(held: true)] => HeldLine(
        chat: chat,
        message: message,
      ),
      _ => null,
    };
