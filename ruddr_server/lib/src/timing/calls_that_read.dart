/// The calls and streams that only read your data (S871; `holdWrites`), each
/// by its endpoint's name and its own: any other writes, as one that nobody
/// said here is taken to. As the server starts, each of these waits by itself
/// for the read it answers from, where the others wait for them all (S901;
/// `chatsRead`).
///
/// One of these writes nothing that you or an agent would miss: at most what
/// it found, which the next one finds again, as a project's repository, a
/// review's head, that a device was here or that it showed a call. So
/// `chats.seen` isn't one ([callsThatWaitThemselves]), nor any that marks
/// something read. Nor is `agents.sendFate`: a send that waits is on no record
/// yet, so what became of it is asked behind it.
const callsThatRead = {
  // Who the server is, what it can do, and the times it kept.
  'ruddr.identify', 'ruddr.savings', 'changes.list', 'pairing.watch',
  'pairing.phones',
  // The chats, what was said in them, and what their agents show.
  'chats.watchList', 'chats.watchModels', 'chats.findSaid',
  'chats.listByAgent', 'chat.page', 'chat.model', 'chat.history', 'chat.fill',
  'chat.item', 'chat.message', 'chat.map', 'chat.links',
  'chat.artifactPicture', 'chat.image', 'chat.watch', 'chat.find',
  'pictureBytes.read',
  'pictureBytes.github',
  'drafts.image',
  'drafts.watch',
  'calls.read',
  'calls.watch', 'threads.page', 'threads.watch', 'state.show', 'state.block',
  'state.watch', 'terminals.watch', 'terminals.watchProject', 'terminals.view',
  // The agents, and what they can run.
  'agents.descriptors', 'agents.models', 'agents.watchFound',
  'agents.watchShortcuts', 'agents.watchShortcutsFor',
  'agents.sizedTerminal', 'agents.watchPauseAll', 'team.found', 'team.list',
  'roles.list', 'roles.teams', 'roles.watch', 'routines.list',
  'routines.watch', 'routines.watchWith', 'rows.list',
  // The units.
  'units.show', 'units.report', 'units.listTries', 'wakes.list',
  // Your decisions and pages.
  'decisions.show', 'decisions.listOpen', 'decisions.find',
  'decisions.search', 'decisions.capture', 'decisions.watch', 'decisions.get',
  'pages.listNotes',
  'pages.kit',
  'pages.image',
  'pages.file',
  'pages.filePart',
  'pages.picture',
  'pages.block', 'pages.watch', 'pages.get',
  // The projects, their files and notes.
  'projects.list', 'projects.gitHubWords',
  'projects.homeFolders', 'projects.openPulls', 'projects.folders',
  'projects.folderHere', 'projects.complete', 'projects.watch',
  'projects.watchArtifacts', 'projects.watchNumbers', 'notes.list',
  'notes.image', 'files.worktrees', 'files.tree', 'files.machineFolder',
  'files.file', 'files.code', 'files.places', 'files.blame', 'files.hover',
  'files.definition',
  'files.usages', 'files.implementations', 'files.named', 'files.findByName',
  'files.findWords', 'files.findByNameInReview', 'files.findWordsInReview',
  'files.writer', 'files.page', 'files.pageFile', 'files.pageFilePart',
  'files.linked', 'files.watchFilesTree', 'files.watchFile', 'files.notes',
  // GitHub, and the reviews.
  'issues.postSheet', 'issues.find', 'issues.watch', 'issues.watchOpen',
  'pullRequests.watch', 'pullRequests.collaborators', 'pullRequests.people',
  'unposted.watch',
  'reviews.tests', 'reviews.commitDiff', 'reviews.definition',
  'reviews.usages', 'reviews.implementations', 'reviews.places',
  'reviews.symbolsNamed', 'reviews.hover', 'reviews.changes',
  'reviews.changeCommits', 'reviews.commitChanges', 'reviews.lines',
  'reviews.texts', 'reviews.linked', 'reviews.picture', 'reviews.code',
  'reviews.blame', 'reviews.postSheet', 'reviews.work', 'reviews.get',
  'reviews.watchCheck', 'reviews.checkLines', 'reviews.checkFind',
  'reviews.checkFiles',
  'star.watch',
  // This computer and your account.
  'machine.watch', 'machine.watchDisk', 'account.watch', 'account.price',
  // What this computer's own app says of its hold and its sleeps (S892), which
  // no file or row keeps: said late, it's past.
  'machine.awakeHeld', 'machine.goesToSleep', 'machine.wokeUp',
  // What a device counted of its frames (S965), which its app drops when it
  // can't be told.
  'devices.scrolled',
};

/// The endpoints whose calls look in nothing that the server's start reads
/// (S901; `chatsRead`): each asks the database, a file or ruddr.sh itself, so
/// what you do there waits for no chat, as a phone that pairs.
const endpointsWithNoChats = {
  'account',
  'pairing',
  'devices',
  'pictures',
  'feedback',
  'reportedAnswers',
};

/// The calls that write and wait by themselves, once they did what can't wait
/// (S840): `chats.seen` says which chat a device shows, whose reads go first as
/// the server starts, however long the update that put it in takes to be done,
/// and marks it seen after (ChatList.seen).
const callsThatWaitThemselves = {'chats.seen'};
