import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hooks_riverpod/misc.dart' show ProviderListenable;

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/chat_model.dart' show ChatModelHeld, ChatModelWhole;
import '../model/state.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/fold.dart';
import '../widgets/glyph.dart';
import '../widgets/reported.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import '../widgets/whole_pixels.dart';
import 'chat_models.dart';
import 'message_text.dart';
import 'open_chat.dart';
import 'rail_state.dart';
import 'team.dart';
import 'time.dart';

/// Chat [chat]'s state (quiet.md, *The state*), as its model holds it
/// (A131), which the store keeps current: each block's newest line, and
/// the units. Null for a chat the store holds no model of.
final stateViewProvider = Provider.autoDispose.family<StateView?, ChatId>(
  (ref, chat) =>
      ref.watch(chatModelProvider(chat).select((model) => model?.state)),
);

/// The units of the last week that a chat's state left out, as its panel has
/// them so far: [units], those read and those whose day passed since, and
/// [reading], how the reading of all the state now leaves out goes. While
/// that isn't in, more may be missing, whatever [units] holds.
typedef EarlierUnitsHeld = ({List<StateUnit> units, AsyncValue<void> reading});

/// The units of the last week that chat [ChatId]'s state left out
/// ([StateView.earlier]; S924), read as its panel opens
/// ([EarlierUnitsRead.read]) and kept for the window's life, so that they
/// stand at once as it opens again.
final earlierUnitsProvider =
    NotifierProvider.family<EarlierUnitsRead, EarlierUnitsHeld, ChatId>(
      EarlierUnitsRead.new,
    );

/// Reads the units a chat's state left out ([earlierUnitsProvider]).
class EarlierUnitsRead extends Notifier<EarlierUnitsHeld> {
  EarlierUnitsRead(this.chat);

  final ChatId chat;

  /// What the state said of those last read, and of those being read now, by
  /// their marks.
  EarlierUnits? _holds;
  EarlierUnits? _reads;

  @override
  EarlierUnitsHeld build() {
    ref.listen(stateViewProvider(chat), (was, now) {
      if (was != null && now != null && was.earlier != now.earlier) {
        _cameWhole(was, now);
      }
    });
    return (units: const [], reading: const AsyncLoading());
  }

  /// The state came whole again, [now], as after the server's restart or over
  /// the phone's kept copy: those over that it held till then, [was], and
  /// leaves out now, their day past since, stay among these until all it
  /// leaves out are read, whether any were before.
  void _cameWhole(StateView was, StateView now) {
    final names = {
      for (final unit in [...state.units, ...now.units]) unit.name,
    };
    state = (
      units: [
        ...state.units,
        for (final unit in was.units)
          if (unit.over && !names.contains(unit.name)) unit,
      ],
      reading: now.earlier == _holds
          ? const AsyncData(null)
          : const AsyncLoading(),
    );
  }

  /// Reads them, unless it holds them as the state last said they stand, or
  /// is reading them: those held stay meanwhile, and where it fails.
  Future<void> read() async {
    final earlier = ref.read(stateViewProvider(chat))?.earlier;
    if (earlier == null || earlier == _holds || earlier == _reads) return;
    _reads = earlier;
    state = (units: state.units, reading: const AsyncLoading());
    final read = await AsyncValue.guard(
      () => ref.read(backendProvider).earlierUnits(chat),
    );
    if (!ref.mounted || _reads != earlier) return;
    _reads = null;
    // The state came whole meanwhile and leaves out others: an answer of
    // before lacks those whose day passed since.
    if (ref.read(stateViewProvider(chat))?.earlier != earlier) return;
    switch (read) {
      case AsyncData(:final value):
        _holds = earlier;
        state = (units: value, reading: const AsyncData(null));
      case AsyncError(:final error, :final stackTrace):
        state = (units: state.units, reading: AsyncError(error, stackTrace));
      case _:
    }
  }
}

