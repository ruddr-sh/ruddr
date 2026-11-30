import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/agents.dart';
import '../model/chat.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/avatar.dart';
import '../widgets/beam.dart';
import '../widgets/floating.dart';
import '../widgets/pointer_gate.dart';
import '../widgets/popover.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_pixels.dart';
import 'composer_text.dart';
import 'image_marks.dart';
import 'list_groups.dart';
import 'open_chat.dart';
import 'team.dart';
import 'time.dart';

// Mentions (mentions.md; design page 16, v2; A85): @ in any box opens the
// agents you can mention, this chat's team first, then every chat the rail
// lists; a pick is a chip in your words, written out as `@name (chat N)` as
// the words leave the box, which is all the agent gets; and every message
// draws a mention as a chip, a click away from its chat.

/// An agent a mention names: its [chat], by the [name] the mention calls
/// it.
@immutable
final class Mention {
  const Mention(this.chat, this.name);

  final ChatId chat;
  final String name;

  /// The mention as your words go out of the box, and as the agent gets
  /// them (mentions.md, *A mention sends nothing anywhere*):
  /// `@app-implementer (chat 8)`.
  String get written => '@$name (chat ${chat.value})';

  @override
  bool operator ==(Object other) =>
      other is Mention && other.chat == chat && other.name == name;

  @override
  int get hashCode => Object.hash(chat, name);

  @override
  String toString() => 'Mention(${chat.value}, $name)';
}

/// [chat]'s team, as an @ in a box of its names it, each by its name there
/// (SPEC §20, *Names*): a coordinator's members, and a member's coordinator,
/// `coordinator`, then its siblings, as [chats] have them; those whose chats
/// ended left out. A chat in no team has none.
List<Mention> teamOf(Chat chat, List<Chat> chats) {
  final byId = {for (final each in chats) each.id: each};
  bool live(ChatId id) => switch (byId[id]) {
    final member? => !hasEnded(member),
    null => false,
  };
  final coordinator = byId[chat.coordinator];
  if (chat.coordinator == null) {
    return [
      for (final member in chat.members)
        if (live(member.chat)) Mention(member.chat, member.name),
    ];
  }
  return [
    if (coordinator != null) Mention(coordinator.id, 'coordinator'),
    for (final member in coordinator?.members ?? const <Member>[])
      if (member.chat != chat.id && live(member.chat))
        Mention(member.chat, member.name),
  ];
}

/// The chats the list @ opens has after [open]'s team, under Every chat:
/// those the rail lists, as it parts them with no row leading for its dot
/// ([needsYouFirst]), but [open], its team and those not titled yet.
List<Chat> everyChatFor(Chat? open, List<Chat> chats) {
  final team = {
    if (open != null)
      for (final mention in teamOf(open, chats)) mention.chat,
  };
  return [
    for (final chat in listedChats(needsYouFirst(chats)))
      if (chat.id != open?.id && !team.contains(chat.id) && chat.titled) chat,
  ];
}

/// Every chat the app lists by its number, archived and ended ones too, each
/// by its name as it is now: what a chat written by its number, `chat 26`,
/// names (mentions.md, *A chat written by its number is its chip too*;
/// L181).
@immutable
final class ChatNames {
  const ChatNames._(this._names);

  factory ChatNames.of(List<Chat> chats) =>
      ChatNames._({for (final chat in chats) chat.id: chat.name});

  static const none = ChatNames._({});

  final Map<ChatId, String> _names;

  /// Chat [number] as a mention of it, by its name now; null for a number
  /// the app lists no chat by.
  Mention? numbered(int number) => switch (_names[ChatId(number)]) {
    final name? => Mention(ChatId(number), name),
    null => null,
  };

  bool get isEmpty => _names.isEmpty;

  @override
  bool operator ==(Object other) =>
      other is ChatNames && mapEquals(other._names, _names);

  @override
  int get hashCode => Object.hashAllUnordered(
    _names.entries.map((each) => Object.hash(each.key, each.value)),
  );
}

