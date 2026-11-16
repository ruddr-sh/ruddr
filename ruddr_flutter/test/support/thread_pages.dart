import 'dart:async';

import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

/// A newest page and a held older page, released by the test.
class HeldThreadPages extends FakeBackend {
  HeldThreadPages({super.chats, required this.newest, required this.older});

  final ThreadPage newest;
  final ThreadPage older;
  final releaseOlder = Completer<void>();

  @override
  Future<ThreadPage> page(ChatId chat, {String? before}) async {
    if (before == null) return newest;
    await releaseOlder.future;
    return older;
  }
}

/// Pages served by their opaque cursors, including empty and overlapping pages.
class CursorPages extends FakeBackend {
  CursorPages({super.chats, required this.pages});

  final Map<String?, ThreadPage> pages;

  @override
  Future<ThreadPage> page(ChatId chat, {String? before}) async =>
      pages[before]!;
}

/// Pages served by their opaque cursors, as [CursorPages] serves them, but
/// for the one that ends at [held], released by the test.
class HeldCursorPages extends FakeBackend {
  HeldCursorPages({super.chats, required this.pages, required this.held});

  final Map<String?, ThreadPage> pages;
  final String held;
  final releaseHeld = Completer<void>();

  @override
  Future<ThreadPage> page(ChatId chat, {String? before}) async {
    if (before == held) await releaseHeld.future;
    return pages[before]!;
  }
}

/// The pages of a backend held in memory, counting the older ones read.
class CountedPages extends FakeBackend {
  CountedPages({super.chats, super.threads, super.pageSize});

  /// How many pages before the newest were read.
  var older = 0;

  @override
  Future<ThreadPage> page(ChatId chat, {String? before}) {
    if (before != null) older++;
    return super.page(chat, before: before);
  }
}

/// The pages of a backend held in memory, each coming [late] after it is
/// asked for, as the server's do.
class LatePages extends FakeBackend {
  LatePages({super.chats, super.threads, super.pageSize, required this.late});

  final Duration late;

  @override
  Future<ThreadPage> page(ChatId chat, {String? before}) async {
    await Future<void>.delayed(late);
    return super.page(chat, before: before);
  }
}

/// The pages of a backend held in memory, [chat]'s failing as the server's
/// do while it starts: its newest page the first [newestFails] times it is
/// asked for, and the pages before it the first [olderFails]. Its chats'
/// streams are the test's to drive.
class FailingPages extends FakeBackend {
  FailingPages({
    super.chats,
    super.threads,
    super.pageSize,
    required this.chat,
    this.newestFails = 0,
    this.olderFails = 0,
  });

  final ChatId chat;
  final int newestFails;
  final int olderFails;

  /// How many times [chat]'s newest page, and the pages before it, were
  /// asked for.
  var newestAsked = 0;
  var olderAsked = 0;

  final _streams = <ChatId, StreamController<ThreadChange>>{};

  @override
  Future<ThreadPage> page(ChatId chat, {String? before}) async {
    if (chat == this.chat) {
      final fails = before == null
          ? newestAsked++ < newestFails
          : olderAsked++ < olderFails;
      if (fails) throw TimeoutException('chat.page');
    }
    return super.page(chat, before: before);
  }

  @override
  Stream<ThreadChange> watchThread(ChatId chat) =>
      (_streams[chat] = StreamController<ThreadChange>()).stream;

  /// Sends [change] on [chat]'s stream.
  void tell(ChatId chat, ThreadChange change) => _streams[chat]!.add(change);
}

/// The pages of a backend held in memory, the newest coming at once and
/// each one before it held on its way until the test lets it come, as a
/// server reading a long record back answers late (L145).
class HeldOlderPages extends FakeBackend {
  HeldOlderPages({super.chats, super.threads, super.pageSize, this.lead});

  /// Where the turns stand as each page begins, as the server says it;
  /// none said without it.
  final PageLead? lead;

  /// How many pages before the newest were asked for.
  var asked = 0;

  /// What the pages asked for wait on, made in the zone that asks, so that
  /// a widget test's own clock lets them come.
  Completer<void>? _held;

  var _holds = true;

  @override
  Future<ThreadPage> page(ChatId chat, {String? before}) async {
    if (before != null) {
      asked++;
      if (_holds) await (_held ??= Completer<void>()).future;
    }
    final page = await super.page(chat, before: before);
    return ThreadPage(items: page.items, before: page.before, lead: lead);
  }

  /// Lets the pages asked for so far come; the next one is held again.
  void letOlderCome() {
    _held?.complete();
    _held = null;
  }

  /// Lets the pages asked for so far come, and every one after them.
  void letAllCome() {
    _holds = false;
    letOlderCome();
  }
}
