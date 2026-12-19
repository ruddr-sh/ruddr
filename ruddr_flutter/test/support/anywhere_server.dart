import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart' show sha256;
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_pass/ruddr_pass.dart';

import 'iroh.dart';

// Ruddr's server started signed in with Anywhere (A332), as the server's
// own tests start it (`signedInWithAnywhere`, `anywhereEnvironment`), which
// the app's tests can't import, mechanics only.

/// The key the tests sign the server's pass with, which
/// [anywhereEnvironment] names to it.
final testPassKey = PassSigningKey.generate(id: 'the-anywhere-tests-key');

/// This machine's id as Ruddr's server reads it (`MachineId`, S418): the
/// SHA-256 of Ruddr's salt and the system's own id, Windows'
/// `MachineGuid` inside WSL, else Linux's `/etc/machine-id`. A pass names
/// the machine it's for by it. A copy of the server's reading: the server
/// tells its id to ruddr.sh alone, as a sign-in starts, never to the app,
/// and the server these tests start is signed in already (A332's review).
Future<String> thisMachineId() async {
  String? system;
  final version = await File('/proc/version').readAsString();
  if (version.toLowerCase().contains('microsoft')) {
    final drive = '${(await Process.run('wslpath', ['-u', r'C:\'])).stdout}'
        .trim();
    final told = await Process.run(
      '${drive.endsWith('/') ? drive.substring(0, drive.length - 1) : drive}'
      '/Windows/System32/reg.exe',
      ['query', r'HKLM\SOFTWARE\Microsoft\Cryptography', '/v', 'MachineGuid'],
      workingDirectory: drive,
    );
    system = RegExp(
      r'^\s*MachineGuid\s+REG_SZ\s+(\S+)\s*$',
      multiLine: true,
    ).firstMatch('${told.stdout}')?[1];
  }
  system ??= (await File('/etc/machine-id').readAsString()).trim();
  return sha256
      .convert(
        utf8.encode(
          'ruddr.sh machine id, 2026-12\n${system.trim().toLowerCase()}',
        ),
      )
      .toString();
}

/// What a machine signed in keeps in its data folder: a credential and an
/// account no cloud knows, and a pass [testPassKey] signed for this
/// machine, holding Anywhere for 14 days from now; its renewal far off, so
/// the server starts signed in with it.
Future<Map<String, String>> signedInWithAnywhere() async {
  const account = '00000000-0000-4000-8000-000000000001';
  final now = DateTime.now().toUtc();
  return {
    'account/account.json': jsonEncode({
      'credential': 'a-test-credential',
      'account': account,
      'pass': testPassKey.sign(
        account: account,
        machine: await thisMachineId(),
        plan: Plan.anywhere,
        issuedAt: now,
        endsAt: now.add(const Duration(days: 14)),
      ),
      'renewAt': '2099-01-01T00:00:00.000Z',
    }),
  };
}

/// The environment of a server that runs Anywhere's endpoint: its Wi-Fi
/// listener on a free port, iroh's library as this machine built it,
/// [testPassKey] among the pass keys it checks, and Ruddr's cloud at a
/// port of 127.0.0.1 that nothing listens on.
Future<Map<String, String>> anywhereEnvironment() async {
  final closed = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  final port = closed.port;
  await closed.close();
  return {
    'RUDDR_WIFI_PORT': '0',
    'RUDDR_IROH_LIBRARY': irohLibrary(),
    'RUDDR_PASS_KEYS': jsonEncode({testPassKey.id: testPassKey.publicKey}),
    'RUDDR_CLOUD': 'http://127.0.0.1:$port/',
  };
}

/// What the server's endpoint said of its last bind in [output]: its
/// EndpointId, and where a phone reaches it directly, 127.0.0.1 at its
/// IPv4 socket's port.
({String id, AnywhereAt at}) anywhereSaid(String output) {
  final bound = RegExp(
    r'through Anywhere as ([\w-]+), directly at 0\.0\.0\.0:(\d+)',
  ).allMatches(output).last;
  return (
    id: bound[1]!,
    at: (relays: const [], directs: ['127.0.0.1:${bound[2]}']),
  );
}

/// The line each bind of the server's endpoint says.
const anywhereBound = 'your phones reach this server through Anywhere as';