/// The chats the app lists by their numbers ([ChatNames]), as they are now.
final chatNamesProvider = Provider<ChatNames>(
  (ref) => ChatNames.of(ref.watch(chatsProvider).value ?? const <Chat>[]),
);

/// A chat written by its number, as agents write one: `chat 26` or
/// `chat:26`, its first letter in either case, its number the first group;
/// or a list of them, `chats 16 and 25` or `chats 16, 25, and 27`, with `or`
/// for `and` too, the list after `chats ` the second group (L185). It
/// comes after no letter, digit, `_`, `-`, `@` or `/`, and before no letter,
/// digit or `_`, so that `chat 26's` leaves its 's, and `webchat 2` or
/// `chat 26th` names none.
final chatNumbers = RegExp(
  r'(?<![A-Za-z0-9_@/-])[Cc]hat'
  r'(?:[ :]([0-9]+)|s ([0-9]+(?:, [0-9]+)*,? (?:and|or) [0-9]+))'
  r'(?![A-Za-z0-9_])',
);

/// The numbers in a list of chats ([chatNumbers]' second group).
final chatListNumbers = RegExp('[0-9]+');

/// What the app lists that a mention can name, as a box and a message read
/// it, for the chat [open] (mentions.md, *Every message draws its mentions
/// as chips*): each chat by the names a mention written out may call it
/// ([names]), each name a bare @ gives to its chat ([bare]): [open]'s
/// team's first, then the chats' under Every chat, in the rail's order; and
/// each chat by its number ([chats]).
@immutable
final class MentionTargets {
  const MentionTargets._(this.names, this.bare, this.chats);

  factory MentionTargets.of(Chat? open, List<Chat> chats) {
    final names = <ChatId, Set<String>>{};
    void name(ChatId chat, String name) => (names[chat] ??= {}).add(name);
    for (final chat in chats) {
      if (chat.titled) name(chat.id, chat.name);
      if (chat.memberName case final member?) name(chat.id, member);
      if (chat.members.isNotEmpty) name(chat.id, 'coordinator');
      for (final member in chat.members) {
        name(member.chat, member.name);
      }
    }
    final bare = <String, ChatId>{};
    if (open != null) {
      for (final mention in teamOf(open, chats)) {
        bare.putIfAbsent(mention.name, () => mention.chat);
      }
    }
    for (final chat in everyChatFor(open, chats)) {
      bare.putIfAbsent(chat.name, () => chat.id);
    }
    return MentionTargets._(names, bare, ChatNames.of(chats));
  }

  static const none = MentionTargets._({}, {}, ChatNames.none);

  /// The names each chat may be written out by: its title, its name in its
  /// team, and `coordinator` for a team's coordinator.
  final Map<ChatId, Set<String>> names;

  /// The chat each name a bare @ names.
  final Map<String, ChatId> bare;

  /// Every chat the app lists, by its number.
  final ChatNames chats;

  /// The mention written out as `@<name> (chat <chat>)`, where [chat] is
  /// one the app lists and [name] one it goes by; else null.
  Mention? writtenAs(String name, ChatId chat) =>
      (names[chat]?.contains(name) ?? false) ? Mention(chat, name) : null;

  @override
  bool operator ==(Object other) =>
      other is MentionTargets &&
      mapEquals(other.bare, bare) &&
      other.chats == chats &&
      other.names.length == names.length &&
      names.entries.every(
        (entry) => setEquals(other.names[entry.key], entry.value),
      );

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(
      bare.entries.map((e) => Object.hash(e.key, e.value)),
    ),
    names.length,
    chats,
  );
}

/// What a mention can name in words for a chat's agent (MentionTargets): its
/// team, and the chats the rail lists, as they are now; the rail's alone
/// for none.
final mentionTargetsProvider = Provider.family<MentionTargets, ChatId?>((
  ref,
  chat,
) {
  final chats = ref.watch(chatsProvider).value ?? const <Chat>[];
  return MentionTargets.of(
    chats.where((each) => each.id == chat).firstOrNull,
    chats,
  );
});

