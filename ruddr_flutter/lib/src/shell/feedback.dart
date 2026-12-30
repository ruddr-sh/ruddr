import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/agents.dart';
import '../model/box_draft.dart';
import '../model/feedback.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/fold.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_pixels.dart';
import 'box_lists.dart' show BoxLists;
import 'changes_state.dart' show changesProvider;
import 'composer.dart';
import 'draft_sync.dart' show draftSyncProvider;
import 'kept_box_draft.dart' show KeptWhy;
import 'kept_boxes.dart';
import 'last_answer.dart';
import 'menu_toast.dart';
import 'on_its_way.dart';
import 'sent_once.dart' show postsOnceProvider;
import 'time.dart';
import 'whats_new.dart' show WindowSheetHead;

// Send feedback (feedback.md; stores/p1 A; design page 77 v4, *An agent's
// answer* and *On the phone*; A403): one door, in the R's menu on the
// desktop, at Machine's sheet's foot on the phone, and in the demo's band,
// to one form on the app's own sheet. Its one kind now is an agent's
// answer, the last you had on screen, which goes with no account. Bug and
// Idea wait for feedback/p1 and p2: their row of kinds joins the form over
// The answer, as the page draws it.

/// Asks Send feedback's form to open, at once, as its doors do
/// ([FeedbackDoor]).
final feedbackAsksProvider = Provider<PopoverAsks>((ref) {
  final asks = PopoverAsks();
  ref.onDispose(asks.dispose);
  return asks;
});

/// What Send it says in place of sending where nothing can go, as the
/// demo's "A demo sends nothing" (feedback.md; phone.md, *A demo*); none
/// anywhere else, where it sends.
final answersShutProvider = Provider<String?>((ref) => null);

