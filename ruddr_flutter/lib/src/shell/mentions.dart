import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/agents.dart';
import '../model/chat.dart';
import '../model/project.dart';
import '../model/shortcuts.dart';
import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/avatar.dart';
import '../widgets/beam.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_pixels.dart';
import 'files_state.dart' show filesWorktreesProvider;
import 'image_marks.dart';
import 'list_groups.dart';
import 'open_chat.dart';
import 'team.dart';
import 'time.dart';

// Mentions (mentions.md; design page 16, v2; A85): @ in any box opens the
// agents you can mention, this chat's team first, then every chat in every
// project, other teams' members included (L271); a pick is a chip in your
// words, written out as `@name (chat N)` as the words leave the box, which
// is all the agent gets; and every message
// draws a mention as a chip, a click away from its chat. The same list
// opens for `$`, `/` and `#` (A175; shortcuts.md), and their picks are
// chips in the same words (box_lists.dart).

/// What a chip in a box's words stands for (A85, A175): an agent a mention
/// names ([Mention]), or a skill, a command or a file you picked
/// ([ShortcutChip]).
@immutable
sealed class BoxChip {
  const BoxChip();

  /// The chip as your words go out of the box: into your draft, onto the
  /// clipboard and to Search, from which it comes back as its chip.
  String get written;
}

/// A skill `$` lists, a command `/` lists, or a file `#` lists, picked in a
/// box's words (A175; shortcuts.md, *What the agent gets*): its [kind] and
/// what it names, [value], the skill's or the command's name, or the file's
/// path.
final class ShortcutChip extends BoxChip {
  const ShortcutChip(this.kind, this.value);

  final ChipKind kind;
  final String value;

  /// The mark it's typed with: `$`, `/` or `#`, which its chip draws.
  String get mark => switch (kind) {
    ChipKind.skill => r'$',
    ChipKind.command => '/',
    ChipKind.file => '#',
  };

  /// As you'd type it: `$test`, `/compact`, `#docs/features/terminal.md`,
  /// a path with a space quoted, `#"a b.md"`.
  @override
  String get written => kind == ChipKind.file && value.contains(_space)
      ? '#"$value"'
      : '$mark$value';

  static final _space = RegExp(r'\s');

  @override
  bool operator ==(Object other) =>
      other is ShortcutChip && other.kind == kind && other.value == value;

  @override
  int get hashCode => Object.hash(kind, value);

  @override
  String toString() => 'ShortcutChip(${kind.name}, $value)';
}

/// An agent a mention names: its [chat], by the [name] the mention calls
/// it.
final class Mention extends BoxChip {
  const Mention(this.chat, this.name);

  final ChatId chat;
  final String name;

