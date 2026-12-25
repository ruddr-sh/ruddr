import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart' show Refused;
import '../model/chat.dart';
import '../model/chat_thread.dart';
import '../model/thread.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/among_words.dart';
import '../widgets/line_box.dart';
import 'composer.dart';
import 'new_chat.dart';
import 'queue_link.dart';
import 'thread_state.dart';

/// What a message of yours on its way says under it once none of its came
/// in the 10 s after the send went through, in place of Queued and Interrupt
/// and send: Not sent, then Send again, which sends it as it was (chat.md,
/// *Your message shows as you send it*). A Send again the server refuses
/// brings its words and its images back to the composer, as a refused send
/// does, and the message leaves the thread. In one of the chat's threads
/// ([thread]), it sends again there, and a refusal brings them back to
/// the thread's box.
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
      final thread = this.thread;
      final composer = boxOf(chat, thread, ref.read(chatKeysProvider));
      final notifier = thread == null
          ? ref.read(threadProvider(chat).notifier)
          : ref.read(chatThreadItemsProvider((chat, thread)).notifier);
      unawaited(
        notifier.sendAgain(message.id).catchError((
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

    return _StandsLine(stands: 'Not sent', act: 'Send again', onAct: sendAgain);
  }
}

/// What a message of yours says under it while it waits for the server
/// (A515; chat.md, *Your message shows as you send it*): On its way, then
/// Cancel, which puts it back in the box it was written in. In one of the
/// chat's threads ([thread]), that thread's box.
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
  Widget build(BuildContext context, WidgetRef ref) => _StandsLine(
    stands: 'On its way',
    act: 'Cancel',
    onAct: () => (switch (thread) {
      null => ref.read(threadProvider(chat).notifier),
      final thread => ref.read(
        chatThreadItemsProvider((chat, thread)).notifier,
      ),
    }).cancelSend(message.id),
  );
}

/// What a message of yours on its way says under it, in [chat], or in its
/// [thread] if in one: that it waits for the server, or that it wasn't
/// sent; null for one that says nothing.
Widget? sendingLineOf(ChatId chat, Bubble bubble, {ChatThreadId? thread}) =>
    switch (bubble) {
      Bubble(
        sending: Sending(notSent: true),
        blocks: [final YourMessage message],
      ) =>
        NotSentLine(chat: chat, thread: thread, message: message),
      Bubble(
        sending: Sending(waits: true),
        blocks: [final YourMessage message],
      ) =>
        OnItsWayLine(chat: chat, thread: thread, message: message),
      _ => null,
    };

/// How a message of yours on its way [stands], then what you can do about
/// it, [act].
class _StandsLine extends StatelessWidget {
  const _StandsLine({
    required this.stands,
    required this.act,
    required this.onAct,
  });

  final String stands;
  final String act;
  final VoidCallback onAct;

  @override
  Widget build(BuildContext context) {
    final who = TextStyle(
      fontSize: FontSizes.xs,
      color: Palette.of(context).ink3,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 3, 4, 0),
      child: LineBox(
        fontSize: FontSizes.xs,
        alignment: AlignmentDirectional.centerEnd,
        child: Text.rich(
          TextSpan(
            text: '$stands · ',
            children: [
              AmongWords(
                alignment: PlaceholderAlignment.baseline,
                baseline: TextBaseline.alphabetic,
                child: QueueLink(
                  label: act,
                  style: who,
                  firstClickOnly: true,
                  onTap: onAct,
                ),
              ),
            ],
          ),
          style: who,
        ),
      ),
    );
  }
}
