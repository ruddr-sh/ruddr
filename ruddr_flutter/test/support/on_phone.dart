import 'dart:isolate';

import 'package:ruddr_flutter/src/backend/anywhere_way.dart';
import 'package:ruddr_flutter/src/backend/phone_ways.dart';
import 'package:ruddr_flutter/src/backend/server_api.dart';
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/model/phone_pairing.dart';

// The phone's side of a test of its ways in, mechanics only: in an isolate
// of its own, as the phone's main isolate and its push handler's are.
// There the phone's https stands before the isolate's first WebSocket,
// which keeps the https that stood then ([PinnedHttps]), where a test's
// isolate opened one first, the test runner's own. What runs there is
// sent there: a test gives it what an isolate can take, as a function of
// its file's top level, and nothing that holds a socket or iroh's endpoint.

/// What [act] does with the ways in of a phone that keeps [keep], started
/// as the app starts them ([PhoneWays.start]), with [built] its address
/// built in, and through its API ([ClientApi.local]), each call carrying
/// the token [keep] holds, as the app's do ([ServerApi.pairedTokenLoading]).
/// With [anywhere], the phone dials the way it makes there with [keep]
/// third (A332), each try through it taking [anywhereWithin] at most.
Future<T> withPhoneWays<T>(
  MemoryTokens keep,
  Future<T> Function(PhoneWays ways, ClientApi api) act, {
  Uri? built,
  AnywhereWay Function(TokenKeep keep)? anywhere,
  Duration anywhereWithin = IrohAnywhere.dialsWithin,
}) => Isolate.run(() async {
  final ways = await PhoneWays.start(
    keep: keep,
    built: built ?? Uri.parse('http://127.0.0.1:1/'),
    anywhere: anywhere?.call(keep),
    anywhereWithin: anywhereWithin,
  );
  final api = ClientApi.local(ways.server)..pairedTokenLoading = keep.read();
  try {
    return await act(ways, api);
  } finally {
    api.client.close();
  }
});

/// What [read] reads through the API of a phone that keeps the PC [kept]
/// and [token] ([withPhoneWays]).
Future<T> onPhone<T>(
  PairedPc kept,
  Future<T> Function(ClientApi api) read, {
  required String token,
  AnywhereWay Function(TokenKeep keep)? anywhere,
}) => withPhoneWays(
  MemoryTokens(token, kept),
  (_, api) => read(api),
  anywhere: anywhere,
);
