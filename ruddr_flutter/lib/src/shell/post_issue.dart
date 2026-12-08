import 'dart:async';
import 'dart:ui' show BoxWidthStyle;

import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/project.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/fold.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import 'notes_state.dart';

// Post as an issue (flags.md; design page 25's post): any note, a flag
// among them, as one new issue in its project's repository on GitHub, as
// you. Post's own sheet, with what waits for GitHub, comes with the GitHub
// round; this one holds the one issue.

/// What Post as an issue's Text starts as for [note]: its text, and for a
/// flag where it came from, "Flagged by Ruddr Coordinator with L186.",
/// [chat] its chat's name.
String issueBodyOf(Note note, {String? chat}) {
  final by = note.by;
  final text = note.text.trim();
  if (by == null) return text;
  final from = chat ?? 'chat ${by.chat.value}';
  final origin = switch (by.unit) {
    final unit? => 'Flagged by $from with $unit.',
    null => 'Flagged by $from.',
  };
  return text.isEmpty ? origin : '$text\n\n$origin';
}

/// Post as an issue's sheet over the window, the phone's sheet on the
/// phone (design page 25's `.postsh`): Post, then where it goes, "One new
/// issue, to ruddr, as you. GitHub tells the repository's watchers.", then
/// its Title and its Text, yours to change, starting as [note]'s
/// ([issueBodyOf]); then Cancel and Post. Post sends it
/// ([NotesNotifier.post]) and closes it once GitHub has it, the note gone
/// and its toast naming the issue; one refused stays open, the line under
/// the Text saying why, until you post again. An empty title posts
/// nothing. It reads the project and the chat itself.
class PostIssueSheet extends HookConsumerWidget {
  const PostIssueSheet({super.key, required this.note, required this.close});

  final Note note;
  final VoidCallback close;

  /// How wide it is over the window (`.postsh`).
  static const width = 540.0;

  /// Its head, and the tip and the label of what opens it.
  static const title = 'Post as an issue';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final phone = Popover.inSheet(context);
    final repository = ref.watch(
      projectsProvider.select(
        (all) => all.value
            ?.where((project) => project.id == note.project)
            .firstOrNull
            ?.gitHubName,
      ),
    );
    final named = switch (note.by) {
      final by? => flaggedBy(ref.read(chatsProvider).value ?? [], by.chat),
      null => null,
    }?.name;
    final titleField = useTextEditingController(text: note.title.trim());
    final body = useTextEditingController(text: issueBodyOf(note, chat: named));
    final titleFocus = useFocusNode(debugLabel: 'Issue title');
    useEffect(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) titleFocus.requestFocus();
      });
      return null;
    }, const []);
    final refusal = useState<String?>(null);
    final posting = useState(false);

    Future<void> post() async {
      final title = titleField.text.trim();
      if (posting.value || title.isEmpty) return;
      posting.value = true;
      refusal.value = null;
      try {
        await ref
            .read(notesProvider(note.project).notifier)
            .post(note.id, title: title, body: body.text.trim());
      } on Refused catch (refused) {
        if (!context.mounted) return;
        posting.value = false;
        refusal.value = refused.reason;
        return;
      } catch (error, stack) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stack,
            library: 'ruddr',
            context: ErrorDescription('while posting an issue'),
          ),
        );
        if (!context.mounted) return;
        posting.value = false;
        return;
      }
      if (!context.mounted) return;
      close();
    }

    final label = TextStyle(fontSize: FontSizes.xs, color: palette.ink3);
    return SheetPanel(
      width: width,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          const SheetHead(glyph: Glyphs.issue, title: 'Post'),
          Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: 'One new issue, to '),
                TextSpan(
                  text: repository ?? '',
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                    color: palette.ink2,
                  ),
                ),
                const TextSpan(
                  text: ', as you. GitHub tells the repository\'s watchers.',
                ),
              ],
            ),
            style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 5,
            children: [
              Text('Title', style: label),
              _IssueField(
                controller: titleField,
                focus: titleFocus,
                label: 'Title',
                style: TextStyle(fontSize: FontSizes.m, color: palette.ink),
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 5,
            children: [
              Text('Text', style: label),
              _IssueField(
                controller: body,
                label: 'Text',
                lines: phone ? 6 : 10,
                style: TextStyle(
                  fontSize: FontSizes.s,
                  height: 1.55,
                  color: palette.ink2,
                ),
              ),
              // Why it stays, under it, opening in and folding away.
              Fold(
                fades: true,
                child: switch (refusal.value) {
                  final refused? => Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      refused,
                      style: TextStyle(
                        fontSize: FontSizes.s,
                        color: palette.negative,
                      ),
                    ),
                  ),
                  null => null,
                },
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              spacing: 8,
              children: [
                Button(
                  label: 'Cancel',
                  look: ButtonLook.ghost,
                  tall: phone,
                  onPressed: close,
                ),
                Button(
                  label: 'Post',
                  glyph: Glyphs.issue,
                  look: ButtonLook.ink,
                  tall: phone,
                  onPressed: () => unawaited(post()),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One of Post's fields (`.postsh .in`), on the well: its words yours to
/// change, [lines] at the most before it scrolls, at least four for more
/// than one.
class _IssueField extends StatelessWidget {
  const _IssueField({
    required this.controller,
    required this.label,
    required this.style,
    this.focus,
    this.lines = 1,
  });

  final TextEditingController controller;
  final FocusNode? focus;
  final String label;
  final TextStyle style;
  final int lines;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Semantics(
      label: label,
      textField: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: ControlDecoration(color: palette.well),
        child: Material(
          type: MaterialType.transparency,
          child: TextField(
            controller: controller,
            focusNode: focus,
            selectionWidthStyle: BoxWidthStyle.tight,
            minLines: lines > 1 ? 4 : 1,
            maxLines: lines,
            keyboardType: lines > 1
                ? TextInputType.multiline
                : TextInputType.text,
            cursorColor: palette.ink,
            style: style,
            decoration: const InputDecoration(
              isCollapsed: true,
              contentPadding: EdgeInsets.zero,
              border: InputBorder.none,
            ),
          ),
        ),
      ),
    );
  }
}

/// The chat named [id] among [chats], for a flag's line under it.
Chat? flaggedBy(List<Chat> chats, ChatId id) =>
    chats.where((chat) => chat.id == id).firstOrNull;
