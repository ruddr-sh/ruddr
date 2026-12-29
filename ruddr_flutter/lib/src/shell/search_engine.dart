import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/chat.dart';
import '../model/thread.dart';
import 'live_pages.dart';
import 'trail.dart';
import 'window_place.dart';

// Your search engine (live.md, *A new page*; page 19 v6; L119): words a new
// page's field takes, and words you select anywhere in Ruddr, search with
// it, the results a live page like any other, from its address with the
// words in it. Google, unless you choose another, which this machine keeps.

/// The search engines you choose among, each with the address its results
/// are at.
enum SearchEngine {
  google('Google', 'https://www.google.com/search?q='),
  duckDuckGo('DuckDuckGo', 'https://duckduckgo.com/?q='),
  bing('Bing', 'https://www.bing.com/search?q='),
  brave('Brave', 'https://search.brave.com/search?q=');

  const SearchEngine(this.label, this._results);

  /// Its name, as its menu says it.
  final String label;

  final String _results;

  /// The address of its results for [words].
  Uri searchFor(String words) =>
      Uri.parse('$_results${Uri.encodeQueryComponent(words.trim())}');
}

/// The file this machine keeps your search engine in, beside the window's
/// other files ([keptFileHere]).
class SearchEngineFile with KeptWhole<SearchEngine> {
  SearchEngineFile(this.file);

  final File file;

  /// `search_engine.json` where the app keeps its files on this device.
  /// None without a folder for it.
  static SearchEngineFile? here() =>
      switch (keptFileHere('search_engine.json')) {
        final file? => SearchEngineFile(file),
        null => null,
      };

  /// The engine kept; null while none is, or what's kept names none.
  @override
  Future<SearchEngine?> read() async {
    try {
      return decode(await file.readAsString());
    } on FileSystemException {
      // None kept yet.
      return null;
    }
  }

  /// Keeps [engine], whole or not at all ([writeWhole]).
  @override
  Future<void> write(SearchEngine engine) => writeWhole(file, encode(engine));

  /// [kept] as the engine it names; null for none.
  static SearchEngine? decode(String kept) {
    try {
      if (jsonDecode(kept) case {'engine': final String name}) {
        return SearchEngine.values.where((e) => e.name == name).firstOrNull;
      }
    } on FormatException {
      // Not an engine.
    }
    return null;
  }

  static String encode(SearchEngine engine) =>
      jsonEncode({'engine': engine.name});
}

/// Where this machine keeps your search engine, which `main` sets; none in
/// tests, unless one gives it.
final searchEngineFileProvider = Provider<SearchEngineFile?>((ref) => null);

/// The search engine you chose as the window starts, as kept
/// ([SearchEngineFile]), which `main` sets; null while you've chosen none.
final searchEngineAtStartProvider = Provider<SearchEngine?>((ref) => null);

/// The search engine you chose, which this machine keeps for the next
/// window; null while you've chosen none, and words search with Google
/// ([searchingWith]).
final searchEngineProvider =
    NotifierProvider<SearchEngineChoice, SearchEngine?>(SearchEngineChoice.new);

/// The engine words search with, [chosen] or, with none chosen, Google.
SearchEngine searchingWith(SearchEngine? chosen) =>
    chosen ?? SearchEngine.google;

class SearchEngineChoice extends Notifier<SearchEngine?> {
  @override
  SearchEngine? build() => ref.read(searchEngineAtStartProvider);

  /// Searches with [engine] from now on, kept for the next window.
  void choose(SearchEngine engine) {
    if (engine == state) return;
    state = engine;
    ref.read(searchEngineFileProvider)?.keep(engine);
  }

  /// Once every choice so far is kept.
  Future<void> kept() =>
      ref.read(searchEngineFileProvider)?.written ?? Future.value();
}

/// What a new page's field takes [typed] for (live.md, *A new page*): the
/// address it names, one with a scheme, or with no space and a dot or
/// `localhost` in it, over https when it names no scheme; else null, for
/// words to search.
Uri? newPageAddressOf(String typed) {
  final words = typed.trim();
  if (words.isEmpty || words.contains(RegExp(r'\s'))) return null;
  if (words.contains('://')) return webAddressOf(words);
  final host = words.split(RegExp('[/:?#]')).first.toLowerCase();
  if (!host.contains('.') && host != 'localhost') return null;
  return webAddressOf(
    '${host == 'localhost' || host.startsWith('127.') ? 'http' : 'https'}'
    '://$words',
  );
}

/// Opens what a new page's field takes [typed] for, as [read] reads it: the
/// address it names, else your search engine's results for its words, as a
/// live page of [chat], in the side panel, its tab right after the one on
/// screen (live.md, *Round 2: the head beside the page*). Nothing for
/// nothing typed.
void openNewPage(
  T Function<T>(ProviderListenable<T> provider) read,
  String typed, {
  required ChatId? chat,
}) {
  if (typed.trim().isEmpty) return;
  final url =
      newPageAddressOf(typed) ??
      searchingWith(read(searchEngineProvider)).searchFor(typed);
  openLivePage(read, url, from: chat, next: true);
}

/// Searches [words] you selected with your search engine, as Search beside
/// Copy does (live.md, *A new page*): its results a live page of [chat] in
/// the panel, the chat staying where it is.
void searchSelected(
  BuildContext context,
  WidgetRef ref,
  String words, {
  required ChatId? chat,
}) {
  if (words.trim().isEmpty) return;
  openLivePage(
    ref.read,
    searchingWith(ref.read(searchEngineProvider)).searchFor(words),
    from: chat,
    place: PlaceHere.of(context, ref),
  );
}

/// Search, a selection's menu's item for the words [selected] (live.md,
/// *A new page*); none while they hold no words.
ContextMenuButtonItem? searchItem({
  required String selected,
  required VoidCallback onSearch,
}) => selected.trim().isEmpty
    ? null
    : ContextMenuButtonItem(label: 'Search', onPressed: onSearch);

/// [items], a selection's menu on the desktop, with Search before its Copy,
/// or first with none, while [selected] holds words (live.md, *A new
/// page*).
List<ContextMenuButtonItem> withSearch(
  List<ContextMenuButtonItem> items, {
  required String selected,
  required VoidCallback onSearch,
}) {
  final search = searchItem(selected: selected, onSearch: onSearch);
  if (search == null) return items;
  final copy = items.indexWhere(
    (item) => item.type == ContextMenuButtonType.copy,
  );
  return [...items]..insert(copy < 0 ? 0 : copy, search);
}
