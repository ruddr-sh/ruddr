/// The command's name, as the roles teach it and the install puts it on
/// PATH (`~/.local/bin/ruddr`).
const cliName = 'ruddr';

const ruddrUsage =
    '''
Usage:
  $cliName agent start <role> [--name <name>] [--worktree <branch>] <<'MD'
      Starts a member of your team in the role, with the task you pipe in,
      and prints its name and chat: `started <name>, chat <id>`. Its name is
      --name, else the role, numbered when taken. With --worktree, it runs
      in that branch's worktree, made if missing.
  $cliName agent start <role> --name <name> --session <id> [--codex] [--stop]
      Brings a session from outside Ruddr in as a member of your team, named
      <name> in <role>: Claude's, or Codex's with --codex. It resumes in its
      own folder with its own model, effort and context, and no first
      message. With --stop, a Claude session that runs is stopped there once
      it's idle, then comes in; a Codex session open elsewhere, as in Codex
      Desktop, is refused: close it there first. It's in once its agent
      loaded the session: a resume that fails is refused with the agent's
      words, and its chat goes. Prints `brought in <name>, chat <id>`; a
      session it brought in already prints `<name> is in already, chat <id>`.
  $cliName agent send <name> <<'MD'
  $cliName agent send <name> --file <message>
      Sends the member the message you pipe in, and prints
      `sent to <name>, chat <id>`. A member names its own coordinator
      `coordinator`, whatever that chat's role or name. Any other chat goes
      by its number, as `chat:5`: it reads the message as from your chat,
      never as the owner's. With --file, it sends the text of that file in
      your folder instead: Codex's rule runs a send with no approval only
      so, never fed by a here-document, a redirect or a pipe.
  $cliName agent deny <name> <approval> <<'MD'
      Denies your member's Allow? with the reason you pipe in, which it
      reads: `denied <name>'s <approval>`. One another answer came to first,
      or that went, prints `<approval> went: <its end>`.
  $cliName agent forward <name> <item> <<'MD'
      Puts your member's Allow?, by its id, or its stop, by the id its line
      gave, in the owner's Needs you, with the note you pipe in, where it
      calls: `forwarded <name>'s <item>`. Allowing is the owner's alone.
  $cliName agent ls
      Lists your team, one line each: name, role, agent, state, then, when
      known, its unit in hand, `unit:S79`, its queue after it,
      `queue:S80,S93`, and its context, `context:182k`, then its message.
  $cliName agent stop <name>
      Stops a member of yours.
  $cliName agent detach <name>
      Makes a member of yours a chat of its own, out of your team, in its
      own folder's project, with its session, history, model and effort:
      `detached <name>, chat <id>`. It goes on as it runs, and its next
      launch is a chat's own; a stopped one resumes as one.
  $cliName agent fresh <name>
      Starts a member of yours fresh: a new session in its chat, its name,
      role, model and effort kept, from its role's instructions alone,
      ended at once if it works. Its earlier session stays, and the owner
      can undo it: `started <name> fresh, chat <id>`.
  $cliName worktree add <branch>
      Makes the branch's worktree beside the repository, and prints its path.
  $cliName unit add <member> [--review <member>] [--after <unit>] [--over <unit>] [--after-land <unit>] [--hold] [--item <item>] [--fix] <<'MD'
      Adds a unit for your member from the brief you pipe in, whose first
      line names it, as `- **S79. Its title**`: in the member's lane, with
      its reviewer, as the team's settings give them, else --review; queued
      after its last, or the unit --after names; built over a unit not
      landed yet with --over, whose patch its review applies first; started
      once another lands with --after-land; held until released with
      --hold; under your state's item --item, which the first unit under
      it makes, titled by its brief, and which stands where its units
      stand; a fix with --fix, else a feature. Its brief is a file in
      Ruddr's folder, units/<chat>/<unit>.md, yours to edit. Prints
      `S79 · queued for <member> · 2nd`.
  $cliName unit move <unit> --after <unit> | --first | --to <member>
      Moves a unit not started yet in its member's queue, or to another
      member's, last: `S79 · <member>'s 1st`.
  $cliName unit drop <unit>
      Drops a unit: it leaves its member's queue. Prints `S79 · dropped`.
  $cliName unit hold <unit>…
  $cliName unit release <unit>… [--flag]
      Holds units where they are: a member that has one in hand keeps its
      work as a patch and takes it out of its tree, and none starts until
      released, which hands it on again. A parked unit, released once the
      owner allows another fix, goes back to its member with its findings;
      with --flag, its repeat is kept as a flag and it passes.
  $cliName unit answer <unit> <<'MD'
      Answers the last question on the unit, to the member that asked.
  $cliName unit land <unit>… [--check <command>] <<'MD'
      Lands passed units as one commit, its message piped in, on your
      project's branch, as the team's settings give it: in a scratch
      worktree with their patches applied, the project's check, then
      --check, under its guard; then the commit, the push, and the
      project's after-land script. Prints `S80 · landing on <branch>` at
      once, and the land runs on: a failure wakes you, and a land that
      passes shows in the units' items.
  $cliName unit show <unit>
      Prints the unit: its status, its member and reviewer, its steps and
      its brief.
  $cliName unit next
      Prints your unit: the one you work on, its findings first, else your
      next, which you start; for a reviewer, the one to review, its
      worktree made at the coordinator's HEAD with its patch applied, and
      its round; then your queue after it. After a compaction, the same
      call brings it back.
  $cliName unit done <unit> --patch <file> <<'MD'
  $cliName unit done <unit> --patch <file> --file <note>
      Hands your unit on with its patch and the note you pipe in, its flags
      too: to its reviewer, or to your coordinator for a light one. The
      patch must apply on the coordinator's HEAD. Prints
      `S79 · to <reviewer>, round 1 · sha256 <sha>`; then end your turn:
      your next comes as a line.
  $cliName unit ask <unit> [--block] <<'MD'
  $cliName unit ask <unit> [--block] --file <question>
      Asks your coordinator the question you pipe in, your default first;
      with --block, one you can't go on without. Its answer comes as a line.
  $cliName unit findings <unit> [--repeats] <<'MD'
  $cliName unit findings <unit> [--repeats] --file <findings>
      Gives the findings you pipe in of a unit you review to its member. From
      a third review on, --repeats says a blocker repeats what an earlier
      round fixed, which parks the unit as the owner's question. As the
      coordinator, you give a passed unit back so, as after a land that
      failed: its next round goes as any round does.
      With --file, done, ask and findings read the text from that file in
      your folder instead: Codex's rule runs them with no approval only so,
      never fed by a here-document, a redirect or a pipe.
  $cliName unit pass <unit>
      Passes a unit you review: it's ready to land.
  $cliName decision open --topic <topic> --waits [--several] <<'MD'
  $cliName decision open --topic <topic> --goes-on-with <option> [--several] <<'MD'
      Opens a decision in your project's topic, lowercase letters, digits
      and -, from the Markdown you pipe in: the question as its `#` line,
      the context, then the options, `## A. <title>` and on, or with
      --several, any of which can be chosen, `## 1. <title>` and on; `{rec}`
      ends the heading of the one you recommend. A line of its own
      `[[<path>:<first>-<last>]]` shows those lines of a file in your
      folder, as it has them as you write it. With --waits it waits for
      the answer, in Needs you; with --goes-on-with you go on with that
      option meanwhile, and it waits under Not blocking. Prints its id and
      state: `<topic>/p<n> · waiting · v1`.
  $cliName decision open --topic <topic> --check [--waits] [--answer Approve] <<'MD'
      Opens a check, something to do or look at, whose one answer is Done:
      the Markdown is its `#` line and its context, with no options. With
      --answer Approve, it asks leave to act instead: its one answer is
      Approve, and you act once it comes. It waits under Not blocking, or
      with --waits in Needs you. Prints `<topic>/c<n> · not blocking`.
  $cliName decision show <id> [--version <n>]
      Prints your project's decision <id>, as shell/p8, back: its state
      and, while it's open, whom it waits on, `on the owner` or, once they
      answered or wrote, `on you` until you reply (`on chat:<n>` for
      another chat's); then the version's Markdown, the latest without
      --version.
  $cliName decision list --open
      Lists your project's open decisions, one line each: id, state and
      question.
  $cliName decision find <text>
      Prints the ids of your project's decisions that hold the text, the
      newest first: in its question, context or options, or in its thread;
      a code, as p8, gives every topic's.
  $cliName decision patch <id> <block> <<'MD'
      Replaces one block of the decision whole with the Markdown you pipe
      in, in a new version: q, its `# ` line; ctx, its context; or an
      option, its heading `## A. <title>` and its text. The next letter or
      number appends an option. Prints `<id> · v<n> · block <block>`.
  $cliName decision capture <id> <png…>
      Copies captures into the decision, each named
      <option>.<state>.<width>.<theme>.png, one of a name it has replacing
      it. Prints how many it added, and across what, or replaced.
  $cliName decision wait <id>
      Puts a decision that goes on without your answer in Needs you: you
      wait for it now.
  $cliName decision settle <id> [<option>…]
      Settles the decision on the answer: one option, any of several, or
      none for a check's Done. It keeps the chosen options' captures and
      deletes the rest; from then on it takes only notes, replies and links.
  $cliName decision withdraw <id> <<'MD'
      Takes back your chat's decision or check <id>, opened by mistake,
      with the reason you pipe in: it leaves Needs you and Not blocking,
      and reads Withdrawn, with the reason, never as the owner's answer.
      Refused once the owner answered it. Prints `<id> · withdrawn`.
  $cliName decision link <id> <sha…>
      Links commits of your project's repository to a settled decision; it
      is built once one of them is on main.
  $cliName decision watch
      Waits for your next notes and answers on your chat's decisions, then
      prints each once, with what it's pinned to, as
      `shell/p8 note n1 on A · “…”` or `shell/p8 answer n2: A`. Those that
      come while no watch waits are typed into your chat instead, once:
      one message of these lines between `<ruddr-watch>` and
      `</ruddr-watch>`. Answer either with `decision reply` or a patch.
  $cliName decision reply <id> <note> <<'MD'
      Answers your note or answer <note>, as n1, in the decision's thread
      with the Markdown you pipe in. Prints the reply's id.
  $cliName decision open --topic <topic> ... [--at <state>] [--on <selector>] [--from <note>] <<'MD'
      Opens a question on your topic's page: pinned to the state its
      address names, as '#d-card', and the element the selector finds;
      --from starts its thread with that note of the page's, as n3.
  $cliName page open <file> --topic <topic>
      Puts the HTML or Markdown file, in your repository, on your chat as
      the topic's page, a Markdown one drawn as the chat draws Markdown,
      and prints `<topic> · page · v1`. Opening a topic's page again, the
      same file, moves it to your chat, with its notes and questions.
  $cliName page publish <topic> [--answers <note…>]
      Ends a round: the page's next version, from the file as it is now,
      resolving the notes it answers, as n3. Prints
      `<topic> · v2 · resolved n3 · opened p9`.
  $cliName page drop <topic>
      Takes your chat's page on <topic>, opened by mistake, off your chat,
      with a line there saying so, and withdraws its open questions; its
      notes and versions stay. Refused while the owner's notes on it or on
      its open questions wait for your answer, or once they answered one
      of those questions. Prints `<topic> · dropped · withdrew p1 p2`.
  $cliName note wait
      Waits for your next notes and writes on your pages, and notes and
      answers on your decisions, then prints each once, as
      `<topic> page note n3 on <element> “<its text>” in <state> · “…”`.
      It is `decision watch`: one watch gives both. Notes sent together
      come at once, a line each, in the order they were written.
  $cliName note reply <note> <<'MD'
      Answers the note <note>, as decisions/n3, in its thread with the
      Markdown you pipe in. Prints the reply's id.
  $cliName note resolve <note>
      Resolves the note <note>, as decisions/n3, with no change, as far as
      you had its words.
  $cliName review open [<PR URL>]
      Opens a review on your chat, a page of it: of the PR at the URL, or
      with none of your branch against your repository's default branch,
      once it has a commit beyond it. Prints `<topic> · review`, as
      `review-picker` or `pr-rocket-sled-7`. The owner's notes on its lines
      come as a page's notes do; answer them with `note reply`.
  $cliName thread open --topic <topic> <<'MD'
      Starts a thread in your chat on <topic>, its first message the
      Markdown you pipe in: the chat shows its line, the owner its message.
      Prints `t4 · <topic>`.
  $cliName thread reply <thread> <<'MD'
      Answers in your chat's thread <thread>, as t4, with the Markdown you
      pipe in, outside the turn the owner's message there started: that
      turn answers there itself. A resolved thread opens again. Prints
      `t4 · replied`.
  $cliName thread resolve <thread>
      Resolves your chat's thread <thread>, as t4. Prints `t4 · resolved`.
  $cliName state set now <<'MD'
      Sets your chat's headline, the first line you pipe in.
  $cliName state set <id> [--title <title>] [--who <name>…] <<'MD'
      Adds a line to your chat's block <id>, lowercase letters, digits and
      -: the first line you pipe in is its new line, the rest its detail. A
      block's first write names its title; --who names the members on it,
      replacing those before, none clearing them. Prints `<id> · v<n>`.
  $cliName state drop <id> '<last line>'
      Drops the block with its last line, under Done until the owner clears
      it. Prints `<id> · dropped`.
  $cliName state item <id> [--feature '<title>' | --fix '<title>'] [--who <name>…] [--waits <decision>] <<'MD'
      For an agent working alone, with no units: adds a line to your item
      <id>, in progress, the first line you pipe in, the rest its detail. A
      new item names its kind and title; --who names the members on it,
      and --waits the decision it waits on, as sync/p3. Prints
      `<id> · v<n>`.
  $cliName state next <id> --feature|--fix '<title>' '<line>'
      Puts item <id> up next, not started yet. Prints `<id> · next`.
  $cliName state done <id> '<last line>'
      Moves your item <id> to done with its last line, under Done until the
      owner clears it. Prints `<id> · done`.
  $cliName state fact <id> '<label>' '<value>'
      Sets a fact of your routine, as `Released` · `0.9.2 on pub.dev`,
      shown at the foot of your state. Prints `<id> · v<n>`.
  $cliName state flag <id> '<title>' '<line>'
      Flags a case the owner would rarely meet, left as it is. Prints
      `<id> · flag`.
  $cliName state show
      Prints your chat's state back, each block's latest line with its
      detail.
  $cliName state reply <id> <question> <<'MD'
      Answers the owner's question <question>, as q1, on block <id> with
      the Markdown you pipe in, under the block. Prints `<id> · q<n>`. Each
      question is typed into your chat once, as `<id> question q1 · “…”`,
      a line of a `<ruddr-watch>` message.
  $cliName savings [--days <n>]
      Prints how often the owner opened where things stand over the last
      <n> days, 7 without --days, today's included, up to 366: the opens
      per day and per chat, the items each read, and the context tokens a
      question to the agent would have had it read again. Read-only, for
      the owner and an agent alike: it needs no RUDDR_TOKEN.
Only an agent the app started can call, but for savings: it carries
RUDDR_TOKEN. The server is RUDDR_SERVER, else http://localhost:8740/.''';