/// The chat whose agent the words under it are for, whose team a mention
/// names first, in a box's list and in the words drawn (A85, round 1): a
/// chat's own view, and its threads, and a decision's or a page's chat,
/// wherever it shows, beside another chat or over it. What it holds shows
/// elsewhere goes with it, as a theme does: a popover's sheet over the
/// window or on the phone, a route of its own, as a phone decision's answer
/// sheet (round 2).
class MentionsFor extends InheritedTheme {
  const MentionsFor({super.key, required this.chat, required super.child});

  @override
  Widget wrap(BuildContext context, Widget child) =>
      MentionsFor(chat: chat, child: child);

  final ChatId? chat;

  /// The chat the words at [context] are for: the nearest [MentionsFor]'s,
  /// else the chat open.
  static ChatId? of(BuildContext context, WidgetRef ref) =>
      switch (context.dependOnInheritedWidgetOfExactType<MentionsFor>()) {
        final scope? => scope.chat,
        null => ref.watch(openChatIdProvider),
      };

  @override
  bool updateShouldNotify(MentionsFor oldWidget) => oldWidget.chat != chat;
}

/// A mention written out, `@name (chat N)`: its name and its chat's number
/// the groups. Its @ comes after no letter, digit, `_`, `-` or other @, as
/// an @ that names someone does (SPEC §20, *Names*).
final writtenMentions = RegExp(
  r'(?<![A-Za-z0-9_@-])@([^@\n]{1,80}?) \(chat ([0-9]+)\)',
);

/// Where each mention stands in a box's words (A85), as an image's mark
/// does (A66): a character of its own from Unicode's private use area,
/// below the images' marks, which the field draws as the mention's chip
/// ([MentionChip]). The words write each out as its mention as they leave
/// the box, and a mention written out comes back into it as its mark. The
/// same mention keeps its mark while the app runs.
const _firstMark = 0xE001, _lastMark = 0xE0FF;

/// Whether [unit], a UTF-16 code unit of a box's words, is a mention's
/// mark.
bool isMentionMark(int unit) => unit >= _firstMark && unit <= _lastMark;

/// The mentions' marks, one for each mention, for as long as the app runs.
final mentionMarksProvider = Provider<MentionMarks>((ref) => MentionMarks());

class MentionMarks {
  final _marks = <Mention, String>{};
  final _mentions = <int, Mention>{};

  /// The mark given last, which the next follows.
  int? _last;

  /// [mention]'s mark: its own, given it now if it has none.
  String markOf(Mention mention) => _marks[mention] ??= _give(mention);

  String _give(Mention mention) {
    final unit = _last = switch (_last) {
      final last? when last < _lastMark => last + 1,
      _ => _firstMark,
    };
    // Round the range again, a mark names the mention given it last.
    if (_mentions[unit] case final had?) _marks.remove(had);
    _mentions[unit] = mention;
    return String.fromCharCode(unit);
  }

  /// The mention [unit] is the mark of, if any.
  Mention? of(int unit) => _mentions[unit];

  /// [text], a box's words with their mentions' marks, as they go out of
  /// it: each mark its mention written out ([Mention.written]), and a mark
  /// of none taken out.
  String writtenOut(String text) {
    if (!text.codeUnits.any(isMentionMark)) return text;
    final out = StringBuffer();
    for (final unit in text.codeUnits) {
      if (!isMentionMark(unit)) {
        out.writeCharCode(unit);
      } else if (_mentions[unit] case final mention?) {
        out.write(mention.written);
      }
    }
    return out.toString();
  }

  /// [text], words as a box keeps them, as its field holds them: each
  /// mention written out of a chat [targets] has, by a name it goes by, its
  /// mark; anything else as it is.
  String markedIn(String text, MentionTargets targets) {
    if (!text.contains('(chat ')) return text;
    return text.replaceAllMapped(writtenMentions, (match) {
      final mention = targets.writtenAs(
        match[1]!,
        ChatId(int.parse(match[2]!)),
      );
      return mention == null ? match[0]! : markOf(mention);
    });
  }
}