/// Where Send feedback's form opens from, which shows nothing itself: the
/// app's own sheet, over the window on the desktop, as Post's is, risen
/// from the foot on the phone.
class FeedbackDoor extends ConsumerWidget {
  const FeedbackDoor({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Popover(
    sheetWidth: AnswerSheet.width,
    asks: ref.watch(feedbackAsksProvider),
    anchor: (context, toggle) => const SizedBox.shrink(),
    panel: (context, close) => AnswerSheet(close: close),
  );
}

/// The form as it opens, and what you made of it: the answer it quotes,
/// none with no answer on screen since Ruddr opened; the quote as you cut
/// it, starting as the answer's words cut at [AnswerReport.quoteMost]; and
/// your words, which their box keeps until they go
/// ([feedbackDraft]; A533). The rest lasts while the form shows, and starts
/// afresh each time it opens, on the last answer then.
@immutable
class AnswerForm {
  const AnswerForm({this.answer, this.quote = '', this.words = ''});

  final QuotedAnswer? answer;
  final String quote;
  final String words;
}

final answerFormProvider =
    NotifierProvider.autoDispose<AnswerFormNotifier, AnswerForm>(
      AnswerFormNotifier.new,
    );

class AnswerFormNotifier extends Notifier<AnswerForm> {
  @override
  AnswerForm build() {
    final shown = ref.read(lastAnswerProvider);
    final answer = shown == null ? null : quotedAnswerOf(ref, shown);
    ref.listen(
      composerDraftsProvider.select((all) => all[feedbackDraft] ?? ''),
      (_, words) => state = AnswerForm(
        answer: state.answer,
        quote: state.quote,
        words: words,
      ),
    );
    return AnswerForm(
      answer: answer,
      quote: cutQuote(answer?.text ?? ''),
      words: ref.read(composerDraftsProvider)[feedbackDraft] ?? '',
    );
  }

  void quote(String text) =>
      state = AnswerForm(answer: state.answer, quote: text, words: state.words);

  /// Gives [report] to your server, and says what came of it. Send it tries
  /// again, and nothing else does (feedback.md): one whose answer was lost
  /// goes again under the id it went with, while it says the same, so that
  /// your server never sends it on twice (A509), over a restart of Ruddr too,
  /// your words back in their box (A646).
  Future<AnswerReported> send(AnswerReport report) {
    final backend = ref.read(backendProvider);
    return ref
        .read(postsOnceProvider)
        .press(
          feedbackDraft,
          what: jsonEncode({
            'quote': KeptWhy.digestOf(report.quote),
            'agent': report.agent.name,
            'model': ?report.model,
          }),
          words: report.words,
          go: (_, sendId) => backend.reportAnswer(report, sendId: sendId),
        );
  }
}

/// What "What's wrong with it?"'s box is known by.
const feedbackDraft = PlaceBox(DraftPlace.app('feedback'));

/// [text] cut at [AnswerReport.quoteMost], never between the halves of a
/// character outside the BMP, as the server cuts what it holds.
String cutQuote(String text) {
  const most = AnswerReport.quoteMost;
  if (text.length <= most) return text;
  final code = text.codeUnitAt(most - 1);
  return text.substring(0, code >= 0xD800 && code <= 0xDBFF ? most - 1 : most);
}

/// The quote's box's words, the form's own.
class _QuoteWords implements BoxWords {
  const _QuoteWords();

  @override
  String read(WidgetRef ref) => ref.read(answerFormProvider).quote;

  @override
  void write(WidgetRef ref, String text) =>
      ref.read(answerFormProvider.notifier).quote(text);

  @override
  ProviderListenable<String> get kept =>
      answerFormProvider.select((form) => form.quote);
}

/// What the form says once Send it couldn't send: past the day's 10, and
/// ruddr.sh or your own server out of reach.
const tooManyToday = "That's 10 today. Send it tomorrow.";
const ruddrOutOfReach = "Can't reach ruddr.sh. Send it tries again.";
const serverOutOfReach = "Can't reach your server. Send it tries again.";

/// What the toast says once it went (feedback.md).
const answerSentHead = "Sent to Ruddr's makers";
const answerSentLine = 'It went with no account, so no reply comes back.';

/// Send feedback's form, on An agent's answer (design page 77's
/// `.fb-form.ans`, and the phone's `.fp-form`): its head, then The answer,
/// the last you had on screen with its agent, its model and its time over
/// its words, which are yours to cut, in the note dialog's box; then "What's
/// wrong with it?", which may stay empty; and at its foot whom it goes to,
/// privately and with no account, with the version your server adds, then
/// Cancel and Send it.
///
/// What it shows is all that goes, in one step: Send it hands the quote,
/// your words, the agent and its model to your server
/// ([AnswerFormNotifier.send])
/// and says it's on its way once that has held a while; sent, the form
/// closes and the toast says nobody can write back. Past the day's 10, or
/// out of reach, it stays as you left it, the line under your words saying
/// which, and Send it tries again; nothing waits in the background. With no
/// answer on screen since Ruddr opened, the quote's place says to open the
/// chat it's in first, and Send it is faded; so it is with the quote all
/// cut. Where nothing can go, as in the demo, Send it says so in the
/// toast and sends nothing ([answersShutProvider]).
class AnswerSheet extends HookConsumerWidget {
  const AnswerSheet({super.key, required this.close});

  final VoidCallback close;

  /// How wide it is over the window (`.fb-form`).
  static const width = 820.0;

  /// Its head, and the label of what opens it.
  static const title = 'Send feedback';

  /// Its two boxes' heads, which name them.
  static const _answers = 'The answer';
  static const _wrong = "What's wrong with it?";

  /// What the quote's place says with no answer to quote.
  static const noAnswer = "Open the chat it's in first";

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final phone = Popover.inSheet(context);
    final form = ref.watch(answerFormProvider);
    final answer = form.answer;
    final version = ref.watch(
      changesProvider.select((c) => c.serverVersion ?? ''),
    );
    // Your words take the keys as it opens, as Post's title does, so that
    // Escape closes it from wherever they were, a terminal's included.
    final wordsFocus = useFocusNode(debugLabel: "What's wrong with it?");
    useEffect(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) wordsFocus.requestFocus();
      });
      return null;
    }, const []);
    final sending = useState(false);
    final said = useState<String?>(null);
    final onItsWay = useOnItsWay(sending.value ? true : null);
    final canSend = answer != null && form.quote.trim().isNotEmpty;

    Future<void> send() async {
      final answer = ref.read(answerFormProvider).answer;
      final now = ref.read(answerFormProvider);
      if (sending.value || answer == null || now.quote.trim().isEmpty) return;
      // Read before it goes: the toast says the report went even once the
      // form was closed as it was on its way (feedback.md, *An agent's
      // answer*).
      final toast = ref.read(menuToastProvider.notifier);
      final sync = ref.read(draftSyncProvider);
      if (ref.read(answersShutProvider) case final shut?) {
        toast.show(shut);
        close();
        return;
      }
      sending.value = true;
      said.value = null;
      // Why the last didn't go, as over a restart, goes with it.
      ref.read(composerNotSentProvider.notifier).sent(feedbackDraft);
      final AnswerReported outcome;
      try {
        outcome = await ref
            .read(answerFormProvider.notifier)
            .send(
              AnswerReport(
                quote: now.quote,
                words: now.words,
                agent: answer.agent,
                model: switch (answer.runsOn) {
                  final runsOn? => runsOn.id ?? runsOn.model,
                  null => null,
                },
              ),
            );
      } on Refused catch (refused) {
        if (!context.mounted) return;
        sending.value = false;
        said.value = refused.reason;
        return;
      } catch (_) {
        if (!context.mounted) return;
        sending.value = false;
        said.value = serverOutOfReach;
        return;
      }
      if (outcome == AnswerReported.sent) {
        sync.empties(feedbackDraft, now.words);
        toast.show(answerSentHead, glyph: Glyphs.check, line: answerSentLine);
      }
      if (!context.mounted) return;
      sending.value = false;
      switch (outcome) {
        case AnswerReported.sent:
          close();
        case AnswerReported.tooMany:
          said.value = tooManyToday;
        case AnswerReported.unreachable:
          said.value = ruddrOutOfReach;
      }
    }

    final labelStyle = TextStyle(
      fontSize: phone ? FontSizes.m : FontSizes.s,
      height: Fonts.height,
      color: palette.ink2,
    );
    // A label, and what it says aside at the row's end (`.fb-lb small`),
    // each wrapping where the two don't fit.
    Widget label(String words, {String? aside}) => Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      spacing: 8,
      children: [
        Flexible(child: Text(words, style: labelStyle)),
        if (aside != null)
          Flexible(
            child: Text(
              aside,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontSize: FontSizes.xs,
                height: Fonts.height,
                color: palette.ink3,
              ),
            ),
          ),
      ],
    );
    final quote = switch (answer) {
      final answer? => MessageBox(
        draft: const OwnWordsBox(('feedback', 'quote')),
        hint: '',
        label: _answers,
        look: BoxLook.quickNote,
        words: const _QuoteWords(),
        takesImages: false,
        clip: false,
        chips: false,
        send: BoxSend.none,
        enterSends: false,
        onEnter: canSend ? () => unawaited(send()) : null,
        ground: palette.page,
        growsUp: false,
        // To Ruddr's makers, never to an agent of yours.
        lists: BoxLists.none,
        over: _AnswerHead(answer: answer),
      ),
      null => Container(
        padding: BoxLook.quickNote.padding,
        constraints: BoxConstraints(minHeight: BoxLook.quickNote.least),
        decoration: BoxDecoration(
          color: palette.page,
          borderRadius: BorderRadius.circular(BoxLook.quickNote.radius),
          border: PixelBorder.allOf(context, color: palette.line2),
        ),
        child: Text(
          noAnswer,
          style: TextStyle(
            fontSize: BoxLook.quickNote.fontSize,
            height: Fonts.height,
            color: palette.ink3,
          ),
        ),
      ),
    };
    final words = MessageBox(
      draft: feedbackDraft,
      hint: '',
      label: _wrong,
      look: BoxLook.quickNote,
      focus: wordsFocus,
      takesImages: false,
      clip: false,
      chips: false,
      send: BoxSend.none,
      enterSends: false,
      onEnter: canSend ? () => unawaited(send()) : null,
      ground: palette.page,
      // To Ruddr's makers, never to an agent of yours.
      lists: BoxLists.none,
      growsUp: false,
    );
    // Why it stayed, under your words, opening in and folding away.
    final line = Fold(
      fades: true,
      child: switch (said.value) {
        final said? => Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text(
            said,
            style: TextStyle(
              fontSize: phone ? FontSizes.m : FontSizes.s,
              height: Fonts.height,
              color: palette.negative,
            ),
          ),
        ),
        null => null,
      },
    );
    final body = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Bug and Idea's row of kinds joins here (feedback/p1, p2).
        label(_answers, aside: "Cut what you don't want to send"),
        const SizedBox(height: 7),
        quote,
        const SizedBox(height: 16),
        label(_wrong),
        const SizedBox(height: 7),
        words,
        line,
      ],
    );
    final to = Text(
      [
        "To Ruddr's makers, privately, with no account.",
        if (version.isNotEmpty) 'Ruddr $version goes with it.',
      ].join(' '),
      style: TextStyle(
        fontSize: phone ? FontSizes.m : FontSizes.s,
        height: Fonts.height,
        color: palette.ink3,
      ),
    );
    final sendIt = Button(
      label: onItsWay != null ? 'Sending…' : 'Send it',
      look: ButtonLook.ink,
      tall: phone,
      wide: phone,
      onPressed: canSend && !sending.value ? () => unawaited(send()) : null,
    );
    final line1 = BorderSide(color: palette.line);
    if (phone) {
      return SheetPanel(
        width: width,
        padding: EdgeInsets.zero,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            WindowSheetHead(title: title, onClose: close),
            const SizedBox(height: 16),
            // Whom it goes to scrolls with the rest, Send it standing in
            // reach under them, over the keyboard too.
            Flexible(
              child: GlideScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [body, const SizedBox(height: 14), to],
                ),
              ),
            ),
            const SizedBox(height: 14),
            sendIt,
          ],
        ),
      );
    }
    return SheetPanel(
      width: width,
      padding: EdgeInsets.zero,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 46,
            padding: const EdgeInsets.fromLTRB(18, 0, 10, 0),
            decoration: BoxDecoration(
              border: PixelBorder.of(context, bottom: line1),
            ),
            child: WindowSheetHead(title: title, onClose: close),
          ),
          Flexible(
            child: GlideScrollView(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
                child: body,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(18, 10, 14, 12),
            decoration: BoxDecoration(
              border: PixelBorder.of(context, top: line1),
            ),
            child: Row(
              spacing: 8,
              children: [
                Expanded(child: to),
                Button(
                  label: 'Cancel',
                  look: ButtonLook.ghost,
                  onPressed: close,
                ),
                sendIt,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// What stands over the quote's words, inside its box (`.fb-quote >
/// small`): its agent's mark and name, the model it ran on where the app
/// knows it, and its time, as its bubble stamps it.
class _AnswerHead extends HookConsumerWidget {
  const _AnswerHead({required this.answer});

  final QuotedAnswer answer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final hours = Hours.of(context);
    final agent = (ref.watch(agentsProvider).value ?? Agents.none).of(
      answer.agent,
    );
    final now = ref.watch(clockProvider).now();
    return Row(
      spacing: 6,
      children: [
        Glyph(agentMarkOf(agent), size: 13, color: palette.ink3),
        Flexible(
          child: Text(
            [
              agent.name,
              ?answer.runsOn?.model,
              stampLabel(answer.at, now, hours),
            ].join(' · '),
            style: TextStyle(
              fontSize: FontSizes.s,
              height: Fonts.height,
              color: palette.ink3,
            ),
          ),
        ),
      ],
    );
  }
}
