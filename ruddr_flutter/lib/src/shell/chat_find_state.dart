import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_client/find_words.dart';
import 'package:ruddr_client/server_lacks.dart';

import '../backend/backend.dart';
import '../model/background_opened.dart' show RunOf;
import '../model/chat.dart';
import '../model/chat_find.dart';
import '../model/thread.dart' show ThreadPlace;
import 'decisions_state.dart';
import 'files_view.dart' show filesFindPause;
import 'phone_line.dart' show phoneFrameProvider, phoneLineProvider;
import 'thread_state.dart';

// Find in a chat (A550; design page 129, *Find in a chat, and among your
// chats*): what it looks for, what it found so far, and the one you're on.

/// Where a chat's Find has its thread go: [to] one it found, or [back] to
/// where you were reading before it went anywhere.
@immutable
class FindGoes {
  const FindGoes._(this.serial, {this.to, this.back});

  /// Each one's own, so that the same place asked for again goes again.
  final int serial;

  final FoundItem? to;
  final ReadingPlace? back;
}

/// Where you were reading in a chat: where its view stood, none for its
/// foot, and when what stood at the view's foot came, by which the chat
/// opens there again.
typedef ReadingPlace = ({ThreadPlace? place, DateTime? at});

/// What a chat's Find is at: the words [typed], what it [found] for them, the
/// newest first, how far back it has read, and which of them you're [on].
@immutable
class ChatFinding {
  const ChatFinding({
    this.typed = '',
    this.found = const [],
    this.before = const [],
    this.readBackTo,
    this.reads = false,
    this.told = false,
    this.more = false,
    this.failed,
    this.on,
    this.stays = false,
    this.asks = 0,
    this.goes,
    this.open = false,
  });

  final String typed;

  /// What [typed] found: these alone are counted, and gone to.
  final List<FoundItem> found;

  /// What the words before [typed] found, which its list keeps drawn until
  /// it's [told] something of [typed], so that the list doesn't go empty as
  /// you type on.
  final List<FoundItem> before;

  final DateTime? readBackTo;

  /// Whether it still reads the chat back for [typed].
  final bool reads;

  /// Whether it has said anything of [typed] yet, or that it can't.
  final bool told;

  /// Whether it stopped with more left to find.
  final bool more;

  /// Why it couldn't read further back; null while it didn't fail.
  final Object? failed;

  /// Which of [found] you're on, by its place among them; null for none.
  final int? on;

  /// Whether you stay in the chat where it took you, as Enter does: Find
  /// closes without going back.
  final bool stays;

  /// How many times you asked for it, each of which puts the cursor in its
  /// words, all of them selected.
  final int asks;

  final FindGoes? goes;

  /// Whether a subagent's run's field stands, which no panel of its own holds
  /// (A766).
  final bool open;

  /// What its list draws.
  List<FoundItem> get listed => told ? found : before;

  /// The one you're on.
  FoundItem? get onItem => switch (on) {
    final at? => found.elementAtOrNull(at),
    null => null,
  };

  ChatFinding _with({
    String? typed,
    List<FoundItem>? found,
    List<FoundItem>? before,
    DateTime? Function()? readBackTo,
    bool? reads,
    bool? told,
    bool? more,
    Object? Function()? failed,
    int? Function()? on,
    bool? stays,
    int? asks,
    FindGoes? goes,
    bool? open,
  }) => ChatFinding(
    typed: typed ?? this.typed,
    found: found ?? this.found,
    before: before ?? this.before,
    readBackTo: readBackTo == null ? this.readBackTo : readBackTo(),
    reads: reads ?? this.reads,
    told: told ?? this.told,
    more: more ?? this.more,
    failed: failed == null ? this.failed : failed(),
    on: on == null ? this.on : on(),
    stays: stays ?? this.stays,
    asks: asks ?? this.asks,
    goes: goes ?? this.goes,
    open: open ?? this.open,
  );
}

/// Chat [ChatId]'s Find, while its panel, or its screen on the phone, holds
/// it ([SidePanel.find]); closed, it keeps the words you typed last, for as
/// long as the app runs, and nothing it found.
final chatFindProvider = NotifierProvider.family<ChatFind, ChatFinding, ChatId>(
  ChatFind.new,
);

/// The Find of a chat's subagent's run, while something shows the run (A766).
final runFindProvider = NotifierProvider.autoDispose
    .family<ChatFind, ChatFinding, RunOf>(ChatFind.ofRun);