/// Where an @ you are typing in [value] stands, and what you typed after it
/// up to the caret: an @ after no letter, digit, `_`, `-` or other @, on
/// the caret's line, with no mark between it and the caret, at most
/// [_longest] before it. None while words are selected.
({int start, String query})? mentionQueryIn(TextEditingValue value) {
  final selection = value.selection;
  if (!selection.isValid || !selection.isCollapsed) return null;
  final text = value.text;
  final caret = selection.baseOffset;
  if (caret > text.length) return null;
  for (var at = caret - 1; at >= 0 && caret - at <= _longest + 1; at--) {
    final unit = text.codeUnitAt(at);
    if (unit == _newline || isMentionMark(unit) || isImageMark(unit)) {
      return null;
    }
    if (unit != _at) continue;
    if (at > 0 && _namesWith.contains(text.codeUnitAt(at - 1))) return null;
    return (start: at, query: text.substring(at + 1, caret));
  }
  return null;
}

/// How much you may type after an @ while its list is open.
const _longest = 40;

const _at = 0x40, _newline = 0x0A;

/// The characters an @ that names someone comes after none of.
final _namesWith = {
  ...'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-@'
      .codeUnits,
};

/// One agent the list @ opens can mention (design page 16's `.ml-r`): its
/// [chat], the [mention] a pick makes, what it is ([about]) and how it
/// stands ([stands]); one of the chat's team ([team]) or another chat.
@immutable
final class Mentionable {
  const Mentionable({
    required this.chat,
    required this.mention,
    required this.about,
    required this.stands,
    required this.team,
  });

  final Chat chat;
  final Mention mention;
  final String about;
  final String stands;
  final bool team;
}

/// What the list @ opens in a box of [open]'s lists at [now]
/// (mentions/p2 B; the coordinator's answer on A85): [open]'s team first,
/// each member as `member`, then what it runs on, and how hc says it
/// stands, and its coordinator as a chat is; then every chat under Every
/// chat ([everyChatFor]), each as its project, its role, then what its agent
/// says it is doing, and the rail row's time. A member's agent is named as
/// [agents] name it (A147).
List<Mentionable> mentionablesFor(
  Chat? open,
  List<Chat> chats,
  DateTime now, {
  Agents agents = Agents.none,
}) {
  final byId = {for (final chat in chats) chat.id: chat};
  String aboutChat(Chat chat) => [
    chat.project,
    ?chat.role,
    if (chat.status case final status? when status.isNotEmpty) status,
  ].join(' · ');
  String standsWord(Chat chat) {
    final (word, _) = StatusWord.of(chat, ended: false);
    return word.isEmpty ? word : word[0].toUpperCase() + word.substring(1);
  }

  return [
    if (open != null)
      for (final mention in teamOf(open, chats))
        if (byId[mention.chat] case final chat?)
          Mentionable(
            chat: chat,
            mention: mention,
            about: chat.coordinator == null
                ? aboutChat(chat)
                : 'member · ${chat.runsOn?.label ?? agents.of(chat.kind).name}',
            stands: standsWord(chat),
            team: true,
          ),
    for (final chat in everyChatFor(open, chats))
      Mentionable(
        chat: chat,
        mention: Mention(chat.id, chat.name),
        about: aboutChat(chat),
        stands: switch (chat.latestAt) {
          final at? => whenLabel(at, now),
          null => '',
        },
        team: false,
      ),
  ];
}

/// A row [query] finds, and where: in its name, else in what it is.
typedef Found = ({Mentionable row, TextRange inName, TextRange inAbout});

/// Those of [rows] that [query] finds, in their order: each whose name, or
/// what it is, holds it, whatever its case, a `-`, an `_` and a space
/// alike (design page 16: `@app-r` finds "its app round").
List<Found> findMentions(List<Mentionable> rows, String query) {
  final sought = _loose(query);
  TextRange where(String text) {
    if (sought.isEmpty) return TextRange.empty;
    final loose = _loose(text);
    // Read alike, it is as long as it was written, so the place holds.
    if (loose.length != text.length) return TextRange.empty;
    final at = loose.indexOf(sought);
    return at < 0
        ? TextRange.empty
        : TextRange(start: at, end: at + sought.length);
  }

  return [
    for (final row in rows)
      if (sought.isEmpty ||
          _loose(row.mention.name).contains(sought) ||
          _loose(row.about).contains(sought))
        (
          row: row,
          inName: where(row.mention.name),
          inAbout: _loose(row.mention.name).contains(sought)
              ? TextRange.empty
              : where(row.about),
        ),
  ];
}

