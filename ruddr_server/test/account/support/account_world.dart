import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_cloud_client/ruddr_cloud_client.dart' as rc;
import 'package:ruddr_server/src/account/cloud_account.dart';
import 'package:ruddr_server/src/account/machine_id.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/this_machine.dart' show MachineOs;
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../../chats/support/fake_clock.dart';
import '../../hc/support/waits.dart';
import '../../support/scratch_files.dart';
import 'stand_in_cloud.dart';

/// A server's Ruddr account (S418; mechanics only): its data folder and the
/// system's own files, `/etc/machine-id` among them, in scratch folders;
/// Ruddr's cloud a stand-in ([StandInCloud]); and every time on a clock the
/// test moves ([clock]). Its server starts with [serverStarts], again on the
/// same data folder as a restart does, or on a fresh one.
final class AccountWorld {
  AccountWorld._(this.root, this.clock, this.cloud);

  /// A world on a machine whose `/etc/machine-id` holds [machineId], the
  /// clock at 2026-12-10 09:00 UTC; its server not started.
  static Future<AccountWorld> make({required String machineId}) async {
    final root = await newScratch('account-root');
    await writeFiles(root, {'etc/machine-id': '$machineId\n'});
    final clock = FakeClock(DateTime.utc(2026, 12, 10, 9));
    final cloud = await StandInCloud.start(now: clock.now);
    return AccountWorld._(root, clock, cloud);
  }

  /// Where the system's own files are.
  final String root;

  /// The clock the server and the cloud run on.
  final FakeClock clock;

  final StandInCloud cloud;

  /// Every line the server's account logged, in order.
  final said = <String>[];

  /// What the app read of the account, in order, once it watches
  /// ([appWatches]).
  final seen = <RuddrAccount>[];

  /// The server's account, once it started.
  late CloudAccount account;

  /// Its data folder, once it started.
  late String dataFolder;

  /// The file its sign-in is kept in.
  String get file => '$dataFolder/account/${CloudAccount.fileName}';

  /// Starts its server, named [name], on [dataFolder], a fresh one when
  /// none is named, its account reading back what's kept there. Its
  /// account is the endpoints' until the test ends.
  Future<void> serverStarts({
    String? dataFolder,
    String name = 'devbox',
  }) async {
    this.dataFolder = dataFolder ?? await newScratch('account-data');
    account = CloudAccount(
      client: rc.Client(cloud.address),
      folder: '${this.dataFolder}/account',
      machineId: MachineId(os: MachineOs.linux, root: root).read,
      name: name,
      now: clock.now,
      timer: clock.timer,
      log: said.add,
    );
    await account.start();
    RuddrServices.account = account;
    final started = account;
    addTearDown(() async {
      RuddrServices.account = null;
      await started.close();
    });
  }

  /// Follows [watch], the app's watch of the account, into [seen].
  void appWatches(Stream<RuddrAccount> watch) {
    final following = watch.listen(seen.add);
    addTearDown(following.cancel);
  }

  /// Waits until the app's latest read is at [stage], and the server's
  /// file holds where it stands.
  Future<RuddrAccount> appReads(RuddrAccountStage stage) async {
    await until(
      () => seen.isNotEmpty && seen.last.stage == stage,
      what: 'the app to read ${stage.name}',
    );
    await account.written;
    return seen.last;
  }

  /// Waits until the app's latest read is where the server stands now,
  /// and the server's file holds it.
  Future<RuddrAccount> appReadsNow() async {
    final now = (await account.watch().first).toString();
    await until(
      () => seen.isNotEmpty && seen.last.toString() == now,
      what: 'the app to read where the server stands',
    );
    await account.written;
    return seen.last;
  }

  /// Waits until the app's latest read is one [holds] is true of, which
  /// [what] names, and the server's file holds where it stands.
  Future<RuddrAccount> appReadsWhen(
    bool Function(RuddrAccount read) holds, {
    required String what,
  }) async {
    await until(() => seen.isNotEmpty && holds(seen.last), what: what);
    await account.written;
    return seen.last;
  }

