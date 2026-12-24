import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/role.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/fold.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import 'chat_menu.dart';
import 'chat_name.dart';
import 'new_team.dart';
import 'roles_view.dart';
import 'team.dart';
import 'on_its_way.dart';

// Save as a template (agents.md, *A chat's menu*; S101): a running team,
// picked by its coordinator in Teams' + in Roles and teams (small-r4/p2 A),
// written as a team template, the project's own or yours, for New team to
// start from.

/// Whether Teams' + offers [chat]'s team to save as a template: a
/// coordinator, with a member among [chats] that hasn't ended.
bool savesAsTemplate(Chat chat, List<Chat> chats) =>
    chat.coordinator == null &&
    membersOf(chat, chats).any((member) => !hasEnded(member));

/// Save as a template's sheet, opening as [asked] changes from where it
/// stands, which takes no room, as Delete's does.
class SaveTemplatePopover extends HookWidget {
  const SaveTemplatePopover({
    super.key,
    required this.chat,
    required this.asked,
    this.onOpen,
  });

  final ChatId chat;
  final int asked;
  final ValueChanged<bool>? onOpen;

  @override
  Widget build(BuildContext context) {
    // Whether it is open: it closes as its folding starts, however it
    // closes, which its sheet hears.
    final open = useValueNotifier(false);
    return Popover(
      sheetWidth: SaveTemplateSheet.width,
      openOn: asked,
      onOpen: (opened) {
        open.value = opened;
        onOpen?.call(opened);
      },
      anchor: (context, toggle) => const SizedBox.shrink(),
      panel: (context, close) =>
          SaveTemplateSheet(chat: chat, close: close, open: open),
    );
  }
}

/// Save as a template's sheet, as Delete's is drawn: its head, then where
/// the template goes, its place's chip, the project's own first, and its
/// name's field, holding the team's name as it stands, selected; then
/// Cancel and Save. Enter in the field saves too, and Esc leaves. A name
/// that can't be a template's, or one its place has already, stays in the
/// field, the line under it saying why until you change it; another is
/// written through the server's Save as a template, and the sheet closes.
/// It reads the chat itself, and closes once the chat is gone.
///
/// A save waits for the templates its place has, to tell a name taken. It
/// is what was asked as Save was pressed, its name and its place, and goes
/// once the sheet closes, as [open] tells it does, or as its name or place
/// changes: a save Cancel left, or one asked with another name or place,
/// writes nothing. Saving again asks anew.
class SaveTemplateSheet extends HookConsumerWidget {
  const SaveTemplateSheet({
    super.key,
    required this.chat,
    required this.close,
    required this.open,
  });

  final ChatId chat;
  final VoidCallback close;
  final ValueListenable<bool> open;

  /// How wide it is over the window, as Delete's.
  static const width = DeleteSheet.width;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final chat = ref.watch(
      chatsProvider.select(
        (chats) =>
            chats.value?.where((each) => each.id == this.chat).firstOrNull,
      ),
    );
    final name = chat?.name ?? '';
    final place = useState(
      chat?.projectId == null ? TemplatePlace.yours : TemplatePlace.project,
    );
    final field = useTextEditingController.fromValue(
      TextEditingValue(
        text: name,
        selection: TextSelection(baseOffset: 0, extentOffset: name.length),
      ),
    );
    final focus = useFocusNode(debugLabel: 'Template name');
    // Its field takes the keys as it opens, from the composer too.
    useEffect(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) focus.requestFocus();
      });
      return null;
    }, const []);
    final refusal = useState<String?>(null);
    // The save waiting for its place's templates, which another save, a
    // change of its name or place, or the sheet's closing takes back.
    final asked = useState<({String name, TemplatePlace place})?>(null);
    // What it says goes as you change the name, and so does a save asked
    // with the name before.
    useEffect(() {
      var last = field.text;
      void changed() {
        if (field.text == last) return;
        last = field.text;
        refusal.value = null;
        asked.value = null;
      }

      field.addListener(changed);
      return () => field.removeListener(changed);
    }, [field]);
    // Closing, by Cancel, Esc or anything else, as its fold starts.
    useEffect(() {
      void closed() {
        if (!open.value) asked.value = null;
      }

      open.addListener(closed);
      return () => open.removeListener(closed);
    }, [open]);
    // The templates read on Save, once they've been on their way a while:
    // the piece's line under the name, where a refusal stands (loading.md).
    final checking = useOnItsWay(asked.value);
    if (chat == null) return const SizedBox.shrink();
    final phone = Popover.inSheet(context);

    void leave() {
      asked.value = null;
      close();
    }

    Future<void> save() async {
      final made = memberNameOf(field.text);
      if (made == null) {
        asked.value = null;
        refusal.value = 'Letters, digits, - and _, up to 32';
        return;
      }
      final request = (name: made, place: place.value);
      asked.value = request;
      final List<TeamTemplate> teams;
      try {
        teams = await ref.read(backendProvider).teams(project: chat.projectId);
      } catch (error, stack) {
        if (context.mounted && identical(asked.value, request)) {
          asked.value = null;
          // Save reads them again.
          refusal.value = [
            "Couldn't read the roles",
            ?whyOf(error),
          ].join(' · ');
        }
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stack,
            library: 'ruddr',
            context: ErrorDescription("while reading a team's templates"),
          ),
        );
        return;
      }
      if (!context.mounted || !identical(asked.value, request)) return;
      asked.value = null;
      if (teams.any(
        (team) => team.name == request.name && team.placed == request.place,
      )) {
        refusal.value = switch (request.place) {
          TemplatePlace.project =>
            '${chat.project} has a team template by that name',
          TemplatePlace.yours => 'You have a team template by that name',
        };
        return;
      }
      close();
      ref
          .read(chatActionsProvider)
          .saveAsTemplate(chat.id, request.name, request.place);
    }

    return SheetPanel(
      width: width,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          SheetHead(glyph: Glyphs.role, title: 'Save $name as a template'),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                spacing: 10,
                children: [
                  PlaceChip(
                    place: place.value,
                    project: chat.projectId == null ? null : chat.project,
                    onChosen: (chosen) {
                      if (chosen != place.value) asked.value = null;
                      place.value = chosen;
                      refusal.value = null;
                    },
                  ),
                  Flexible(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: NameField(
                        field: field,
                        focus: focus,
                        look: NameFieldLook.ringed,
                        style: TextStyle(
                          fontSize: phone ? FontSizes.m : FontSizes.s,
                          color: palette.ink,
                        ),
                        onKeep: () => unawaited(save()),
                        onLeave: leave,
                      ),
                    ),
                  ),
                ],
              ),
              // Why the name stays, under it, opening in and folding away.
              Fold(
                fades: true,
                child: switch ((refusal.value, checking)) {
                  (final refused?, _) => Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      refused,
                      style: TextStyle(
                        fontSize: FontSizes.s,
                        color: palette.negative,
                      ),
                    ),
                  ),
                  (null, _?) => const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: OnItsWayLine(what: 'Reading the roles'),
                  ),
                  _ => null,
                },
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              spacing: 8,
              children: [
                Button(
                  label: 'Cancel',
                  look: ButtonLook.ghost,
                  tall: phone,
                  onPressed: leave,
                ),
                Button(
                  label: 'Save',
                  look: ButtonLook.ink,
                  tall: phone,
                  onPressed: () => unawaited(save()),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