/// [text] as the list reads it against what you typed: lower case, `-` and
/// `_` as spaces.
String _loose(String text) =>
    text.toLowerCase().replaceAll(RegExp('[-_]'), ' ');

/// The list @ opens in a box whose field [controller] holds (mentions.md,
/// *@ names another agent*), for its place's [MessageBox]: it shows over the
/// box while what you type after an @ finds an agent, and grows from it as
/// a popover does and folds back into it as it closes (motion.md, *Sheets,
/// menus and popovers*). ↑ and ↓ move through it, Enter or Tab picks, as a
/// click or a tap does, and Escape closes it and keeps the @. A pick takes
/// the @ and what you typed after it for the mention's chip, a space after
/// it. It lists the team of the chat the box's words are for first
/// ([MentionsFor]), and shows only while the box's field has [focus], so
/// that a box in a view that doesn't take input, such as a chat's preview,
/// shows none.
MentionPicker useMentionPicker(
  BuildContext context,
  WidgetRef ref,
  ComposerText controller,
  FocusNode focus,
) {
  final marks = ref.read(mentionMarksProvider);
  final focused = useListenableSelector(focus, () => focus.hasFocus);
  final at = useListenableSelector(
    controller,
    () => focused ? mentionQueryIn(controller.value) : null,
  );
  // The @ Escape closed the list of, while you type after it.
  final dismissed = useState<int?>(null);
  useEffect(() {
    void heard() {
      final start = dismissed.value;
      if (start != null && mentionQueryIn(controller.value)?.start != start) {
        dismissed.value = null;
      }
    }

    controller.addListener(heard);
    return () => controller.removeListener(heard);
  }, [controller]);
  final open = at != null && dismissed.value != at.start;
  final List<Found> found;
  if (open) {
    final chats = ref.watch(chatsProvider).value ?? const <Chat>[];
    final rows = mentionablesFor(
      switch (MentionsFor.of(context, ref)) {
        final chat? => chats.where((each) => each.id == chat).firstOrNull,
        null => null,
      },
      chats,
      ref.read(clockProvider).now(),
      agents: ref.watch(agentsProvider).value ?? Agents.none,
    );
    found = findMentions(rows, at.query);
  } else {
    found = const [];
  }
  // The row picked by the keys or the pointer, while you type the same.
  final chosen = useState((start: -1, query: '', index: 0));
  final selected =
      open && chosen.value.start == at.start && chosen.value.query == at.query
      ? math.min(chosen.value.index, math.max(0, found.length - 1))
      : 0;

  final portal = useMemoized(OverlayPortalController.new);
  final motion = Motion.of(context);
  final growth = useAnimationController(duration: motion.short);
  growth.duration = motion.short;
  final growing = useMemoized(() => Motion.curved(growth), [growth]);
  useEffect(() => growing.dispose, [growing]);
  // What it last showed, which it folds back with.
  final shown = useRef<List<Found>>(const []);
  final shows = found.isNotEmpty;
  // What you type after the @ is semibold while it shows; the field builds
  // after this, with it.
  controller.mentioning = switch (at) {
    final at? when shows => TextRange(
      start: at.start,
      end: at.start + 1 + at.query.length,
    ),
    _ => null,
  };
  if (shows) shown.value = found;
  // What floats comes and goes once the frame that changed it is built, as
  // the portal takes no change while the tree builds.
  void after(VoidCallback change) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) change();
      });
  useEffect(() {
    // Its fold's end hides it, then and there, or, for a fold that takes no
    // time, as under reduced motion, which ends while the box builds, once
    // the frame is built: the list is gone from that frame already
    // ([MentionPicker.around]).
    void heard(AnimationStatus status) {
      if (!status.isDismissed || !portal.isShowing) return;
      if (SchedulerBinding.instance.schedulerPhase ==
          SchedulerPhase.persistentCallbacks) {
        after(() {
          if (growth.isDismissed && portal.isShowing) portal.hide();
        });
      } else {
        portal.hide();
      }
    }

    growth.addStatusListener(heard);
    return () => growth.removeStatusListener(heard);
  }, [growth]);
  useEffect(() {
    if (shows) {
      after(() {
        if (!portal.isShowing) portal.show();
      });
      growth.forward();
    } else {
      growth.reverse();
      // A reverse that takes no time doesn't report it ended.
      if (growth.isDismissed) {
        after(() {
          if (growth.isDismissed && portal.isShowing) portal.hide();
        });
      }
    }
    return null;
  }, [shows]);

  void pick(Mention mention) {
    final value = controller.value;
    final at = mentionQueryIn(value);
    if (at == null) return;
    final caret = value.selection.baseOffset;
    final mark = marks.markOf(mention);
    final spaced = caret < value.text.length && value.text[caret] == ' ';
    controller.value = TextEditingValue(
      text: value.text.replaceRange(at.start, caret, spaced ? mark : '$mark '),
      selection: TextSelection.collapsed(offset: at.start + mark.length + 1),
    );
  }

  void choose(int index) {
    if (at == null) return;
    chosen.value = (start: at.start, query: at.query, index: index);
  }

  return MentionPicker._(
    found: found,
    shown: shown.value,
    selected: selected,
    portal: portal,
    growing: growing,
    pick: pick,
    choose: choose,
    close: () {
      if (at != null) dismissed.value = at.start;
    },
    composing: () => controller.value.composing.isValid,
  );
}