/// [ChatId]'s state's block [String] whole, its lines and its thread, which
/// its model leaves out (S154): read as its history opens, and again each
/// time the server tells of it, whatever its model's block then says, as a
/// question on it or an answer changes nothing the model holds (A502); and
/// as its chat comes again after a drop, for one that came meanwhile, since
/// the server then says that the state stands as held (S643).
final stateBlockProvider = FutureProvider.autoDispose
    .family<StateBlock, (ChatId, String)>((ref, of) {
      final (chat, id) = of;
      ref.watch(
        chatModelsProvider.select(
          (models) => _Told(models[chat]?.state?.blockOf(id)),
        ),
      );
      final comes = ref
          .read(chatModelsProvider.notifier)
          .changesOf(chat)
          .where(
            (change) => change is ChatModelWhole || change is ChatModelHeld,
          )
          .listen((_) => ref.invalidateSelf());
      ref.onDispose(comes.cancel);
      return ref.read(backendProvider).stateBlock(chat, id);
    }, retry: (_, _) => null);

/// A block as the server last told of it: the same only while it's that
/// one, told once, never another whose words read the same.
@immutable
class _Told {
  const _Told(this.block);

  final StateBlock? block;

  @override
  bool operator ==(Object other) =>
      other is _Told && identical(other.block, block);

  @override
  int get hashCode => identityHashCode(block);
}

/// The entry your question sent with [sendId] on [chat]'s block [block]
/// made, as the block's thread holds it ([stateBlockProvider]), which takes
/// the place of your words on their way there (A502): the one carrying
/// [sendId], or, once the server answered it [made], the one with its id,
/// as a server from before S497 carries no send's id; null until the
/// thread holds it.
ProviderListenable<StateEntry?> stateEntrySent(
  ChatId chat,
  String block,
  String sendId, {
  StateEntry? made,
}) => stateBlockProvider((chat, block)).select(
  (whole) => whole.value?.thread
      .where((entry) => entry.sendId == sendId || entry.id == made?.id)
      .firstOrNull,
);

/// The chat whose state shows open over its thread, if any: one at a time,
/// closed as its chat's view is left (quiet.md, *The state under the
/// header*). Each close, however it comes, tells the server when, which
/// the dashed line on its day then marks on either device (S367; state.md,
/// *Today and Next*).
final openStateProvider = NotifierProvider<OpenState, ChatId?>(OpenState.new);

class OpenState extends Notifier<ChatId?> {
  @override
  ChatId? build() {
    // Leaving its chat's view closes it: for another chat or a new one, or
    // for a project's view in its place.
    ref
      ..listen(openChatIdProvider, (_, _) => state = null)
      ..listen(railProvider.select((rail) => rail.page), (_, page) {
        if (page != null) state = null;
      });
    listenSelf((was, open) {
      if (was == null || was == open) return;
      unawaited(
        quietly(
          ref
              .read(backendProvider)
              .closeState(was, ref.read(clockProvider).now()),
          "while closing a chat's state",
        ),
      );
    });
    return null;
  }

  /// Opens [chat]'s state, closing its team's strip, which shares its place
  /// (quiet.md, *One under the header at a time*), or closes it while it's
  /// open.
  void toggle(ChatId chat) {
    if (state == chat) {
      state = null;
      return;
    }
    ref.read(openTeamStripProvider.notifier).close();
    ref.read(stateOpensAtProvider.notifier)._at(null);
    state = chat;
  }

  /// Opens [chat]'s state at its item [item], that item's history showing,
  /// closing its team's strip, as a click on a unit's dot there does
  /// (state.md, *The team's strip*).
  void openAt(ChatId chat, String item) {
    ref.read(openTeamStripProvider.notifier).close();
    ref.read(stateOpensAtProvider.notifier)._at((chat: chat, item: item));
    state = chat;
  }

  /// Closes it, as the team's strip opens in its place, or on Escape or a
  /// click in the thread.
  void close() => state = null;
}

