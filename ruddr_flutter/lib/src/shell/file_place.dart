/// The tools whose call names a file by its path, whose line leads with the
/// file's name (chat.md, *A file's line leads with its name*). Artifact's
/// path and Codex's patched files wait for the server to mark them as files.
const fileTools = {'Read', 'Write', 'Edit', 'MultiEdit', 'NotebookEdit'};

/// A file's name, and the folder its line shows after it; none for a file
/// right in the chat's folder.
typedef FilePlace = ({String name, String? folder});

/// The agent's own scratchpad, which a file's line calls `scratchpad`:
/// `/tmp/claude-<uid>/<project>/<session>/scratchpad`.
final _scratchpad = RegExp(r'/tmp/claude-\d+/[^/]+/[^/]+/scratchpad(?=/|$)');

/// The home a folder sits under: `/home/<user>`, `/Users/<user>` or `/root`.
final _home = RegExp(r'(?:/home/[^/]+|/Users/[^/]+|/root)(?=/|$)');

/// Where the file at [path] is, as its line shows it: its name, then its
/// folder from [chatFolder], the chat's; `scratchpad` and what's under it
/// for the agent's scratchpad; `~` and what's under it for the home the
/// chat's folder sits in, since the server keeps its own; or the whole
/// folder. A relative path keeps its folder as written.
FilePlace filePlaceOf(String path, {String? chatFolder}) {
  final slash = path.lastIndexOf('/');
  if (slash < 0) return (name: path, folder: null);
  final name = path.substring(slash + 1);
  final folder = path.substring(0, slash);
  if (!path.startsWith('/')) return (name: name, folder: folder);
  final chat = chatFolder != null && chatFolder.startsWith('/')
      ? chatFolder
      : null;
  if (chat != null) {
    if (_within(folder, chat) case final inChat?) {
      return (name: name, folder: inChat.isEmpty ? null : inChat);
    }
  }
  if (_scratchpad.matchAsPrefix(folder) case final scratchpad?) {
    return (
      name: name,
      folder: 'scratchpad${folder.substring(scratchpad.end)}',
    );
  }
  final home = chat == null ? null : _home.matchAsPrefix(chat)?.group(0);
  if (home != null) {
    if (_within(folder, home) case final inHome?) {
      return (name: name, folder: inHome.isEmpty ? '~' : '~/$inHome');
    }
  }
  return (name: name, folder: folder.isEmpty ? '/' : folder);
}

/// [folder] from [base]: empty when it is [base], null when it is outside.
String? _within(String folder, String base) {
  var root = base;
  while (root.endsWith('/')) {
    root = root.substring(0, root.length - 1);
  }
  if (folder == root) return '';
  return folder.startsWith('$root/') ? folder.substring(root.length + 1) : null;
}
