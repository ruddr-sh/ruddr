import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/model/box_draft.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/shortcuts.dart' show MessageChip;
import 'package:ruddr_flutter/src/model/thread.dart' show YourImage;
import 'package:ruddr_flutter/src/shell/notes_state.dart';

import 'app.dart';
import 'calls.dart' show containerOf;
import 'cut_off.dart';
import 'fixtures.dart';
import 'images.dart' show searchScreen;
import 'motion.dart';
import 'notes.dart';
import 'phone.dart' show setWindowSize;

// A note of a project's, with a picture in it, sent to a chat whose server
// can't be reached (A635).

/// kestrel's notes and the shell page's chats at rest, on a server that can go
/// ([CutOff]), which takes a chat's draft as the real one does: one naming a
/// picture it doesn't hold is refused whole (`ChatImages.checkHeld`).
class HoldsItsPictures extends CutOff {
  HoldsItsPictures()
    : super(
        chats: ChatState.atRest,
        projects: ProjectState.projects,
        notes: {Projects.kestrel.id: NotesState.notes},
      );

  @override
  Future<ChatDraft> setDraft(
    ChatId chat,
    String text, {
    List<DraftImage> images = const [],
    List<MessageChip> chips = const [],
    String? extra,
    DraftTyped? typed,
  }) async {
    await reaches();
    for (final DraftImage(:id) in images) {
      if (!boxDrafts.pictures.containsKey(id)) throw Refused('no picture $id');
    }
    return super.setDraft(
      chat,
      text,
      images: images,
      chips: chips,
      extra: extra,
      typed: typed,
    );
  }

  /// Search's draft as every device has it: whether it says [words], and how
  /// many pictures it has.
  (bool, int) searchHolds(String words) {
    final draft = draftOf(ChatState.search.id);
    return (draft?.text.contains(words) ?? false, draft?.images.length ?? 0);
  }
}

/// Ruddr in a window of size [window], what it keeps on its device staying
/// there as you quit it.
final class NoteToSearch {
  NoteToSearch(this.window);

  final Size window;
  final server = HoldsItsPictures();
  final _device = SendsOnDevice();

  /// Opens Ruddr on Search.
  Future<void> opens(WidgetTester tester) async {
    setWindowSize(tester, window);
    await pumpApp(
      tester,
      backend: server,
      overrides: cutOffStart(server, sends: _device),
    );
    await showChat(tester, ChatState.search.id);
    await _goes(tester);
  }

  /// Writes [words] and a picture after them in Where the reviews page goes,
  /// which the server takes, and sends the note to Search with no connection.
  Future<void> sendsNote(WidgetTester tester, String words) async {
    final app = containerOf(tester);
    final notes = app.listen(notesProvider(Projects.kestrel.id), (_, _) {});
    await _goes(tester);
    final kestrels = app.read(notesProvider(Projects.kestrel.id).notifier)
      ..open(NotesState.reviews.id);
    final mark = pasteIn(
      app,
      NotesState.reviews,
      YourImage(
        name: 'belt.png',
        bytes: Uint8List.fromList(searchScreen(width: 320, height: 160)),
      ),
    );
    writeWordsIn(app, NotesState.reviews, '$words $mark');
    kestrels.leave(NotesState.reviews.id);
    await _goes(tester);
    server.goAway();
    await tester.pump();
    kestrels.sendTo(
      NotesState.reviews.id,
      chat: ChatState.search.id,
      name: 'Search',
    );
    await _goes(tester);
    notes.close();
  }

  /// Presses Cancel under it in Search's thread.
  Future<void> cancels(WidgetTester tester) async {
    await tester.tap(find.text('Cancel').first);
    await settle(tester);
  }

  /// The connection is back, and what waited for it goes.
  Future<void> isBack(WidgetTester tester) async {
    await comeBack(tester, server);
    await _goes(tester);
  }

  /// Quits Ruddr for over a day, and opens it with the connection back.
  Future<void> opensADayLater(WidgetTester tester) async {
    await closeWindow(tester);
    _device.waitADay();
    server.comeBack();
    await opens(tester);
  }

  /// Lets what's on its way, and what waits on a pause, go.
  static Future<void> _goes(WidgetTester tester) async {
    for (var times = 0; times < 6; times++) {
      await tester.pump(const Duration(seconds: 1));
    }
  }
}
