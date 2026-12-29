import 'dart:typed_data';
import 'dart:ui' show Size;

import 'package:flutter/foundation.dart' show immutable;

import 'chat.dart';
import 'page.dart' show PageId;

/// Where a picture you sent is, which the server reads it from: a chat, a
/// page's notes, a project's note, or your boxes.
@immutable
sealed class PictureAt {
  const PictureAt();
}

/// Of a message of yours in [chat], or of a thread or a decision of its.
final class InChat extends PictureAt {
  const InChat(this.chat);

  final ChatId chat;

  @override
  bool operator ==(Object other) => other is InChat && other.chat == chat;

  @override
  int get hashCode => Object.hash(InChat, chat);
}

/// Of a note on [page], wherever the server keeps it: its chat's, or the
/// review's own while no chat holds it (S567).
final class OnPage extends PictureAt {
  const OnPage(this.page);

  final PageId page;

  @override
  bool operator ==(Object other) => other is OnPage && other.page == page;

  @override
  int get hashCode => Object.hash(OnPage, page);
}

/// Of the project's note [note] (L114).
final class InNote extends PictureAt {
  const InNote(this.note);

  final String note;

  @override
  bool operator ==(Object other) => other is InNote && other.note == note;

  @override
  int get hashCode => Object.hash(InNote, note);
}

/// Of one of your boxes, or of a message you staged (S748).
final class InBoxes extends PictureAt {
  const InBoxes();
}

/// The room a picture covers, in the screen's own pixels.
typedef PictureRoom = ({int width, int height});

/// A picture as it's read, by its bytes, whole or drawn no larger than the
/// room asked for; and how large the [whole] one is, in pixels, null where
/// only its bytes say.
typedef Picture = ({Uint8List bytes, Size? whole});