/// The list @ opens in a box ([useMentionPicker]), as it stands.
final class MentionPicker {
  MentionPicker._({
    required this.found,
    required this._shown,
    required this.selected,
    required this._portal,
    required this._growing,
    required this._pick,
    required this._choose,
    required this._close,
    required this._composing,
  });

  /// The rows it shows; none while it is closed.
  final List<Found> found;

  /// Which of them Enter picks.
  final int selected;

  final List<Found> _shown;
  final OverlayPortalController _portal;
  final Animation<double> _growing;
  final void Function(Mention) _pick;
  final void Function(int) _choose;
  final VoidCallback _close;

  /// Whether an input method composes a word in the field, whose keys are
  /// its own.
  final bool Function() _composing;

  /// What it does with [event] while it is open: ↑ and ↓ move, Enter and
  /// Tab pick, Escape closes; null for a key it leaves to the field, and
  /// for every key while it is closed, or while an input method composes a
  /// word, whose Enter ends that word as it does where no list shows.
  KeyEventResult? key(KeyEvent event) {
    if (found.isEmpty || _composing()) return null;
    final key = event.logicalKey;
    final keys = {
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.arrowUp,
      LogicalKeyboardKey.enter,
      LogicalKeyboardKey.numpadEnter,
      LogicalKeyboardKey.tab,
      LogicalKeyboardKey.escape,
    };
    if (!keys.contains(key)) return null;
    if (event is KeyUpEvent) return KeyEventResult.handled;
    if (key == LogicalKeyboardKey.arrowDown) {
      _choose(math.min(selected + 1, found.length - 1));
    } else if (key == LogicalKeyboardKey.arrowUp) {
      _choose(math.max(selected - 1, 0));
    } else if (key == LogicalKeyboardKey.escape) {
      if (event is KeyDownEvent) _close();
    } else if (event is KeyDownEvent) {
      _pick(found[selected].row.mention);
    }
    return KeyEventResult.handled;
  }

