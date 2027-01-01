import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_client/message_words.dart';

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
import '../widgets/control.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/touch_target.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_pixels.dart';
import 'code_path.dart' show FileMark;
import 'files_state.dart' show filesWorktreesProvider;
import 'github_words.dart';
import 'image_marks.dart';
import 'list_groups.dart';
import 'open_chat.dart';
import 'team.dart';
import 'time.dart';

// What a box's chips stand for, the chats a mention or a number names, and
// how words write them, which a message's words read (A386).
export 'package:ruddr_client/message_words.dart'
    show
        BoxChip,
        ChatNames,
        Mention,
        MentionTargets,
        ShortcutChip,
        chatListNumbers,
        chatNumbers,
        writtenMentions;

// Mentions (mentions.md; design page 16, v2; A85): @ in any box opens the
// agents you can mention, this chat's team first, then every chat in every
// project, other teams' members included (L271); a pick is a chip in your
// words, written out as `@name (chat N)` as the words leave the box, which
// is all the agent gets; and every message
// draws a mention as a chip, a click away from its chat. The same list
// opens for `$`, `/` and `#` (A175; shortcuts.md), and their picks are
// chips in the same words (box_lists.dart).

/// [chat]'s team, as an @ in a box of its names it, each by its name there
/// (SPEC §20, *Names*): a coordinator's members, and a member's coordinator,
/// by its chat's name (threads.md, *An agent goes by its name*; L539), then
/// its siblings, as [chats] have them; those whose chats ended left out. A
/// chat in no team has none.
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
    if (coordinator != null) Mention(coordinator.id, coordinator.agentName),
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
    Mention(chat.id, chat.agentName),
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

/// Every chat of [chats] by its number, by its name as it is now
/// ([ChatNames]).
ChatNames chatNamesOf(List<Chat> chats) =>
    ChatNames({for (final chat in chats) chat.id: chat.name});

/// The chats the app lists by their numbers ([ChatNames]), as they are now.
final chatNamesProvider = Provider<ChatNames>(
  (ref) => chatNamesOf(ref.watch(chatsProvider).value ?? const <Chat>[]),
);