/// The chat whose state shows full screen, if any (state.md, *Today and Next
/// on the phone*): in the phone's frame from [FormFactor.desktopFrom] wide,
/// as a phone turned sideways, its button at Mark all read's right puts the
/// state open over the whole screen, the chat's app bar, its strip and its
/// composer gone, its row with Mark all read at the screen's top, and the
/// phone's own bars hidden as Android's immersive mode hides them, a swipe
/// from an edge showing them for a moment (the owner, 2026-11-16; L148).
/// Its button again, Back or the window narrowing brings it back, the
/// phone's bars too, and it ends as the state closes or another opens in
/// its place.
final fullStateProvider = NotifierProvider<FullState, ChatId?>(FullState.new);

class FullState extends Notifier<ChatId?> {
  @override
  ChatId? build() {
    ref.listen(openStateProvider, (_, open) {
      if (open != state) state = null;
    });
    // The phone's bars hide as the state goes full screen, and come back,
    // edge to edge as the app draws, as it comes back, whichever way.
    listenSelf((was, full) {
      if ((was == null) == (full == null)) return;
      unawaited(
        SystemChrome.setEnabledSystemUIMode(
          full == null ? SystemUiMode.edgeToEdge : SystemUiMode.immersiveSticky,
        ),
      );
    });
    return null;
  }

  /// Puts [chat]'s state full screen, or back while it is.
  void toggle(ChatId chat) => state = state == chat ? null : chat;

  /// Comes back from full screen, as Back or a narrowing window does.
  void leave() => state = null;
}

/// Whether [chat]'s state shows full screen in [context] ([fullStateProvider]):
/// put so, in the phone's frame from [FormFactor.desktopFrom] wide.
bool fullStateIn(BuildContext context, WidgetRef ref, ChatId chat) =>
    FormFactor.of(context) == FormFactor.phone &&
    FormFactor.wideOf(context) &&
    ref.watch(fullStateProvider) == chat;

/// The item a chat's state opened at, its history showing ([OpenState.openAt]):
/// the chat and the item's id, until the state opens from its strip again.
final stateOpensAtProvider =
    NotifierProvider<StateOpensAt, ({ChatId chat, String item})?>(
      StateOpensAt.new,
    );

class StateOpensAt extends Notifier<({ChatId chat, String item})?> {
  @override
  ({ChatId chat, String item})? build() => null;

  void _at(({ChatId chat, String item})? at) => state = at;
}

/// What you read of each chat's state on this device, ahead of the server's
/// word ([StateBlock.news]): each item by its id, and the version of it you
/// read here, by ✓ on its row, a rest of about a second on it, a click on
/// it, or Mark all read (state.md, *Reading what's new*). The strip's count
/// and the panel's dots drop at once, and the server's watch then says so
/// on every device. A read the server doesn't take is reported and comes
/// back unread, to read again; a mark goes once the server's word has it,
/// or once its item goes, as Clear all takes it, so that an item that comes
/// again under its id is new.
final stateReadsProvider = NotifierProvider.autoDispose
    .family<StateReads, Map<String, int>, ChatId>(StateReads.new);

class StateReads extends Notifier<Map<String, int>> {
  StateReads(this.chat);

  final ChatId chat;

  @override
  Map<String, int> build() {
    ref.listen(stateViewProvider(chat), (_, view) {
      if (view == null || state.isEmpty) return;
      final kept = {
        for (final MapEntry(key: id, value: version) in state.entries)
          if (view.blockOf(id) case final block?
              when block.news != null && block.version >= version)
            id: version,
      };
      if (kept.length != state.length) state = kept;
    });
    return const {};
  }

  /// Reads [block] up to its version, while it's new to you.
  void read(StateBlock block) {
    if (!isUnread(block, state)) return;
    _mark(
      {block.id: block.version},
      ref.read(backendProvider).readState(chat, block.id, block.version),
      "while reading an item of a chat's state",
    );
  }