  /// [box], with the list over it while it shows: as wide as the page has
  /// it on the desktop, and as the box on the phone. Once it has folded
  /// back, nothing of it stays, from the frame in which it closed. A click
  /// or a tap on it goes by the gate of the view [context] is in, as the
  /// box does ([PointerGate.around]), so that none reaches a box on its way
  /// out.
  Widget around(BuildContext context, Widget box) {
    final phone = FormFactor.of(context) == FormFactor.phone;
    return Floating(
      controller: _portal,
      place: (floated) => FloatAbove(
        gap: 8,
        span: phone,
        top: MediaQuery.paddingOf(floated).top,
      ),
      growth: _growing,
      floating: (floated) => found.isEmpty && _growing.isDismissed
          ? const SizedBox.shrink()
          : PointerGate.around(
              context,
              TextFieldTapRegion(
                child: MentionList(
                  found: _shown,
                  selected: found.isEmpty ? -1 : selected,
                  width: phone ? double.infinity : MentionList.desktopWidth,
                  onPick: (index) => _pick(_shown[index].row.mention),
                  onRest: (index) {
                    if (found.isNotEmpty) _choose(index);
                  },
                ),
              ),
            ),
      child: box,
    );
  }
}

/// The agents @ lists (design page 16's `.ml`): on the page's ground,
/// floating, This chat's team first, then Every chat, each agent's row its
/// avatar, its name over what it is, what you typed in either in bold, and
/// how it stands at its end; the row Enter picks on the hover's ground.
/// What doesn't fit scrolls.
class MentionList extends StatelessWidget {
  const MentionList({
    super.key,
    required this.found,
    required this.selected,
    required this.onPick,
    required this.onRest,
    this.width,
  });

  /// How wide it is on the desktop, as the page draws it.
  static const desktopWidth = 380.0;

  final List<Found> found;

  /// Which row Enter picks; none while it folds away.
  final int selected;

  /// Picks the row at the index given, as a click or a tap does.
  final ValueChanged<int> onPick;

  /// Makes the row at the index given the one Enter picks, as the pointer
  /// comes to it.
  final ValueChanged<int> onRest;

  /// Its width, or none for its place's.
  final double? width;