/// What the app lists that a mention can name for the chat [open], of
/// [chats] (MentionTargets): each chat by the names a mention written out
/// may call it, its name, a member's name in its team, and `coordinator`
/// for a team's coordinator; each name a bare @ gives to its chat:
/// [open]'s team's first, then the chats' under Every chat
/// ([everyChatFor]), but a name two of those go by, which names neither
/// (L271), and [open]'s own; and each chat by its number.
MentionTargets mentionTargetsOf(Chat? open, List<Chat> chats) {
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
    // A member's `@coordinator`, typed or in an older message, still its
    // own coordinator, which its list names by its chat's name (L539).
    if (open.coordinator case final coordinator?) {
      team.putIfAbsent('coordinator', () => coordinator);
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
  return MentionTargets(names: names, bare: bare, chats: chatNamesOf(chats));
}

/// What a mention can name in words for a chat's agent (MentionTargets): its
/// team, and every other chat, as they are now; every chat alone for none.
final mentionTargetsProvider = Provider.family<MentionTargets, ChatId?>((
  ref,
  chat,
) {
  final chats = ref.watch(chatsProvider).value ?? const <Chat>[];
  return mentionTargetsOf(
    chats.where((each) => each.id == chat).firstOrNull,
    chats,
  );
});

/// The chat whose agent the words under it are for, whose lists a box there
/// opens (box_lists.dart's [listsHere]; L640) and whose team a mention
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
    this.project,
    required super.child,
  });

  @override
  Widget wrap(BuildContext context, Widget child) =>
      MentionsFor(chat: chat, note: note, project: project, child: child);

  final ChatId? chat;

  /// The project whose files a box under it lists while no [chat] answers
  /// it yet, as a review's no chat holds (box_lists.dart's [listsHere]);
  /// none where a chat always does.
  final ProjectId? project;

  /// Whether the words under it are a page's or a decision's, its notes,
  /// their threads and its answer, rather than [chat]'s own box, so that
  /// @ lists [chat] too ([noteTeamOf]; L372).
  final bool note;

  /// The chat the words at [context] are for: the nearest [MentionsFor]'s,
  /// else the chat open.
  static ChatId? of(BuildContext context, WidgetRef ref) =>
      among(context, () => ref.watch(openChatIdProvider));

  /// As [of], the chat open read by [open], as a key's handler reads it
  /// once.
  static ChatId? among(BuildContext context, ChatId? Function() open) =>
      switch (context.dependOnInheritedWidgetOfExactType<MentionsFor>()) {
        final scope? => scope.chat,
        null => open(),
      };

  /// Whether the words at [context] are a page's or a decision's ([note]):
  /// the nearest [MentionsFor]'s; a chat's own box's are not.
  static bool noteAt(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MentionsFor>()?.note ?? false;

  /// The project of what the words at [context] are on ([project]), the
  /// nearest [MentionsFor]'s.
  static ProjectId? projectAt(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MentionsFor>()?.project;

  @override
  bool updateShouldNotify(MentionsFor oldWidget) =>
      oldWidget.chat != chat ||
      oldWidget.note != note ||
      oldWidget.project != project;
}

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

/// Whether [unit], a UTF-16 code unit of a box's words, is a chip's mark:
/// an image's (A66), or a mention's or a pick's (A85, A175).
bool isChipMark(int unit) => isImageMark(unit) || isMentionMark(unit);

/// What stands on each side of every chip's mark in a box's field, its edge
/// (A698): a hair space, which is white space, so that a phone's keyboard,
/// which reads what stands between the white space around the caret as the
/// word you type, never takes a mark for one of its letters (L173, A343). The
/// field draws it with no width, the caret never stands inside it, and none
/// leaves the field with its words ([withoutChipEdges]).
const chipEdge = 0x200A;

/// [text], a box's words with their chips' marks, without the marks' edges
/// ([chipEdge]): what's yours of them alone.
String withoutChipEdges(String text) {
  final units = text.codeUnits;
  if (!units.contains(chipEdge)) return text;
  bool markAt(int at) => at >= 0 && at < units.length && isChipMark(units[at]);
  return String.fromCharCodes([
    for (final (at, unit) in units.indexed)
      if (unit != chipEdge || !markAt(at - 1) && !markAt(at + 1)) unit,
  ]);
}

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

  /// Each pick that stands in [text], a box's words with its picks written
  /// out ([writtenOut]) and its images' marks, that was picked while the
  /// app runs, where it stands in the words with no image's mark, as the
  /// box's draft keeps it (S748).
  List<MessageChip> chipsIn(String text) {
    int without(int at) => text
        .substring(0, at)
        .codeUnits
        .where((unit) => !isImageMark(unit))
        .length;
    return [
      for (final (:start, :end, :pick) in _picksWritten(text, marked))
        MessageChip(
          kind: pick.kind,
          start: without(start),
          end: without(end),
          value: pick.value,
        ),
    ];
  }

  /// [chips], those of words another device wrote or the last start left, are
  /// picks here too, so that a box holding the words draws them as chips
  /// ([markedIn]).
  void picked(List<MessageChip> chips) {
    for (final chip in chips) {
      markOf(ShortcutChip(chip.kind, chip.value));
    }
  }

  /// [text], a box's words with their chips' marks, as they go out of it:
  /// each mark its chip written out ([BoxChip.written]), a pick's but where
  /// not [picks], which keeps its mark, and a mark of none taken out; and
  /// none with the edges the field gives it ([withoutChipEdges]).
  String writtenOut(String text, {bool picks = true}) =>
      _written(withoutChipEdges(text), picks: picks);

  /// [words], with their chips' marks and no edge of theirs, with each chip
  /// written out, as [writtenOut] writes a field's.
  String _written(String words, {bool picks = true}) {
    if (!words.codeUnits.any(isMentionMark)) return words;
    final out = StringBuffer();
    for (final unit in words.codeUnits) {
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
    final picks = _picksWritten(
      text,
      (pick) =>
          marked(pick) ||
          pick.kind != ChipKind.file &&
              (lists?.lists(pick.kind, pick.value) ?? false),
    );
    if (picks.isEmpty) return text;
    final out = StringBuffer();
    var at = 0;
    for (final (:start, :end, :pick) in picks) {
      out
        ..write(text.substring(at, start))
        ..write(markOf(pick));
      at = end;
    }
    return (out..write(text.substring(at))).toString();
  }

  static final _pickMarks = RegExp(r'[$/#]');

  /// The picks written out in [text] that are [known], in their order: a
  /// command at the words' start alone, then each skill, then each file among
  /// what's left. What's written as one that isn't known takes no words with
  /// it: one may stand inside it, as `#docs/x.md` in `#"see #docs/x.md"`.
  static List<({int start, int end, ShortcutChip pick})> _picksWritten(
    String text,
    bool Function(ShortcutChip pick) known,
  ) {
    if (!text.contains(_pickMarks)) return const [];
    final found = <({int start, int end, ShortcutChip pick})>[];
    bool takes(int start, int end, ShortcutChip pick) {
      if (!known(pick) ||
          found.any((each) => start < each.end && each.start < end)) {
        return false;
      }
      found.add((start: start, end: end, pick: pick));
      return true;
    }

    void read(RegExp written, ShortcutChip Function(Match match) pickOf) {
      Match? next(int at) => written.allMatches(text, at).firstOrNull;
      for (var match = next(0); match != null;) {
        final taken = takes(match.start, match.end, pickOf(match));
        match = next(taken ? match.end : match.start + 1);
      }
    }

    if (writtenCommand.firstMatch(text) case final match?) {
      takes(
        match.start + match[1]!.length,
        match.end,
        ShortcutChip(ChipKind.command, match[2]!),
      );
    }
    read(writtenSkills, (match) => ShortcutChip(ChipKind.skill, match[1]!));
    read(
      writtenFiles,
      (match) => ShortcutChip(ChipKind.file, match[1] ?? match[2]!),
    );
    return found..sort((one, other) => one.start.compareTo(other.start));
  }

  /// Where a space goes in [words], with their chips' marks and no edge of
  /// theirs, for each mention and each pick to come back as itself (A698).
  /// One with something other than white space right against it stands so only
  /// if the words written out, read again as a draft's are, have it where it
  /// is, as before a comma or in brackets. Else a space goes in on the side
  /// that keeps it from that: before a letter, before `'s` after a file, before
  /// a `-` that makes a skill's name another's, or between two of them. One
  /// that no space helps, as a command after the words' start, stands as it
  /// is. The picks these words hold are all that's known to them, so that they
  /// read the same on any device.
  List<int> spacesFor(String words) {
    bool joins(int at) =>
        at >= 0 && at < words.length && words[at].trim().isNotEmpty;
    final spaces = <int>[];
    final picks = {
      for (final unit in words.codeUnits)
        if (isMentionMark(unit) && _chips[unit] != null) _chips[unit]!,
    };
    var spaced = words;
    for (final (index, unit) in words.codeUnits.indexed) {
      if (!isMentionMark(unit) || _chips[unit] == null) continue;
      if (!joins(index - 1) && !joins(index + 1)) continue;
      final at = index + spaces.length;
      for (final (before, after) in const [
        (false, false),
        (false, true),
        (true, false),
        (true, true),
      ]) {
        final tried = [
          spaced.substring(0, at),
          if (before) ' ',
          spaced[at],
          if (after) ' ',
          spaced.substring(at + 1),
        ].join();
        if (!_readsBack(tried, before ? at + 1 : at, picks)) continue;
        if (before) spaces.add(index);
        if (after) spaces.add(index + 1);
        spaced = tried;
        break;
      }
    }
    return spaces;
  }

  /// Whether the chip whose mark stands [at] in [words] is read where it is
  /// once they're written out, with [picks] the known ones.
  bool _readsBack(String words, int at, Set<BoxChip> picks) {
    final start = _written(words.substring(0, at)).length;
    final text = _written(words);
    return switch (_chips[words.codeUnitAt(at)]) {
      final ShortcutChip pick => _picksWritten(
        text,
        picks.contains,
      ).any((each) => each.start == start && each.pick == pick),
      final Mention mention =>
        writtenMentions
            .allMatches(text)
            .any(
              (each) =>
                  each.start == start &&
                  each.end == start + mention.written.length,
            ),
      _ => false,
    };
  }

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
/// the first group, its name the second, which ends in a letter, a digit or
/// `_`: a `:`, a `-` or a stop past it is none of it.
final writtenCommand = RegExp(r'^(\s*)/([A-Za-z0-9](?:[\w:.-]*\w)?)');

/// A skill written out, `$test`: its name the group, which ends as a
/// command's does, after no letter, digit, `_`, `-` or other `$`.
final writtenSkills = RegExp(
  r'(?<![A-Za-z0-9_$-])\$([A-Za-z0-9](?:[\w:.-]*\w)?)',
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
  DateTime now,
  Hours hours, {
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
          final at? => whenLabel(at, now, hours),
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
/// The row Enter picks is on the hover's ground. What doesn't fit scrolls,
/// under its own edge, with no line at either end.
class MentionList extends StatefulWidget {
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

  /// The room around its rows, inside its edge, which its line is part of, as
  /// a menu's is.
  static const room = 6.0;
  static const _line = 1.0;

  /// Its rows' corners: its own less how far in they stand (look.md,
  /// *Corners*).
  static final rowCorner = Radii.inside(Radii.float, room);

  @override
  State<MentionList> createState() => _MentionListState();
}

typedef _ShownRow = ({Object look, bool selected, _RowMarks marks});

class _MentionListState extends State<MentionList> {
  List<_ShownRow> _rows = const [];
  Map<ListHeading, ListSection> _headings = const {};

  List<Widget> _children() {
    final rows = <_ShownRow>[];
    final headings = <ListHeading, ListSection>{};
    final children = <Widget>[];
    ListHeading? before;
    for (final (index, row) in widget.found.indexed) {
      final heading = row.heading;
      if (heading.title.isNotEmpty && heading != before) {
        children.add(
          headings[heading] =
              _headings[heading] ??
              ListSection(
                heading.title,
                null,
                padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
                note: heading.note,
              ),
        );
      }
      before = heading;

      final (look, name, about) = switch (row) {
        AgentListed(found: final found) => (
          (
            found.row.mention.name,
            found.row.about,
            found.row.stands,
            found.row.chat.avatarSeed,
            found.row.chat.palette,
          ),
          found.inName,
          found.inAbout,
        ),
        PickListed() => (
          (
            row.words,
            row.about,
            row.source,
            row.glyph,
            row.mono,
            row.off,
            row.picks,
          ),
          row.bold,
          TextRange.empty,
        ),
      };
      final selected = index == widget.selected;
      final old = index < _rows.length ? _rows[index] : null;
      final _RowMarks marks;
      if (old != null && old.look == look && old.selected == selected) {
        // Keep the row in its slot, including its keyboard scroll state.
        // A query change only updates the labels whose bold ranges changed.
        marks = old.marks.name == name && old.marks.about == about
            ? old.marks
            : _RowMarks(name: name, about: about, child: old.marks.child);
      } else {
        // Read the current callbacks even when the row looks the same,
        // for example when the same path now belongs to another worktree.
        void pick() => widget.onPick(index);
        void rest() => widget.onRest(index);
        marks = _RowMarks(
          name: name,
          about: about,
          child: switch (row) {
            AgentListed(:final found) => MentionRow(
              found: found,
              corner: MentionList.rowCorner,
              selected: selected,
              onTap: pick,
              onRest: rest,
            ),
            final PickListed row => PickRow(
              row: row,
              corner: MentionList.rowCorner,
              selected: selected,
              onTap: pick,
              onRest: rest,
            ),
          },
        );
      }
      rows.add((look: look, selected: selected, marks: marks));
      children.add(marks);
    }
    _rows = rows;
    _headings = headings;
    return children;
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      width: widget.width,
      constraints: const BoxConstraints(maxHeight: MentionList._tallest),
      padding: const EdgeInsets.all(MentionList.room - MentionList._line),
      decoration: BoxDecoration(
        color: palette.page,
        borderRadius: BorderRadius.circular(Radii.float),
        border: PixelBorder.allOf(
          context,
          color: palette.line,
          width: MentionList._line,
        ),
        boxShadow: Shadows.float(Theme.of(context).brightness),
      ),
      // No bar stands at either end of it, so it draws no line there: its
      // rows go on under its own edge (polish.md, *13*; A326). They stand on
      // the page, wherever its box is (L512).
      child: StandingOn(
        raised: false,
        child: GlideScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 1,
            children: _children(),
          ),
        ),
      ),
    );
  }
}

/// The two bold ranges a row can change while the rest of it stays put.
class _RowMarks extends InheritedModel<bool> {
  const _RowMarks({
    required this.name,
    required this.about,
    required super.child,
  });

  final TextRange name;
  final TextRange about;

  @override
  bool updateShouldNotify(_RowMarks oldWidget) =>
      name != oldWidget.name || about != oldWidget.about;

  @override
  bool updateShouldNotifyDependent(
    _RowMarks oldWidget,
    Set<bool> descriptions,
  ) =>
      descriptions.contains(false) && name != oldWidget.name ||
      descriptions.contains(true) && about != oldWidget.about;
}

class _RowText extends StatelessWidget {
  const _RowText(
    this.text,
    this.bold,
    this.style, {
    this.about = false,
    this.leftCut = false,
  });

  final String text;
  final TextRange bold;
  final TextStyle style;
  final bool about;
  final bool leftCut;

  @override
  Widget build(BuildContext context) {
    final marks = InheritedModel.inheritFrom<_RowMarks>(context, aspect: about);
    final range = (about ? marks?.about : marks?.name) ?? bold;
    return leftCut
        ? LeftCutText(text, bold: range, style: style)
        : Text.rich(
            _boldIn(text, range, style),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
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
    this.face,
    this.trailing,
  });

  final Found found;

  /// What stands at its end after what it [Mentionable.stands] for, as New
  /// reviewer's ⌃ while its card is open (A392).
  final Widget? trailing;

  /// What stands in its avatar's place, as an ask's New chat's + (A392); its
  /// chat's avatar unless given.
  final Widget? face;

  /// Its corners: its holder's less how far in it stands (look.md,
  /// *Corners*).
  final double corner;

  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onRest;

  /// How big its face is.
  static const faceSize = 22.0;

  @override
  Widget build(BuildContext context) =>
      KeptInSight(kept: selected, child: _row(context));

  Widget _row(BuildContext context) {
    final palette = Palette.of(context);
    final (:row, :inName, :inAbout) = found;
    // In the phone's sheet, at its sizes (L128), as Send to an agent's.
    final sheet = Popover.inSheet(context);
    final small = TextStyle(fontSize: FontSizes.xs, color: palette.ink3);
    return TouchTarget.heard(
      child: MouseRegion(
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
              constraints: BoxConstraints(
                minHeight: sheet ? SheetSizes.row : 0,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                color: selected ? StandingOn.hoverOf(context) : null,
                borderRadius: BorderRadius.circular(corner),
              ),
              child: Row(
                spacing: 10,
                children: [
                  face ??
                      Avatar(
                        seed: row.chat.avatarSeed,
                        colors: AvatarPalettes.of(row.chat.palette),
                        size: MentionRow.faceSize,
                        ring: palette.page,
                      ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _RowText(
                          row.mention.name,
                          inName,
                          TextStyle(
                            fontSize: sheet ? SheetSizes.words : FontSizes.s,
                            fontWeight: FontWeight.w500,
                            color: palette.ink,
                          ),
                        ),
                        if (row.about.isNotEmpty)
                          _RowText(row.about, inAbout, small, about: true),
                      ],
                    ),
                  ),
                  if (row.stands.isNotEmpty) Text(row.stands, style: small),
                  ?trailing,
                ],
              ),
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
    final words = _RowText(
      row.words,
      row.bold,
      wordsStyle,
      leftCut: row.mono && phone,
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
        ListGlyph.skill => CodeMark(CodeMark.skill, color: palette.ink2),
        ListGlyph.command => CodeMark(CodeMark.command, color: palette.ink2),
        ListGlyph.file => Glyph(Glyphs.file, size: 14, color: palette.ink2),
        ListGlyph.folder => Glyph(Glyphs.folder, size: 14, color: palette.ink2),
        ListGlyph.terminal => Glyph(
          Glyphs.terminal,
          size: 14,
          color: palette.ink2,
        ),
      },
    );
    return TouchTarget.heard(
      child: MouseRegion(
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
              constraints: BoxConstraints(
                minHeight: sheet ? SheetSizes.row : 0,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                color: selected ? StandingOn.hoverOf(context) : null,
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
/// is muted and struck through ([off]), and goes as its words. A file in
/// words for GitHub ([WordsForGitHub]) is the code GitHub gets, its name
/// there alone, with no `#`.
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

  /// The file's path from the top of [project]'s worktree that holds it.
  String _shortIn(WidgetRef ref, ProjectId project) => ref.watch(
    filesWorktreesProvider(project).select(
      (worktrees) => shortPathOf(chip.value, [
        for (final worktree in worktrees.value ?? const []) worktree.path,
      ]),
    ),
  );

  /// The file as GitHub gets it for [project] ([gitHubWordsProvider]), its
  /// backticks aside; until the server said, its path in [project], or its
  /// name alone where it's elsewhere.
  String _onGitHub(WidgetRef ref, ProjectId project) {
    final said = ref.watch(gitHubWordsProvider((project, chip.written))).value;
    if (said != null) return said.replaceAll('`', '');
    final short = _shortIn(ref, project);
    return short.startsWith('/') ? short.split('/').last : short;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final gitHub = chip.kind == ChipKind.file
        ? WordsForGitHub.of(context)
        : null;
    final shown = switch ((chip.kind, gitHub ?? project)) {
      (ChipKind.file, final project?) =>
        gitHub != null ? _onGitHub(ref, project) : _shortIn(ref, project),
      _ => chip.value,
    };
    return Semantics(
      label: gitHub != null ? shown : chip.written,
      excludeSemantics: true,
      child: _pickPill(
        context,
        ground: ground,
        mark: gitHub != null
            ? null
            : Text(
                chip.mark,
                style: TextStyle(
                  fontFamily: Fonts.code,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  height: 1,
                  color: palette.ink3,
                ),
              ),
        words: shown,
        style: DefaultTextStyle.of(context).style.copyWith(
          fontFamily: gitHub != null ? Fonts.code : null,
          fontSize: fontSize,
          fontWeight: FontWeight.w500,
          fontStyle: FontStyle.normal,
          color: off ? palette.ink3 : palette.ink,
          decoration: off ? TextDecoration.lineThrough : TextDecoration.none,
          decorationColor: palette.ink4,
          height: 1,
        ),
      ),
    );
  }
}

/// A file an agent names, among its words (A529; design page 127's `.fch`):
/// the chip a file you picked is drawn as ([ShortcutChipView]), with the
/// icon Files gives the file at [path] in the place of its `#`, and its
/// [name] in the code's letters.
class FileChip extends StatelessWidget {
  const FileChip({
    super.key,
    required this.path,
    required this.name,
    this.ground,
    required this.fontSize,
  });

  final String path;
  final String name;
  final Color? ground;
  final double fontSize;

  @override
  Widget build(BuildContext context) => _pickPill(
    context,
    ground: ground,
    mark: FileMark(path: path, size: 14),
    words: name,
    style: TextStyle(
      inherit: false,
      fontFamily: Fonts.code,
      fontFamilyFallback: Fonts.fallback,
      fontSize: fontSize,
      height: 1,
      color: Palette.of(context).ink,
    ),
  );
}

/// The pill of what's picked by its name, or named, in words: its [mark],
/// then its [words] in [style], which end in … where they're longer than
/// the line.
Widget _pickPill(
  BuildContext context, {
  required Color? ground,
  required Widget? mark,
  required String words,
  required TextStyle style,
}) => _chipPill(
  context,
  ground: ground,
  height: FormFactor.of(context) == FormFactor.phone
      ? MentionChip.phoneHeight
      : MentionChip.height,
  padding: const EdgeInsets.symmetric(horizontal: 7),
  children: [
    ?mark,
    Flexible(
      child: Text(
        words,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style: style,
      ),
    ),
  ],
);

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
    // GitHub gets the name alone (L645).
    final said = WordsForGitHub.of(context) == null
        ? '@${mention.name}'
        : mention.name;
    return onTap == null
        ? Semantics(label: said, excludeSemantics: true, child: chip)
        : Control(
            says: ControlSays.label,
            label: said,
            onTap: onTap,
            least: 0,
            child: chip,
          );
  }
}

/// Opens [mention]'s chat, as a click on its chip does.
void openMentioned(WidgetRef ref, Mention mention) =>
    ref.read(openChatIdProvider.notifier).open(mention.chat);
