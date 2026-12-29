import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';

import 'builds.dart';
import 'large_team.dart' show tellChat, workingFaces;

/// What building nothing, laying nothing out and painting nothing comes to
/// ([workUnder]).
const Work noWork = (built: 0, made: 0, laidOut: 0, painted: 0);

/// Tells of [chat]'s latest line, [line], as its row says it, a second after
/// the one before.
Future<void> tellLatest(
  WidgetTester tester,
  FakeBackend backend,
  ChatId chat,
  String line,
) => tellChat(
  tester,
  backend,
  chat,
  (chat) => chat.copyWith(
    latest: line,
    latestAt: chat.latestAt!.add(const Duration(seconds: 1)),
  ),
);

/// What [place], where a thread is open, does as [chat]'s agent writes the
/// line [line], but for a face that moves, which paints each frame.
Future<Work> workAtLine(
  WidgetTester tester,
  Finder place,
  FakeBackend backend,
  ChatId chat,
  String line,
) => workUnder(
  place,
  apart: workingFaces,
  () => tellLatest(tester, backend, chat, line),
);
