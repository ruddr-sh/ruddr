import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/chat.dart';
import '../model/thread.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/line_box.dart';
import 'composer.dart';
import 'composer_images.dart';
import 'new_chat.dart';
import 'queue_link.dart';
import 'thread_state.dart';

/// What a message of yours on its way says under it once none of its came
/// in the 10 s after the send went through, in place of Queued and Interrupt
/// and send: Not sent, then Send again, which sends it as it was (chat.md,
/// *Your message shows as you send it*). A Send again the server refuses
/// brings its words and its images back to the composer, as a refused send
/// does, and the message leaves the thread.
class NotSentLine extends ConsumerWidget {
  const NotSentLine({super.key, required this.chat, required this.message});

  /// The chat whose thread it is in.
  final ChatId chat;

  final YourMessage message;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final who = TextStyle(
      fontSize: FontSizes.xs,
      color: Palette.of(context).ink3,
    );

    void sendAgain() {
      final drafts = ref.read(composerDraftsProvider.notifier);
      // The composer of the chat it is in, whichever is open when it fails.
      final composer = ref.read(chatKeysProvider)[chat] ?? chat;
      unawaited(
        ref
            .read(threadProvider(chat).notifier)
            .sendAgain(message.id)
            .catchError((Object error, StackTrace stack) {
              if (message.text.isNotEmpty) {
                drafts.restore(composer, message.text);
              }
              ref
                  .read(composerImagesProvider.notifier)
                  .restore(composer, message.sending?.images ?? const []);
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

    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 3, 4, 0),
      child: LineBox(
        fontSize: FontSizes.xs,
        alignment: AlignmentDirectional.centerEnd,
        child: Text.rich(
          TextSpan(
            text: 'Not sent · ',
            children: [
              WidgetSpan(
                alignment: PlaceholderAlignment.baseline,
                baseline: TextBaseline.alphabetic,
                child: QueueLink(
                  label: 'Send again',
                  style: who,
                  onTap: sendAgain,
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