  /// Waits until the server waits for its next turn, such as its next
  /// collect.
  Future<void> serverWaits() =>
      until(() => clock.waiting.isNotEmpty, what: 'the server to wait');

  /// Moves the clock to the server's next turn, once it waits for one.
  Future<void> nextWait() async {
    await serverWaits();
    clock.moveTo(clock.waiting.first);
  }

  /// Lets time pass until [to], what each of the server's turns by then
  /// asks the cloud answered before the next, as on a real clock: a span in
  /// which you finish nothing in your browser.
  Future<void> passesUntil(DateTime to) async {
    await serverWaits();
    while (!clock.waiting.first.isAfter(to)) {
      final waits = clock.waiting.length;
      clock.moveTo(clock.waiting.first);
      await until(
        () => clock.waiting.length >= waits,
        what: 'the server to wait again after its turn at ${clock.now()}',
      );
    }
    clock.moveTo(to);
  }

  /// Waits until the server waits for its next turn at [at], such as its
  /// next collect or renewal, as once the one before it is done, and its
  /// file holds where it stands.
  Future<void> serverWaitsFor(DateTime at) async {
    await until(
      () => clock.waiting.contains(at),
      what: 'the server to wait for $at',
    );
    await account.written;
  }

  /// Waits until the server waits for a turn after [after] and before
  /// [before], such as its next renewal once the one under way, its plan
  /// read too, is done; and its file holds where it stands.
  Future<void> serverWaitsBetween(DateTime after, DateTime before) async {
    await until(
      () => clock.waiting.any(
        (at) => at.isAfter(after) && at.isBefore(before),
      ),
      what: 'the server to wait for a turn between $after and $before',
    );
    await account.written;
  }

  /// Signs the server in with [signIn], the app's call, the browser
  /// finishing it for [account] as the cloud gives it [credential], and
  /// waits until the app reads it signed in, and its renewal right after
  /// is done, its plan read and the next due a day on.
  Future<void> signsIn(
    Future<String> Function() signIn, {
    required String credential,
    required rc.UuidValue account,
  }) async {
    await signIn();
    cloud.finish(credential: credential, account: account);
    await nextWait();
    await appReads(RuddrAccountStage.signedIn);
    await serverWaitsFor(clock.now().add(const Duration(days: 1)));
    await appReadsNow();
  }

  /// [path]'s mode, as `ls` shows its permissions.
  static String modeOf(String path) =>
      FileStat.statSync(path).modeString().substring(0, 9);
}

/// A fresh data folder holding the file a server from before S576 kept of
/// a machine signed in to [account] with [credential], its next renewal at
/// [renewAt]: a signed pass where this one keeps what the account holds,
/// which it doesn't read, so any word stands for it.
Future<String> keptBeforePlainAnswers({
  required String credential,
  required rc.UuidValue account,
  required DateTime renewAt,
}) async {
  final folder = await newScratch('account-data');
  await writeFiles(folder, {
    'account/${CloudAccount.fileName}': jsonEncode({
      'credential': credential,
      'account': account.uuid,
      'pass': 'a.signed.pass',
      'renewAt': renewAt.toIso8601String(),
    }),
  });
  return folder;
}

/// A fresh data folder holding the file a server from S576 until S678 kept of
/// a machine signed in to [account] with [credential], its next renewal at
/// [renewAt]: its account's email only in what it [holds], and none of either
/// while it holds nothing.
Future<String> keptBeforeEmailAlone({
  required String credential,
  required rc.UuidValue account,
  required ({String plan, String email, DateTime until})? holds,
  required DateTime renewAt,
}) async {
  final folder = await newScratch('account-data');
  await writeFiles(folder, {
    'account/${CloudAccount.fileName}': jsonEncode({
      'credential': credential,
      'account': account.uuid,
      'holds': switch (holds) {
        (:final plan, :final email, :final until) => {
          'plan': plan,
          'email': email,
          'until': until.toIso8601String(),
        },
        null => null,
      },
      'renewAt': renewAt.toIso8601String(),
    }),
  });
  return folder;
}