  /// Mark all read: each item of [view] read, up to the newest version it
  /// shows.
  void readAll(StateView view) {
    final newest = view.updatedAt;
    if (newest == null) return;
    _mark(
      {for (final block in view.unread) block.id: block.version},
      ref.read(backendProvider).seeState(chat, newest, opened: false),
      "while marking a chat's state read",
    );
  }

  /// Marks [marks] read here at once, as [call] tells the server, and takes
  /// back those still standing if it fails, which is reported, while
  /// [doing].
  void _mark(Map<String, int> marks, Future<void> call, String doing) {
    state = {...state, ...marks};
    unawaited(
      call.then<void>(
        (_) {},
        onError: (Object error, StackTrace stack) {
          if (ref.mounted) {
            state = {
              for (final MapEntry(key: id, value: version) in state.entries)
                if (marks[id] != version) id: version,
            };
          }
          reportError(error, stack, doing);
        },
      ),
    );
  }
}

/// Whether [block] is new to you: something changed on it since you read
/// it, and you haven't read its version here ([reads]).
bool isUnread(StateBlock block, Map<String, int> reads) =>
    block.news != null && (reads[block.id] ?? -1) < block.version;

/// The items of [view] new to you, as [isUnread] says, the oldest change
/// first.
List<StateBlock> unreadOf(StateView view, Map<String, int> reads) => [
  for (final block in view.unread)
    if (isUnread(block, reads)) block,
]..sort((a, b) => a.changedAt.compareTo(b.changedAt));

/// Whether chat [ChatId] shows its state's strip under its header, unless
/// what opens there takes its place: while it has words to say, its
/// headline, else what Ruddr knows by itself ([StateView.known]), else, in
/// a chat with no team, what's new to you; so it never stands empty (L608;
/// state.md, *The strip*). While its state is open, it stays, its chevron
/// closing it.
final stateShowsProvider = Provider.autoDispose.family<bool, ChatId>((
  ref,
  chat,
) {
  final state = ref.watch(stateViewProvider(chat));
  if (state == null || state.isEmpty) return false;
  if (ref.watch(openStateProvider.select((open) => open == chat))) return true;
  final team = ref.watch(
    chatsProvider.select(
      (chats) =>
          chats.value?.where((each) => each.id == chat).firstOrNull?.inTeam ??
          false,
    ),
  );
  return _headlineOf(state) != null ||
      state.known(team: team) != null ||
      (!team &&
          unreadOf(state, ref.watch(stateReadsProvider(chat))).isNotEmpty);
});

/// [state]'s headline, null for one with no words.
String? _headlineOf(StateView state) => switch (state.headline?.trim()) {
  null || '' => null,
  _ => state.headline,
};

/// [words], a headline's drawn as its bubble reads it, with its lead, its
/// words up to and with their first colon, in [bold]; no lead when they
/// have no colon.
List<InlineSpan> _withLead(List<TextSpan> words, TextStyle bold) {
  TextSpan inBold(String text, TextStyle? style) =>
      TextSpan(text: text, style: bold.merge(style));
  for (final (at, span) in words.indexed) {
    final colon = span.text?.indexOf(':') ?? -1;
    if (colon < 0) continue;
    final text = span.text!;
    return [
      for (final before in words.take(at)) inBold(before.text!, before.style),
      inBold(text.substring(0, colon + 1), span.style),
      TextSpan(text: text.substring(colon + 1), style: span.style),
      ...words.skip(at + 1),
    ];
  }
  return words;
}