  /// The mention as your words go out of the box, and as the agent gets
  /// them (mentions.md, *A mention sends nothing anywhere*):
  /// `@app-implementer (chat 8)`.
  @override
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

/// [chat]'s team as a note on its page or its decision lists it, which
/// isn't the chat's own box (mentions.md, *A note names the page's own chat
/// too*; L372): [chat] first, a team's coordinator as `coordinator`, a
/// member by its name in its team, then [teamOf]; a member left out once
/// its chat ended, as its team's are, while any other chat stays, as the
/// rail lists it ([everyChatFor]).
List<Mention> noteTeamOf(Chat chat, List<Chat> chats) => [
  if (chat.coordinator == null || !hasEnded(chat))
    Mention(
      chat.id,
      chat.members.isNotEmpty ? 'coordinator' : chat.memberName ?? chat.name,
    ),
  ...teamOf(chat, chats),
];

/// The chats the list @ opens has after [open]'s team, under Every chat:
/// every chat in every project (mentions.md, rule 1; L271), as the rail
/// parts them with no row leading for its dot ([needsYouFirst]), each
/// team's live members after its coordinator, as its strip has them, and
/// one not titled yet by the name the rail gives it; but [open] and its
/// team.
List<Chat> everyChatFor(Chat? open, List<Chat> chats) {
  final team = {
    if (open != null)
      for (final mention in teamOf(open, chats)) mention.chat,
  };
  return [
    for (final chat in listedChats(needsYouFirst(chats))) ...[
      chat,
      for (final member in membersOf(chat, chats))
        if (!hasEnded(member)) member,
    ],
  ].where((chat) => chat.id != open?.id && !team.contains(chat.id)).toList();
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

  /// Each chat of [names] by its number, as a call names those its title
  /// numbers (S376; [Call.titleChats]), one with no name yet as the rail
  /// names it ([chatNameOf]), New chat.
  factory ChatNames.byNumber(Map<int, String?> names) => ChatNames._({
    for (final MapEntry(key: number, value: name) in names.entries)
      ChatId(number): chatNameOf(title: name),
  });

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
/// team's first, then the chats' under Every chat ([everyChatFor]), but a
/// name two of those go by, which names neither (L271), and [open]'s own;
/// and each chat by its number ([chats]).
@immutable
final class MentionTargets {
  const MentionTargets._(this.names, this.bare, this.chats);

  factory MentionTargets.of(Chat? open, List<Chat> chats) {
    final names = <ChatId, Set<String>>{};
    void name(ChatId chat, String name) => (names[chat] ??= {}).add(name);
    for (final chat in chats) {
      name(chat.id, chat.name);
      if (chat.memberName case final member?) name(chat.id, member);
      if (chat.members.isNotEmpty) name(chat.id, 'coordinator');
      for (final member in chat.members) {
        name(member.chat, member.name);
      }
    }
    final team = <String, ChatId>{};
    if (open != null) {
      for (final mention in teamOf(open, chats)) {
        team.putIfAbsent(mention.name, () => mention.chat);
      }
    }
    // Its own name, which names no one else, as its team's names don't.
    final own = {?open?.name, ?open?.memberName};
    final others = <String, Set<ChatId>>{};
    for (final chat in everyChatFor(open, chats)) {
      (others[chat.name] ??= {}).add(chat.id);
    }
    final bare = {
      ...team,
      for (final MapEntry(key: name, value: ids) in others.entries)
        if (!team.containsKey(name) && !own.contains(name) && ids.length == 1)
          name: ids.single,
    };
    return MentionTargets._(names, bare, ChatNames.of(chats));
  }

  static const none = MentionTargets._({}, {}, ChatNames.none);

  /// The names each chat may be written out by: its name, the rail's for
  /// one not titled yet, its name in its team, and `coordinator` for a
  /// team's coordinator.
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
/// team, and every other chat, as they are now; every chat alone for none.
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
  const MentionsFor({
    super.key,
    required this.chat,
    this.note = false,
    required super.child,
  });

  @override
  Widget wrap(BuildContext context, Widget child) =>
      MentionsFor(chat: chat, note: note, child: child);

  final ChatId? chat;

  /// Whether the words under it are a page's or a decision's, its notes,
  /// their threads and its answer, rather than [chat]'s own box, so that
  /// @ lists [chat] too ([noteTeamOf]; L372).
  final bool note;

  /// The chat the words at [context] are for: the nearest [MentionsFor]'s,
  /// else the chat open.
  static ChatId? of(BuildContext context, WidgetRef ref) =>
      switch (context.dependOnInheritedWidgetOfExactType<MentionsFor>()) {
        final scope? => scope.chat,
        null => ref.watch(openChatIdProvider),
      };

  /// Whether the words at [context] are a page's or a decision's ([note]):
  /// the nearest [MentionsFor]'s; a chat's own box's are not.
  static bool noteAt(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MentionsFor>()?.note ?? false;

  @override
  bool updateShouldNotify(MentionsFor oldWidget) =>
      oldWidget.chat != chat || oldWidget.note != note;
}

/// A mention written out, `@name (chat N)`: its name and its chat's number
/// the groups. Its @ comes after no letter, digit, `_`, `-` or other @, as
/// an @ that names someone does (SPEC §20, *Names*).
final writtenMentions = RegExp(
  r'(?<![A-Za-z0-9_@-])@([^@\n]{1,80}?) \(chat ([0-9]+)\)',
);

/// Where each chip stands in a box's words (A85, A175), as an image's mark
/// does (A66): a character of its own from Unicode's private use area,
/// below the images' marks, which the field draws as the chip ([MentionChip],
/// [ShortcutChipView]). The words write each out ([BoxChip.written]) as
/// they leave the box, and one written out comes back into it as its mark.
/// The same chip keeps its mark while the app runs.
const _firstMark = 0xE001, _lastMark = 0xE0FF;

/// Whether [unit], a UTF-16 code unit of a box's words, is a chip's mark,
/// a mention's or a pick's.
bool isMentionMark(int unit) => unit >= _firstMark && unit <= _lastMark;

/// The chips' marks, one for each chip, for as long as the app runs.
final mentionMarksProvider = Provider<MentionMarks>((ref) => MentionMarks());

class MentionMarks {
  final _marks = <BoxChip, String>{};
  final _chips = <int, BoxChip>{};

  /// The mark given last, which the next follows.
  int? _last;

  /// [chip]'s mark: its own, given it now if it has none.
  String markOf(BoxChip chip) => _marks[chip] ??= _give(chip);

  String _give(BoxChip chip) {
    final unit = _last = switch (_last) {
      final last? when last < _lastMark => last + 1,
      _ => _firstMark,
    };
    // Round the range again, a mark names the chip given it last.
    if (_chips[unit] case final had?) _marks.remove(had);
    _chips[unit] = chip;
    return String.fromCharCode(unit);
  }

  /// The mention [unit] is the mark of, if any.
  Mention? of(int unit) => switch (_chips[unit]) {
    final Mention mention => mention,
    _ => null,
  };

  /// The chip [unit] is the mark of, a mention or a pick, if any.
  BoxChip? chipOf(int unit) => _chips[unit];

  /// Whether [chip] was given a mark while the app runs, as one picked.
  bool marked(BoxChip chip) => _marks.containsKey(chip);

  /// [words], as a place keeps them with their [chips] (S230), with each
  /// chip's mark where it stands in them, for a box to hold: what the chip
  /// stands for is the chip, whatever its words read like.
  String markedWith(String words, List<MessageChip> chips) {
    final out = StringBuffer();
    var at = 0;
    for (final chip in [...chips]..sort((a, b) => a.start - b.start)) {
      if (chip.start < at || chip.end > words.length || chip.end < chip.start) {
        continue;
      }
      out
        ..write(words.substring(at, chip.start))
        ..write(markOf(ShortcutChip(chip.kind, chip.value)));
      at = chip.end;
    }
    return (out..write(words.substring(at))).toString();
  }

  /// [text], a box's words with their chips' marks, as they go out of it:
  /// each mark its chip written out ([BoxChip.written]), a pick's but where
  /// not [picks], which keeps its mark, and a mark of none taken out.
  String writtenOut(String text, {bool picks = true}) {
    if (!text.codeUnits.any(isMentionMark)) return text;
    final out = StringBuffer();
    for (final unit in text.codeUnits) {
      if (!isMentionMark(unit)) {
        out.writeCharCode(unit);
        continue;
      }
      switch (_chips[unit]) {
        case final Mention mention:
          out.write(mention.written);
        case final ShortcutChip pick when picks:
          out.write(pick.written);
        case ShortcutChip():
          out.writeCharCode(unit);
        case null:
          break;
      }
    }
    return out.toString();
  }

  /// [text], words as a box keeps them, as its field holds them: each
  /// mention written out of a chat [targets] has, by a name it goes by, its
  /// mark; each pick written out its mark, where it was picked while the
  /// app runs or [lists] lists it, a command at the words' start alone and
  /// a file only where it was picked; anything else as it is.
  String markedIn(String text, MentionTargets targets, {ChatShortcuts? lists}) {
    final mentioned = !text.contains('(chat ')
        ? text
        : text.replaceAllMapped(writtenMentions, (match) {
            final mention = targets.writtenAs(
              match[1]!,
              ChatId(int.parse(match[2]!)),
            );
            return mention == null ? match[0]! : markOf(mention);
          });
    return _picksMarkedIn(mentioned, lists);
  }

  String _picksMarkedIn(String text, ChatShortcuts? lists) {
    if (!text.contains(_pickMarks)) return text;
    bool keeps(ShortcutChip chip) =>
        marked(chip) || (lists?.lists(chip.kind, chip.value) ?? false);
    String mark(Match match, ShortcutChip chip, {String before = ''}) =>
        keeps(chip) ? '$before${markOf(chip)}' : match[0]!;
    return text
        .replaceFirstMapped(
          writtenCommand,
          (match) => mark(
            match,
            ShortcutChip(ChipKind.command, match[2]!),
            before: match[1]!,
          ),
        )
        .replaceAllMapped(
          writtenSkills,
          (match) => mark(match, ShortcutChip(ChipKind.skill, match[1]!)),
        )
        .replaceAllMapped(writtenFiles, (match) {
          final chip = ShortcutChip(ChipKind.file, match[1] ?? match[2]!);
          return marked(chip) ? markOf(chip) : match[0]!;
        });
  }

  static final _pickMarks = RegExp(r'[$/#]');

  /// [text], a box's words as they go, its mentions written out and its
  /// picks' marks left (`writtenOut(picks: false)`), its images' tokens in
  /// (A66), with each pick written out, and the chips of those [listed]
  /// says the agent takes, given the words that go [before] it, where each
  /// stands in them (S230); one it doesn't take goes as its words.
  ({String text, List<MessageChip> chips}) chipsOut(
    String text, {
    required bool Function(ShortcutChip pick, String before) listed,
  }) {
    final out = StringBuffer();
    final chips = <MessageChip>[];
    for (final unit in text.codeUnits) {
      switch (isMentionMark(unit) ? _chips[unit] : null) {
        case final ShortcutChip pick:
          final start = out.length;
          final before = out.toString();
          out.write(pick.written);
          if (listed(pick, before)) {
            chips.add(
              MessageChip(
                kind: pick.kind,
                start: start,
                end: out.length,
                value: pick.value,
              ),
            );
          }
        case final Mention mention:
          out.write(mention.written);
        case null when !isMentionMark(unit):
          out.writeCharCode(unit);
        case null:
          break;
      }
    }
    return (text: out.toString(), chips: chips);
  }
}

/// A command written out at the words' start, `/compact`: what's before it
/// the first group, its name the second.
final writtenCommand = RegExp(r'^(\s*)/([A-Za-z0-9](?:[\w:.-]*\w)?)(?![\w:-])');

/// A skill written out, `$test`: its name the group, after no letter,
/// digit, `_`, `-` or other `$`.
final writtenSkills = RegExp(
  r'(?<![A-Za-z0-9_$-])\$([A-Za-z0-9](?:[\w:.-]*\w)?)(?![\w:-])',
);

/// A file written out, `#docs/x.md` or `#"a b.md"`: its path the first
/// group where quoted, else the second, which ends before a stop or a
/// closing mark, after no letter, digit, `_`, `-`, `&` or other `#`.
final writtenFiles = RegExp(
  r'(?<![A-Za-z0-9_#&-])#(?:"([^"\n]+)"|([^\s"]*[^\s".,;:!?)\]]))',
);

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
/// stands ([stands]); one of the chat's team ([team]) or another chat. A
/// note's chat in no team leads its list [alone] (L372).
@immutable
final class Mentionable {
  const Mentionable({
    required this.chat,
    required this.mention,
    required this.about,
    required this.stands,
    required this.team,
    this.alone = false,
  });

  final Chat chat;
  final Mention mention;
  final String about;
  final String stands;
  final bool team;

  /// Whether it is a note's own chat with no team listed after it, under
  /// This chat rather than This chat's team (L372).
  final bool alone;
}

/// What the list @ opens in a box of [open]'s lists at [now]
/// (mentions/p2 B; the coordinator's answer on A85): [open]'s team first,
/// [open] itself leading it in a page's or a decision's [note]
/// ([noteTeamOf]; L372),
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
  bool note = false,
}) {
  final byId = {for (final chat in chats) chat.id: chat};
  String aboutChat(Chat chat) => [
    if (chat.project.isNotEmpty) chat.project,
    ?chat.role,
    if (chat.status case final status? when status.isNotEmpty) status,
  ].join(' · ');
  String standsWord(Chat chat) {
    final (word, _) = StatusWord.of(chat, ended: false);
    return word.isEmpty ? word : word[0].toUpperCase() + word.substring(1);
  }

  final team = switch (open) {
    final open? => note ? noteTeamOf(open, chats) : teamOf(open, chats),
    null => const <Mention>[],
  };
  final alone = note && team.length == 1 && team.single.chat == open?.id;
  return [
    for (final mention in team)
      if (byId[mention.chat] case final chat?)
        Mentionable(
          chat: chat,
          mention: mention,
          about: chat.coordinator == null
              ? aboutChat(chat)
              : 'member · ${chat.runsOn?.label ?? agents.of(chat.kind).name}',
          stands: standsWord(chat),
          team: true,
          alone: alone,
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
  TextRange where(String text) => looseMatch(text, query);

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

/// Where [query] stands in [text], read as the list reads them, whatever
/// their case, a `-`, an `_` and a space alike; empty for nowhere, and for
/// no query.
TextRange looseMatch(String text, String query) {
  final sought = _loose(query);
  if (sought.isEmpty) return TextRange.empty;
  final loose = _loose(text);
  // Read alike, it is as long as it was written, so the place holds.
  if (loose.length != text.length) return TextRange.empty;
  final at = loose.indexOf(sought);
  return at < 0
      ? TextRange.empty
      : TextRange(start: at, end: at + sought.length);
}

/// [text] as the list reads it against what you typed: lower case, `-` and
/// `_` as spaces.
String _loose(String text) =>
    text.toLowerCase().replaceAll(RegExp('[-_]'), ' ');

/// The heading of a part of the list a box opens: its title, and what it
/// says at its end, as "as it lists them" (design page 39's `.ml-h`).
typedef ListHeading = ({String title, String? note});

/// A row of the list a box opens (A85, A175): an agent @ names
/// ([AgentListed]), or what `$`, `/` and `#` list ([PickListed]).
@immutable
sealed class Listed {
  const Listed();

  /// The heading of the part it's in.
  ListHeading get heading;
}

/// An agent @ names, as [findMentions] found it.
final class AgentListed extends Listed {
  const AgentListed(this.found);

  final Found found;

  @override
  ListHeading get heading => switch (found.row) {
    Mentionable(alone: true) => (title: 'This chat', note: null),
    Mentionable(team: true) => (title: "This chat's team", note: null),
    _ => (title: 'Every chat', note: null),
  };
}

/// What a row of `$`, `/` or `#` leads with, in its glyph's square (design
/// page 39's `.ml-r > .g`).
enum ListGlyph { skill, command, file, folder, terminal }

/// What `$`, `/` or `#` lists (design page 39's `.ml-r`): its [glyph], its
/// [words], what you typed in them in bold ([bold]), in the mono type for a
/// command or a path ([mono]), what it is under them ([about]), and where it
/// comes from at its end ([source]); muted where it's a line that says why
/// none is listed, which nothing picks ([off]). A pick makes the [chip], or,
/// for a folder, goes into its path ([into]).
final class PickListed extends Listed {
  const PickListed({
    required this.heading,
    required this.glyph,
    required this.words,
    this.bold = TextRange.empty,
    this.about = '',
    this.source = '',
    this.mono = false,
    this.off = false,
    this.chip,
    this.into,
  });

  @override
  final ListHeading heading;
  final ListGlyph glyph;
  final String words;
  final TextRange bold;
  final String about;
  final String source;
  final bool mono;
  final bool off;
  final ShortcutChip? chip;

  /// The path a folder's row goes into, `~/Codes/`, as `#` lists it then.
  final String? into;

  /// Whether a pick does anything: a line that says why none is listed,
  /// or what a command its terminal keeps is for, does nothing.
  bool get picks => chip != null || into != null;
}

/// The list a box opens (design page 16's `.ml`, design page 39's): on the
/// page's ground, floating, each part under its heading. @ lists This
/// chat's team first, then Every chat, each agent's row its avatar, its
/// name over what it is, what you typed in either in bold, and how it
/// stands at its end ([MentionRow]); `$`, `/` and `#` list the agent's
/// skills, its commands and the files, each its glyph's row ([PickRow]).
/// The row Enter picks is on the hover's ground. What doesn't fit scrolls.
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

  final List<Listed> found;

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

  /// The room around its rows, inside its edge.
  static const room = 6.0;

  /// Its rows' corners: its own less how far in they stand (look.md,
  /// *Corners*).
  static final rowCorner = Radii.inside(Radii.float, room);

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    const heading = EdgeInsets.fromLTRB(8, 6, 8, 4);
    return Container(
      width: width,
      constraints: const BoxConstraints(maxHeight: _tallest),
      padding: const EdgeInsets.all(room),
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
              if (each.heading.title.isNotEmpty &&
                  (index == 0 || each.heading != found[index - 1].heading))
                ListSection(
                  each.heading.title,
                  null,
                  padding: heading,
                  note: each.heading.note,
                ),
              switch (each) {
                AgentListed(:final found) => MentionRow(
                  found: found,
                  corner: rowCorner,
                  selected: index == selected,
                  onTap: () => onPick(index),
                  onRest: () => onRest(index),
                ),
                final PickListed row => PickRow(
                  row: row,
                  corner: rowCorner,
                  selected: index == selected,
                  onTap: () => onPick(index),
                  onRest: () => onRest(index),
                ),
              },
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
    required this.corner,
    required this.selected,
    required this.onTap,
    required this.onRest,
  });

  final Found found;

  /// Its corners: its holder's less how far in it stands (look.md,
  /// *Corners*).
  final double corner;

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
              borderRadius: BorderRadius.circular(corner),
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

/// A row of what `$`, `/` and `#` list (design page 39's `.ml-r`), laid out
/// as an agent's row is ([MentionRow]): its glyph's square in the avatar's
/// place, its words over what it is, and where it comes from at its end. A
/// line that says why none is listed is muted, and nothing picks it. On the
/// phone, a path too long for its room is cut at its left (design page 39,
/// `#phone-f`).
class PickRow extends StatelessWidget {
  const PickRow({
    super.key,
    required this.row,
    required this.corner,
    required this.selected,
    required this.onTap,
    required this.onRest,
  });

  final PickListed row;

  /// Its corners: its list's less how far in it stands (look.md,
  /// *Corners*).
  final double corner;

  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onRest;

  @override
  Widget build(BuildContext context) =>
      KeptInSight(kept: selected, child: _row(context));

  Widget _row(BuildContext context) {
    final palette = Palette.of(context);
    final sheet = Popover.inSheet(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final small = TextStyle(fontSize: FontSizes.xs, color: palette.ink3);
    final wordsStyle = row.mono
        ? TextStyle(
            fontFamily: Fonts.code,
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
            color: palette.ink,
          )
        : TextStyle(
            fontSize: sheet ? SheetSizes.words : FontSizes.s,
            fontWeight: row.off ? FontWeight.w400 : FontWeight.w500,
            color: row.off ? palette.ink3 : palette.ink,
          );
    final words = row.mono && phone
        ? LeftCutText(row.words, bold: row.bold, style: wordsStyle)
        : Text.rich(
            _boldIn(row.words, row.bold, wordsStyle),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          );
    final glyph = Container(
      width: 22,
      height: 22,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: palette.hoverRaised,
        borderRadius: BorderRadius.circular(Radii.control(22)),
      ),
      child: switch (row.glyph) {
        ListGlyph.skill || ListGlyph.command => Text(
          row.glyph == ListGlyph.skill ? r'$' : '/',
          style: TextStyle(
            fontFamily: Fonts.code,
            fontSize: 12,
            fontWeight: FontWeight.w600,
            height: 1,
            color: palette.ink2,
          ),
        ),
        ListGlyph.file => Glyph(Glyphs.file, size: 14, color: palette.ink2),
        ListGlyph.folder => Glyph(Glyphs.folder, size: 14, color: palette.ink2),
        ListGlyph.terminal => Glyph(
          Glyphs.terminal,
          size: 14,
          color: palette.ink2,
        ),
      },
    );
    return MouseRegion(
      cursor: row.picks ? SystemMouseCursors.click : MouseCursor.defer,
      onEnter: (_) => onRest(),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: row.picks ? onTap : null,
        child: Semantics(
          button: true,
          enabled: row.picks,
          selected: selected,
          label: row.words,
          value: [
            row.about,
            row.source,
          ].where((part) => part.isNotEmpty).join(', '),
          excludeSemantics: true,
          child: Container(
            constraints: BoxConstraints(minHeight: sheet ? SheetSizes.row : 0),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              color: selected ? palette.hover : null,
              borderRadius: BorderRadius.circular(corner),
            ),
            child: Row(
              spacing: 10,
              children: [
                glyph,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      words,
                      if (row.about.isNotEmpty)
                        Text(
                          row.about,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: small,
                        ),
                    ],
                  ),
                ),
                if (row.source.isNotEmpty) Text(row.source, style: small),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// [text] in [style], its [bold] part in bold.
TextSpan _boldIn(String text, TextRange bold, TextStyle style) => TextSpan(
  style: style,
  children: bold.isCollapsed || !bold.isValid || bold.end > text.length
      ? [TextSpan(text: text)]
      : [
          TextSpan(text: bold.textBefore(text)),
          TextSpan(
            text: bold.textInside(text),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          TextSpan(text: bold.textAfter(text)),
        ],
);

/// [text] on one line, its [bold] part in bold, cut at its left with … when
/// it's longer than its room, so that a path keeps its file's name (design
/// page 39, `#phone-f`).
class LeftCutText extends StatelessWidget {
  const LeftCutText(
    this.text, {
    super.key,
    this.bold = TextRange.empty,
    required this.style,
  });

  final String text;
  final TextRange bold;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, room) {
      final scaler = MediaQuery.textScalerOf(context);
      bool fits(String shown, TextRange range) {
        final painter = TextPainter(
          text: _boldIn(shown, range, style),
          textDirection: TextDirection.ltr,
          textScaler: scaler,
          maxLines: 1,
        )..layout(maxWidth: room.maxWidth);
        final fits = !painter.didExceedMaxLines;
        painter.dispose();
        return fits;
      }

      TextRange cutBy(int cut) => bold.isCollapsed || !bold.isValid
          ? bold
          : TextRange(
              start:
                  math.max(0, bold.start - cut) + (bold.start >= cut ? 1 : 0),
              end: math.max(0, bold.end - cut) + 1,
            );
      var shown = text;
      var range = bold;
      if (room.maxWidth.isFinite && !fits(text, bold)) {
        // The fewest characters cut from its start that let the rest fit.
        var low = 1, high = text.length;
        while (low < high) {
          final cut = (low + high) ~/ 2;
          if (fits('…${text.substring(cut)}', cutBy(cut))) {
            high = cut;
          } else {
            low = cut + 1;
          }
        }
        shown = '…${text.substring(low)}';
        range = cutBy(low);
      }
      return Text.rich(
        _boldIn(shown, range, style),
        maxLines: 1,
        softWrap: false,
      );
    },
  );
}

/// [path] from the top of the worktree of [worktrees] that holds it, the
/// innermost; else whole: how a file's chip shows its absolute path (A175's
/// ruling).
String shortPathOf(String path, Iterable<String> worktrees) {
  var top = '';
  for (final worktree in worktrees) {
    final within = worktree.endsWith('/') ? worktree : '$worktree/';
    if (within.length > top.length && path.startsWith(within)) top = within;
  }
  return path.substring(top.length);
}

/// A skill, a command or a file you picked, in your words (design page 39's
/// `.mn`): its mark, `$`, `/` or `#`, in the mono type, muted, then its name
/// or its path, in the pill a mention's chip is drawn in ([MentionChip]),
/// on [ground] where given; a file's path from the top of [project]'s
/// worktree that holds it ([shortPathOf]). One the box's agent doesn't list
/// is muted and struck through ([off]), and goes as its words.
class ShortcutChipView extends ConsumerWidget {
  const ShortcutChipView({
    super.key,
    required this.chip,
    this.ground,
    this.fontSize,
    this.off = false,
    this.project,
  });

  final ShortcutChip chip;
  final Color? ground;
  final double? fontSize;
  final bool off;
  final ProjectId? project;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final shown = switch ((chip.kind, project)) {
      (ChipKind.file, final project?) => ref.watch(
        filesWorktreesProvider(project).select(
          (worktrees) => shortPathOf(chip.value, [
            for (final worktree in worktrees.value ?? const []) worktree.path,
          ]),
        ),
      ),
      _ => chip.value,
    };
    final phone = FormFactor.of(context) == FormFactor.phone;
    final words = DefaultTextStyle.of(context).style.copyWith(
      fontSize: fontSize,
      fontWeight: FontWeight.w500,
      fontStyle: FontStyle.normal,
      color: off ? palette.ink3 : palette.ink,
      decoration: off ? TextDecoration.lineThrough : TextDecoration.none,
      decorationColor: palette.ink4,
      height: 1,
    );
    return Semantics(
      label: chip.written,
      excludeSemantics: true,
      child: _chipPill(
        context,
        ground: ground,
        height: phone ? MentionChip.phoneHeight : MentionChip.height,
        padding: const EdgeInsets.symmetric(horizontal: 7),
        children: [
          Text(
            chip.mark,
            style: TextStyle(
              fontFamily: Fonts.code,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              height: 1,
              color: palette.ink3,
            ),
          ),
          Flexible(
            child: Text(
              shown,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: words,
            ),
          ),
        ],
      ),
    );
  }
}

/// A chip's pill (design page 16's and 39's `.mn`), [height] tall, on the
/// raised hover's ground or [ground], its ring inside its edge, holding
/// [children] in a row 4 apart.
Widget _chipPill(
  BuildContext context, {
  required Color? ground,
  required double height,
  required EdgeInsets padding,
  required List<Widget> children,
}) {
  final palette = Palette.of(context);
  final pill = BorderRadius.circular(Radii.round);
  return Container(
    height: height,
    margin: const EdgeInsets.symmetric(horizontal: 1),
    padding: padding,
    decoration: BoxDecoration(
      color: ground ?? palette.hoverRaised,
      borderRadius: pill,
    ),
    // Its ring inside its edge, as an inset shadow is, so it takes no room.
    foregroundDecoration: BoxDecoration(
      borderRadius: pill,
      border: PixelBorder.allOf(context, color: palette.line2),
    ),
    child: Row(mainAxisSize: MainAxisSize.min, spacing: 4, children: children),
  );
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
    final chip = _chipPill(
      context,
      ground: ground,
      height: line ?? (phone ? phoneHeight : height),
      padding: const EdgeInsets.fromLTRB(2, 0, 7, 0),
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
