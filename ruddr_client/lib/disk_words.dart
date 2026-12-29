/// The words of your PC's disk that takes no writes, is full, or soon is
/// (S749; loading.md, *A disk that takes no writes*): the one reading the
/// app's foot and boxes show, the server refuses a call with, and your
/// phone's call says. They take plain values, the server's generated enum
/// mapped onto [DiskTroubleKind]. Apart from the client's main library, as
/// it holds no protocol.
library;

/// What's wrong with your PC's disk: it has 10 GB left at most, it's full,
/// or it takes no writes for any other reason.
enum DiskTroubleKind { low, full, refuses }

/// Why your PC's disk kept nothing, as a call refused for it says, after
/// the app's "Not sent · "; [full] or not.
String diskRefusal({required bool full}) =>
    full ? 'your PC\'s disk is full' : 'your PC\'s disk takes no writes';

/// What's wrong, as the foot and your phone's call lead with it: "Your PC's
/// disk is full", or for [DiskTroubleKind.low], "C: has 9 GB left", by the
/// [drive] and what it has [left], in bytes.
String diskHeading(DiskTroubleKind kind, {String? drive, int? left}) =>
    switch (kind) {
      DiskTroubleKind.low =>
        '${drive ?? 'Your PC\'s disk'} has ${gigabytesOf(left ?? 0)} GB left',
      DiskTroubleKind.full => 'Your PC\'s disk is full',
      DiskTroubleKind.refuses => 'Your PC\'s disk takes no writes',
    };

/// What it means for you, as your phone's call says it under
/// [diskHeading]; [growsHere] when WSL's disk grows on the drive that's low.
String diskMeaning(DiskTroubleKind kind, {bool growsHere = false}) =>
    switch (kind) {
      DiskTroubleKind.low when growsHere =>
        'WSL\'s disk grows on it, and your agents stop once it\'s full.',
      DiskTroubleKind.low => 'Your agents stop once it\'s full.',
      DiskTroubleKind.full =>
        'Your agents stop where they are. Nothing you send is kept until it '
            'has room.',
      DiskTroubleKind.refuses =>
        'Your agents stop where they are. Nothing you send is kept until '
            'it\'s back.',
    };

/// What stands in the chat of an agent that stopped while your PC's disk
/// kept nothing, where its last words can't be known: its own record brings
/// them once it can. [full] or not.
String diskStopped({required bool full}) => full
    ? 'Stopped as your PC\'s disk was full'
    : 'Stopped as your PC\'s disk took no writes';

/// [bytes] in whole gigabytes, the nearest, as the machine's bar counts them.
int gigabytesOf(int bytes) => (bytes / (1 << 30)).round();
