/// How long what the server starts may take, by what it does (S902), so that
/// one that never answers holds nobody for ever: past it, it's ended with all
/// it started, and what waited goes on as when it can't run (TookTooLong).
/// git's own are its runner's (GitRuns).
library;

/// What answers from this computer alone, and whatever says no other: a disk's
/// figures, a process's, a path's name, your login as `gh` keeps it. It takes
/// milliseconds, and seconds on a computer short of memory: past this, a disk
/// or a driver doesn't answer.
const answersWithin = Duration(seconds: 30);

/// Windows' own programs, asked through WSL: its PowerShell takes seconds to
/// start, and tens of them while Windows itself comes up.
const windowsAnswersWithin = Duration(minutes: 1);

/// A chat's store read whole by its agent's own program, which grows with the
/// chat: seconds for one of thousands of turns.
const readsWholeWithin = Duration(minutes: 2);

/// A land's runner, up to its first line: systemd makes it a scope first, once
/// what it has in hand is done.
const landStartsWithin = Duration(minutes: 2);

/// A project's own tools, as they make a patch's migration or generated code
/// again: they compile first, beside whatever else the computer builds.
const makesWithin = Duration(minutes: 15);

/// What the server does each hour, at the lowest priority: a part of a backup,
/// or of the disk's walk. The next is due by then.
const hourlyWithin = Duration(hours: 1);