/// The Find of what a view of [chat] draws: of its subagent's [run], or, with
/// none, the chat's.
NotifierProvider<ChatFind, ChatFinding> viewedFind(ChatId chat, String? run) =>
    run == null
    ? chatFindProvider(chat)
    : runFindProvider((chat: chat, id: run));

/// Whether chat [ChatId]'s Find is open: in its panel, or in a screen of the
/// phone's under the one that shows, which Back goes back to as it stood;
/// never in the line the desktop's frame has none of.
final _openProvider = Provider.autoDispose.family<bool, ChatId>(
  (ref, chat) =>
      ref.watch(
        sidePanelsProvider.select(
          (panels) => panels.values.any((panel) => panel.findShown == chat),
        ),
      ) ||
      ref.read(phoneFrameProvider).stands &&
          ref.watch(
            phoneLineProvider.select(
              (line) => line.all.any((step) => step.panel.findShown == chat),
            ),
          ),
);

class ChatFind extends Notifier<ChatFinding> {
  ChatFind(this.chat) : run = null;

  /// That of a subagent's run, [of], whose field stands in its panel's head: with
  /// no list of what it found, it takes you to the newest as it finds it.
  ChatFind.ofRun(RunOf of) : chat = of.chat, run = of.id;

  final ChatId chat;
  final String? run;

  StreamSubscription<ChatFound>? _reading;
  Timer? _settles;

  /// What it last asked the server for.
  FindWords? _asked;

  /// Where you were reading as it first took the chat elsewhere.
  ReadingPlace? _from;

  /// Whether the server ended it before its last word, as another Find of
  /// this device's takes its place there.
  var _cut = false;

  /// Whether what shows it is off show, as while you're in another chat.
  var _away = false;

  /// What a key you pressed before it found anything does once it has
  /// ([onceFound]).
  void Function()? _waits;

  /// Hears it close, while it's open.
  ProviderSubscription<bool>? _open;

  var _serial = 0;

  /// The last place it had its thread go to that a thread took ([took]): one
  /// that comes to show the chat takes a later one, as the chat a Find among
  /// your chats opens at a message (A630), and none before it.
  int get taken => _taken;
  var _taken = 0;

  /// The chat's thread went where [goes] has it.
  void took(FindGoes goes) => _taken = goes.serial;

  @override
  ChatFinding build() {
    // The PC's Ruddr may be back from the update it was asked for.
    final heardAgain = ref.read(backendProvider).reach.heardAgain;
    void back() {
      if (state.failed is ServerLacks) _find();
    }

    heardAgain.addListener(back);
    ref
      ..onDispose(() => heardAgain.removeListener(back))
      ..onDispose(_stop);
    return const ChatFinding();
  }

  void _hears() {
    if (run != null) return;
    _open ??= ref.listen(_openProvider(chat), (_, open) {
      if (!open) _closed();
    });
  }

  /// It opens on [typed] at [to], the newest message a Find among your chats
  /// found in this one (A630): the chat goes there at once, and the rest
  /// come as it reads the chat back, [to] standing until it's read.
  void lookAt(String typed, FoundItem to) {
    _hears();
    _stop();
    _waits = null;
    _from ??= _reads;
    state = ChatFinding(
      typed: typed,
      found: [to],
      told: true,
      on: 0,
      asks: state.asks + 1,
      goes: FindGoes._(++_serial, to: to),
    );
    _find();
  }

  /// You asked for it: the cursor goes in its words, which it looks for
  /// anew unless it holds what they find.
  void ask() {
    _hears();
    state = state._with(asks: state.asks + 1, open: run != null);
    if (_asked == null) _find();
  }

  /// Looks for [typed] as you type it, once you stop a moment.
  void look(String typed) {
    final words = FindWords.of(typed);
    if (listEquals(words.parts, FindWords.of(state.typed).parts)) {
      state = state._with(typed: typed);
      return;
    }
    _stop();
    _waits = null;
    state = state._with(
      typed: typed,
      found: const [],
      before: words.isEmpty ? const [] : state.listed,
      reads: !words.isEmpty,
      told: false,
      more: false,
      readBackTo: () => null,
      failed: () => null,
      on: () => null,
    );
    if (words.isEmpty) return;
    _settles = Timer(filesFindPause, _find);
    if (run != null) _waits = () => go(0);
  }

  /// Reads the chat back again, after it couldn't.
  void again() => _find();

  /// It's on show: one that another chat's Find cut short, while that chat
  /// showed, reads the chat back again.
  void shows() {
    _away = false;
    if (_cut) _find();
  }

  /// It goes off show. Cut short from here on, it stands as it is, still to be
  /// read back, until it [shows] again.
  void leaves() => _away = true;

