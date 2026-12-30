import 'dart:async';

import 'package:pool/pool.dart';

/// The reads of files the chats' models make at once, at most, whoever
/// reads (S352): each a state block's view, a page's or a decision's, its
/// own files one after another. One bound for the whole server, which its
/// state and its decisions share ([filesBound]), as 38 models build at
/// once after a start: far under the files it may have open (S981), which its
/// tails, hc and its database share too.
const filesAtOnce = 64;

/// A bound of [filesAtOnce] reads at once, the first asked first served.
Pool filesBound() => Pool(filesAtOnce);

/// The reads under way outside a service's writes, by what each reads
/// (S349, S352): a state block's versions, a decision's or a page's files.
/// A write that changes or removes those files waits for the reads begun
/// before it ([done], [idle]), so that a read taken before reads them as
/// they were, whole.
final class ReadsUnderWay<K> {
  final _reads = <K, Set<Future<void>>>{};

  /// Runs [read], a read of the files of [keys]: their removal waits till
  /// it's done.
  Future<T> run<T>(Iterable<K> keys, Future<T> Function() read) {
    final result = read();
    final done = result.then<void>((_) {}, onError: (Object _) {});
    final of = {...keys};
    for (final key in of) {
      (_reads[key] ??= {}).add(done);
    }
    unawaited(
      done.then((_) {
        for (final key in of) {
          final reads = _reads[key];
          if (reads == null) continue;
          reads.remove(done);
          if (reads.isEmpty) _reads.remove(key);
        }
      }),
    );
    return result;
  }

  /// How many reads of [key]'s files are under way.
  int of(K key) => _reads[key]?.length ?? 0;

  /// Done once the reads of [key]'s files under way now are.
  Future<void> done(K key) => Future.wait([...?_reads[key]]);

  /// The reads under way now, of any key's files, each once.
  Set<Future<void>> get _all => {for (final reads in _reads.values) ...reads};

  /// How many reads are under way, of any key's files.
  int get count => _all.length;

  /// Done once the reads under way now, of any key's files, are.
  Future<void> get idle => Future.wait(_all);
}