/// Where things stand, under a chat's header (state.md, *The strip*; design
/// page 8's `.st-strip`, page 47's `.sst`): one line, the headline, its
/// words up to a first colon in bold, and when it was written, muted, as
/// the panel's times read, so an old one reads as old (state-r3/p1 A), or,
/// with none, what Ruddr knows by itself, with no time (L608);
/// then, in a chat with no team, how many items are new to you, open or
/// not, which drops as you read each; and a chevron. Coming to a chat with
/// no team with items new to you, the line lists what changed on each
/// instead, in the order they changed, until you open the state (quiet.md,
/// *Since you looked*). They stay as you came, words and order: what
/// changes while the chat shows only adds to the count. Coming back to the
/// chat, as from a member's chat over it on the phone, reads them afresh.
/// A [team]'s chat has neither: nothing in its state is there to read. A
/// tap opens the state over the thread, and closes it again; with the
/// state full screen, it brings it back under the app bar first, still
/// open.
///
/// A chat with nothing to say there shows none ([stateShowsProvider]), and
/// none shows while [folded], as while the team's strip takes its place. On the phone,
/// under the app bar, it draws the thread's top border: with [rule], that
/// border stands alone while no strip shows.
class StateStrip extends HookConsumerWidget {
  const StateStrip({
    super.key,
    required this.chat,
    this.team = false,
    this.folded = false,
    this.rule,
  });

  /// How tall it is under a desktop chat's header, its line with it.
  static const height = 36.0;

  final ChatId chat;

  /// Whether [chat] is a team's ([Chat.inTeam]).
  final bool team;

  /// Whether it gives its place to what opens there instead.
  final bool folded;

  /// What stands in its place while it shows none, if anything: the
  /// thread's top border, under the phone's head.
  final Widget? rule;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hours = Hours.of(context);
    final state = ref.watch(stateViewProvider(chat));
    final open = ref.watch(openStateProvider) == chat;
    final reads = ref.watch(stateReadsProvider(chat));
    final unread = state == null || team
        ? const <StateBlock>[]
        : unreadOf(state, reads);
    // When the headline was written, read again as what it says of it
    // changes, as a time becomes Yesterday.
    final headline = state == null ? null : _headlineOf(state);
    final written = headline == null
        ? null
        : state?.blockOf(StateBlock.now)?.latest?.at;
    final now = useTime(
      ref.watch(clockProvider),
      (now) => lineTimeLabelChanges(written ?? now, now),
    );
    // What changed on the items new to you as you came, in the order they
    // changed, from the first state the chat showed, until you open it.
    final came = useRef<List<String>?>(null);
    final opened = useRef(false);
    // Coming into sight again, as back from a member's chat over it on the
    // phone, the chat reads what changed since you last looked afresh.
    final inSight = TickerMode.valuesOf(context).enabled;
    final wasInSight = useRef(inSight);
    if (inSight && !wasInSight.value) {
      came.value = null;
      opened.value = false;
    }
    wasInSight.value = inSight;
    if (came.value == null && state != null) {
      came.value = [for (final block in unread) ?block.latest?.text];
    }
    if (open) opened.value = true;
    final shows = ref.watch(stateShowsProvider(chat)) && !folded;
    // Its words, or, once they went while its state is open, as its last
    // unit landed, those it had, until it closes.
    final words = headline ?? state?.known(team: team);
    final said = useRef<({String words, List<String> since})?>(null);
    final since = switch (came.value) {
      final came? when came.isNotEmpty && !opened.value => came,
      _ when words == null => [for (final block in unread) ?block.latest?.text],
      _ => const <String>[],
    };
    if (words != null || since.isNotEmpty) {
      said.value = (words: words ?? '', since: since);
    }
    final Widget? line;
    if (shows && said.value != null) {
      line = _Line(
        headline: said.value?.words ?? '',
        written: written == null ? null : lineTimeLabel(written, now, hours),
        since: said.value?.since ?? const [],
        count: unread.length,
        open: open,
        // Full screen, it comes back first, the state staying open, as Back
        // does (design page 8's round 2, full, rule 1).
        onTap: () => ref.read(fullStateProvider) == chat
            ? ref.read(fullStateProvider.notifier).leave()
            : ref.read(openStateProvider.notifier).toggle(chat),
      );
    } else {
      line = null;
    }
    final strip = Fold(child: line);
    final rule = this.rule;
    if (rule == null) return strip;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [strip, if (line == null) rule],
    );
  }
}

