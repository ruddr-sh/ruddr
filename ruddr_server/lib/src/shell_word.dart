/// [word] as one word of a POSIX shell's command line, in single quotes,
/// each single quote of its own closed, escaped and opened again: a path
/// with a space, as a Mac's `Application Support`, stays one word, as a
/// launch, a land's host or a command pasted from a check passes it.
String shellWord(String word) => "'${word.replaceAll("'", r"'\''")}'";