  /// Reads the chat back for the words typed. What they found already, as
  /// when it reads back [again], stands, and you stay on the one you're on:
  /// one it no longer finds goes as it finds an older one, or ends, not as
  /// it has read back past it.
  void _find() {
    _stop();
    final words = FindWords.of(state.typed);
    if (words.isEmpty) return;
    _asked = words;
    _cut = false;
    state = state._with(
      reads: true,
      more: false,
      readBackTo: () => null,
      failed: () => null,
    );
    final stood = state.found;
    final finds = <FoundItem>[];
    var done = false;
    void failed(Object error) {
      _stop();
      state = state._with(
        before: const [],
        reads: false,
        told: true,
        failed: () => error,
      );
      _went();
    }

    final backend = ref.read(backendProvider);
    final read = switch (run) {
      final run? => backend.findInSubagentRun(chat, run, state.typed),
      null => backend.findInChat(chat, state.typed),
    };
    _reading = read.listen(
      (news) {
        done = news.done;
        finds.addAll(news.items);
        final to = finds.lastOrNull?.at;
        final found = List<FoundItem>.unmodifiable([
          ...finds,
          if (!done)
            for (final item in stood)
              if ((to == null || !item.at.isAfter(to)) &&
                  _placeIn(finds, item) == null)
                item,
        ]);
        final on = _placeIn(found, state.onItem);
        state = state._with(
          found: found,
          before: const [],
          readBackTo: () => news.readBackTo ?? state.readBackTo,
          reads: !done,
          told: true,
          more: news.more,
          on: () => on,
        );
        _went();
      },
      onError: failed,
      onDone: () {
        if (done) return;
        _away ? _stop() : failed(const OutOfReach());
        _cut = true;
      },
      cancelOnError: true,
    );
  }

  void _stop() {
    _settles?.cancel();
    _settles = null;
    unawaited(_reading?.cancel());
    _reading = null;
    _asked = null;
  }

  /// Where [item] stands among [found]; null where it isn't, or for none.
  static int? _placeIn(List<FoundItem> found, FoundItem? item) {
    if (item == null) return null;
    final at = found.indexWhere(
      (each) => each.itemId == item.itemId && each.kind == item.kind,
    );
    return at < 0 ? null : at;
  }

  /// Does what a key you pressed asks of what it found, [then]: at once,
  /// where it has found any; else as the first of them comes, unless you
  /// change the words, press another or close it first, or it finds none.
  void onceFound(void Function() then) {
    _waits = then;
    _went();
  }

  void _went() {
    final then = _waits;
    if (then == null || state.found.isEmpty && state.reads) return;
    _waits = null;
    if (state.found.isNotEmpty) then();
  }

  /// Takes the chat to the [at]th it found, your words lit in it.
  void go(int at) {
    final to = state.found.elementAtOrNull(at);
    if (to == null) return;
    _from ??= _reads;
    state = state._with(
      on: () => at,
      stays: false,
      goes: FindGoes._(++_serial, to: to),
    );
  }

  /// The one [by] after the one you're on, an older one, or before it: the
  /// first with none yet; null past either end, or with none found.
  int? stepped(int by) {
    final at = switch (state.on) {
      final on? => on + by,
      null => 0,
    };
    return at >= 0 && at < state.found.length ? at : null;
  }

  /// You stay where it took you: closed, it leaves the chat there.
  void stay() {
    if (state.on == null) return;
    _from = null;
    state = state._with(stays: true);
  }

  /// You went elsewhere in the chat by yourself, as to its latest: it holds
  /// you on none of them.
  void letGo() {
    _from = null;
    _waits = null;
    if (state.on != null) state = state._with(on: () => null);
  }

  /// Takes the chat back to where you were reading before it went anywhere,
  /// as Escape and the phone's Back do as they close it.
  void goBack() {
    if (_from case final from?) {
      _from = null;
      state = state._with(goes: FindGoes._(++_serial, back: from));
    }
  }

  /// Closes a run's, back where you were reading.
  void close() {
    goBack();
    _closed();
  }

  /// Where the chat's view stands now.
  ReadingPlace get _reads {
    final thread = viewedThread(chat, run);
    final place = ref.read(thread.notifier).standsAt;
    return (
      place: place,
      at: switch (place?.at) {
        final id? =>
          ref.read(thread).items.where((item) => item.id == id).firstOrNull?.at,
        null => null,
      },
    );
  }

  void _closed() {
    _cut = false;
    _waits = null;
    _open?.close();
    _open = null;
    _stop();
    _from = null;
    state = ChatFinding(typed: state.typed, asks: state.asks, goes: state.goes);
  }
}
