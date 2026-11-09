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

/// An older page that fails once and succeeds when requested again.
class RetryPages extends FakeBackend {
  RetryPages({required this.newest, required this.older});

  final ThreadPage newest;
  final ThreadPage older;
  bool failed = false;

  @override
  Future<ThreadPage> page(ChatId chat, {String? before}) async {
    if (before == null) return newest;
    if (!failed) {
      failed = true;
      throw StateError('temporary page failure');
    }
    return older;
  }
}