  /// How tall it grows at the most before it scrolls.
  static const _tallest = 320.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    const heading = EdgeInsets.fromLTRB(8, 6, 8, 4);
    final team = found.any((found) => found.row.team);
    final others = found.indexWhere((found) => !found.row.team);
    return Container(
      width: width,
      constraints: const BoxConstraints(maxHeight: _tallest),
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: palette.page,
        borderRadius: BorderRadius.circular(Radii.float),
        boxShadow: Shadows.float(Theme.of(context).brightness),
      ),
      child: GlideScrollView(
        bars: BarsAt.both,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 1,
          children: [
            for (final (index, each) in found.indexed) ...[
              if (index == 0 && team)
                ListSection("This chat's team", null, padding: heading),
              if (index == others)
                ListSection('Every chat', null, padding: heading),
              MentionRow(
                found: each,
                selected: index == selected,
                onTap: () => onPick(index),
                onRest: () => onRest(index),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// An agent's row in the list @ opens (design page 16's `.ml-r`), and in
/// the list a note is sent to an agent from (L153). The keys' row stays in
/// sight as they move through the list.
class MentionRow extends StatelessWidget {
  const MentionRow({
    super.key,
    required this.found,
    required this.selected,
    required this.onTap,
    required this.onRest,
  });

  final Found found;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onRest;

  @override
  Widget build(BuildContext context) =>
      KeptInSight(kept: selected, child: _row(context));

  Widget _row(BuildContext context) {
    final palette = Palette.of(context);
    final (:row, :inName, :inAbout) = found;
    // In the phone's sheet, at its sizes (L128), as Send to an agent's.
    final sheet = Popover.inSheet(context);
    TextSpan marked(String text, TextRange found, TextStyle style) => TextSpan(
      style: style,
      children: found.isCollapsed || !found.isValid
          ? [TextSpan(text: text)]
          : [
              TextSpan(text: found.textBefore(text)),
              TextSpan(
                text: found.textInside(text),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              TextSpan(text: found.textAfter(text)),
            ],
    );
    final small = TextStyle(fontSize: FontSizes.xs, color: palette.ink3);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => onRest(),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Semantics(
          button: true,
          selected: selected,
          label: row.mention.name,
          value: [
            row.about,
            row.stands,
          ].where((part) => part.isNotEmpty).join(', '),
          excludeSemantics: true,
          child: Container(
            constraints: BoxConstraints(minHeight: sheet ? SheetSizes.row : 0),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              color: selected ? palette.hover : null,
              borderRadius: BorderRadius.circular(Radii.control),
            ),
            child: Row(
              spacing: 10,
              children: [
                Avatar(
                  seed: row.chat.avatarSeed,
                  colors: AvatarPalettes.of(row.chat.palette),
                  size: 22,
                  ring: palette.page,
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text.rich(
                        marked(
                          row.mention.name,
                          inName,
                          TextStyle(
                            fontSize: sheet ? SheetSizes.words : FontSizes.s,
                            fontWeight: FontWeight.w500,
                            color: palette.ink,
                          ),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (row.about.isNotEmpty)
                        Text.rich(
                          marked(row.about, inAbout, small),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
                if (row.stands.isNotEmpty) Text(row.stands, style: small),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A mention in your words or an agent's (design page 16's `.mn`): the
/// agent's avatar and name in a pill, on the raised hover's ground, or on
/// [ground], as in your bubble the page's; [onTap] opens its chat, where it
/// opens one. Its type is the words' around it, at [fontSize] where they
/// give none. On a line ([line]), as a run's (L248), it is as tall as the
/// line, its avatar the line's faces' size.
class MentionChip extends ConsumerWidget {
  const MentionChip({
    super.key,
    required this.mention,
    this.ground,
    this.onTap,
    this.fontSize,
    this.line,
  });

  final Mention mention;
  final Color? ground;
  final VoidCallback? onTap;
  final double? fontSize;

  /// The height of the line it stands on, which it takes; null in words
  /// that wrap, as a message's.
  final double? line;

  /// How tall it is, on the desktop and on the phone.
  static const height = 20.0, phoneHeight = 22.0;

  /// Its avatar's size: a line's faces' on a line, else 16.
  static const lineFace = 14.0, face = 16.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final chat = ref.watch(
      chatsProvider.select(
        (chats) =>
            chats.value?.where((each) => each.id == mention.chat).firstOrNull,
      ),
    );
    final phone = FormFactor.of(context) == FormFactor.phone;
    final pill = BorderRadius.circular(999);
    final chip = Container(
      height: line ?? (phone ? phoneHeight : height),
      margin: const EdgeInsets.symmetric(horizontal: 1),
      padding: const EdgeInsets.fromLTRB(2, 0, 7, 0),
      decoration: BoxDecoration(
        color: ground ?? palette.hoverRaised,
        borderRadius: pill,
      ),
      // Its ring inside its edge, as an inset shadow is, so it takes no room.
      foregroundDecoration: BoxDecoration(
        borderRadius: pill,
        border: PixelBorder.allOf(context, color: palette.line2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          if (chat != null)
            Avatar(
              seed: chat.avatarSeed,
              colors: AvatarPalettes.of(chat.palette),
              size: line == null ? face : lineFace,
            )
          else
            const SizedBox(width: 2),
          // A name longer than the room its words give the chip ends in …,
          // as a row's does.
          Flexible(
            child: Text(
              mention.name,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: DefaultTextStyle.of(context).style.copyWith(
                fontSize: fontSize,
                fontWeight: FontWeight.w500,
                fontStyle: FontStyle.normal,
                decoration: TextDecoration.none,
                color: palette.ink,
                height: 1,
              ),
            ),
          ),
        ],
      ),
    );
    return Semantics(
      button: onTap != null,
      label: '@${mention.name}',
      excludeSemantics: true,
      child: onTap == null
          ? chip
          : MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(onTap: onTap, child: chip),
            ),
    );
  }
}

/// Opens [mention]'s chat, as a click on its chip does.
void openMentioned(WidgetRef ref, Mention mention) =>
    ref.read(openChatIdProvider.notifier).open(mention.chat);