/// The strip's line: the state's glyph, its words, how many items are new
/// to you, and the chevron, which turns as it opens. Its words cross-fade
/// as they change: the headline, or Since you looked and the lines listed,
/// each as its bubble reads it (A69).
class _Line extends HookWidget {
  const _Line({
    required this.headline,
    required this.written,
    required this.since,
    required this.count,
    required this.open,
    required this.onTap,
  });

  final String headline;

  /// When the headline was written, as the panel's times read; null while
  /// it has none.
  final String? written;

  /// What changed on the items new to you as you came, which the line
  /// lists in the headline's place.
  final List<String> since;

  /// How many items are new to you.
  final int count;

  /// Whether the state shows open under it.
  final bool open;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final motion = Motion.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final hovered = useState(false);
    final size = phone ? 13.5 : FontSizes.s;
    final bold = TextStyle(fontWeight: FontWeight.w600, color: palette.ink);
    List<TextSpan> line(String text) =>
        messageLineSpans(text, palette: palette, fontSize: size);
    Widget said(List<InlineSpan> spans) => Text.rich(
      TextSpan(children: spans),
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: size, color: palette.ink2),
    );
    final words = KeyedSubtree(
      key: ValueKey((headline, since.join('\n'))),
      child: said(
        since.isEmpty
            ? _withLead(line(headline), bold)
            : [
                TextSpan(text: 'Since you looked:', style: bold),
                const TextSpan(text: ' '),
                for (final (index, each) in since.indexed) ...[
                  if (index > 0) const TextSpan(text: ' · '),
                  ...line(each),
                ],
              ],
      ),
    );
    // When the headline was written, right after its words, which give
    // way to it (page 47's `.hw`).
    final written = since.isEmpty ? this.written : null;
    return TouchTarget(
      child: Semantics(
        button: true,
        expanded: open,
        label: 'Where things stand',
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => hovered.value = true,
          onExit: (_) => hovered.value = false,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: StateFade(
              on: hovered.value,
              builder: (context, t, child) => Container(
                height: phone ? 40 : StateStrip.height,
                padding: EdgeInsets.symmetric(horizontal: phone ? 16 : 20),
                decoration: BoxDecoration(
                  color: Color.lerp(palette.surface, palette.hoverRaised, t),
                  border: PixelBorder.of(
                    context,
                    bottom: BorderSide(color: palette.line),
                  ),
                ),
                child: child,
              ),
              child: Row(
                children: [
                  Glyph(Glyphs.state, size: 14, color: palette.ink3),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(
                          child: AnimatedSwitcher(
                            duration: motion.short,
                            switchInCurve: Motion.curve,
                            switchOutCurve: Motion.reverseCurve,
                            layoutBuilder: (current, previous) => Stack(
                              alignment: Alignment.centerLeft,
                              children: [...previous, ?current],
                            ),
                            child: words,
                          ),
                        ),
                        if (written != null)
                          Padding(
                            padding: const EdgeInsets.only(left: 10),
                            child: Text(
                              written,
                              maxLines: 1,
                              softWrap: false,
                              style: TextStyle(
                                fontSize: size,
                                color: palette.ink3,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Fold(
                    axis: Axis.horizontal,
                    child: count > 0
                        ? Padding(
                            padding: const EdgeInsets.only(left: 10),
                            child: _Count(count),
                          )
                        : null,
                  ),
                  const SizedBox(width: 10),
                  AnimatedRotation(
                    turns: open ? .5 : 0,
                    duration: motion.short,
                    curve: Motion.curve,
                    child: Glyph(
                      Glyphs.chevronDown,
                      size: 14,
                      color: palette.ink3,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// How many items are new to you (the page's `.st-n`): the accent's dot,
/// then `2 new`, its figure changing in place as you read each.
class _Count extends StatelessWidget {
  const _Count(this.count);

  final int count;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(
            color: palette.accent,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          '$count new',
          maxLines: 1,
          softWrap: false,
          style: TextStyle(fontSize: FontSizes.xs, color: palette.ink3),
        ),
      ],
    );
  }
}
