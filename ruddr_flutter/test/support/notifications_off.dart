import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/notifications_off.dart';
import 'package:ruddr_flutter/src/shell/system_settings.dart';

import 'app.dart';
import 'system.dart';

// A device whose notifications are off (A599), as its tests set it: what it
// keeps, what its settings open, and what calls you while Ruddr is away.

/// What the device keeps of it from one start to the next, in the test's
/// memory in its file's place.
class KeptOff extends OffKeptFile {
  KeptOff([this.now = const OffKept()]) : super(File('kept-in-memory'));

  /// What it keeps now, as the next start reads it.
  OffKept now;

  @override
  Future<OffKept> read() async => now;

  @override
  Future<void> write(OffKept value) async => now = value;

  /// The app's overrides, to start with what it keeps, and keep it.
  List<Override> get overrides => [
    offKeptFileProvider.overrideWithValue(this),
    offKeptAtStartProvider.overrideWithValue(now),
  ];
}

/// The system's settings, as Ruddr opens its own page there: each part it
/// opened, in order.
class OpenedSettings {
  final parts = <SettingsPart>[];

  Override get override =>
      openSettingsProvider.overrideWithValue((part) async => parts.add(part));
}

/// Puts the phone's Ruddr away, or brings it back, as the phone does, and
/// lets what that has it read come.
Future<void> putAway(WidgetTester tester) async {
  await moveAppTo(tester, AppLifecycleState.paused);
  await deliver(tester);
}

Future<void> comeBack(WidgetTester tester) async {
  await moveAppTo(tester, AppLifecycleState.resumed);
  await deliver(tester);
}

/// Has [chat]'s agent have something for you at [at], as its server tells
/// every app, last seen by you at [seen] on any device, never for none.
Future<void> callsYou(
  WidgetTester tester,
  FakeBackend backend,
  ChatId chat, {
  required DateTime at,
  DateTime? seen,
}) => changeChat(
  tester,
  backend,
  chat,
  (chat) => chat.copyWith(forYouAt: at, seenAt: seen),
);
