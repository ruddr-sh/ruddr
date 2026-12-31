# Changelog

## 1.1.0
<!-- at 37a58185 -->
<!-- released 2026-12-31T12:33:01Z -->

- feat: Opens on your phone with your chats as you last saw them, with a signal or none, and sends what you wrote offline once it's back. <!-- tells 20261227194938-A619.md#1, 20261224194131-A515.md#1, 20261224231415-A517.md -->
- feat: Works on tablets, on phones that unfold, and with a keyboard. <!-- tells 20261228170451-A655.md, 20261228203442-A660.md#1 -->
- feat: Brings a project's pull requests and issues to your phone, each with its review, its comments and your reply. <!-- tells 20261224100028-A473.md#1, 20261224012635-A472.md -->
- feat: Lets you type in a Markdown page right where you read it, and carries what you change to your other devices. <!-- tells 20261229175340-A758.md, 20261229191823-A762.md, 20261229192625-A769.md, 20261229203951-A772.md -->
- feat: Finds what was said in a chat, or in any of them. <!-- tells 20261225102438-A550.md#1, 20261228052900-A630.md -->
- feat: Opens a subagent's run beside its chat, as a thread you read. <!-- tells 20261229185923-A766.md#1 -->

## 1.1.0-50
<!-- at f501a5a7 -->

- fix: What you send goes in once, even when the connection drops as you send it. <!-- 20261224201526-A509.md -->
- feat: What you answer or note with no connection still goes when you've closed Ruddr meanwhile. <!-- 20261224231415-A517.md -->
- fix: A chat you hand to another agent keeps its lines in order as it moves. <!-- 20261224231550-A525.md -->
- fix: A message that waits for its agent says so under it, with Cancel, however many waited before it. <!-- 20261224231550-A525.md -->
- fix: A chat whose move to another agent fails stays with the one it had <!-- 20261224234027-S738.md -->
- perf: An open chat stays light while its agent works. <!-- 20261225002710-A524.md -->
- fix: A chat you bring in no longer calls you for what it said before. <!-- 20261225065859-S737.md -->
- feat: On the phone, hold a line of code and drag to take several for a note. <!-- on phone --> <!-- 20261225073042-A530.md -->
- fix: On a slow disk, your agents no longer get the same message twice. <!-- 20261225073505-S750.md -->
- feat: Back always takes you where you came from, and an answer on to what waits next there. <!-- on phone --> <!-- 20261225074015-A521.md -->
- fix: Opens a link you tap in a decision over it, in place of under it. <!-- on phone --> <!-- 20261225074015-A521.md -->
- fix: Goes back from a file of a review to its list, in place of leaving the review. <!-- on phone --> <!-- 20261225074015-A521.md -->
- feat: A file your agent names in an answer opens in Code, at its line. <!-- 20261225080020-A529.md -->
- feat: Drop a picture or a file on a chat, and it goes in the message box. <!-- on desktop --> <!-- 20261225081028-A541.md -->
- fix: A press on the end of a file's chip in a message box puts the cursor after it, also when it stood there already. <!-- 20261225081028-A541.md -->
- fix: Ruddr's first start no longer stops at Setting up when its server is slow to answer. <!-- 20261225083252-A537.md -->
- fix: Ruddr put in again on the same PC opens on your chats with one click. <!-- 20261225083252-A537.md -->
- fix: On Linux, Ruddr starts without a keyring too. <!-- on linux --> <!-- 20261225083252-A537.md -->
- feat: A page, a review, a site or a routine you open from the chat goes back to the chat, and its back arrow says where it goes. <!-- 20261225085620-A522.md -->
- fix: Goes back to Files from a commit you opened there, in place of Code's Work. <!-- on desktop --> <!-- 20261225085620-A522.md -->
- fix: Goes back to the pull requests at once as you press Escape on one's review, never docking it beside them first. <!-- on desktop --> <!-- 20261225085620-A522.md -->
- feat: A message you send while an agent waits on your Allow? goes in once you've answered. <!-- 20261225090049-S755.md -->
- fix: A message that went in no longer says Not sent, so Send again doesn't send it twice. <!-- 20261225090049-S755.md -->
- fix: On Linux, Ruddr opens at once while your keyring asks for its password. <!-- on linux --> <!-- 20261225090748-A542.md -->
- fix: An agent you paused while it waited on your Allow? asks again when it resumes <!-- 20261225091445-S744.md -->
- feat: Ruddr says at once when your PC's disk is full or takes no writes, gives you back what you sent, and still shows what your agents say <!-- 20261225091926-A536.md -->
- fix: What you've begun writing, in a note, a thread or a new chat, stays when you quit Ruddr, its pictures too, and follows you to your other devices. <!-- 20261225095641-A533.md -->
- fix: Pause all holds a member started fresh meanwhile, and never stays at pausing for a chat you archive. <!-- 20261225100004-S751.md -->
- fix: After your PC restarts, Pause all's sheet counts every agent it brought back. <!-- 20261225100957-S761.md -->
- fix: What you're writing keeps the keys as you make the window narrow, in place of the chat's box. <!-- 20261225101803-A543.md -->
- fix: On Windows, opening Ruddr while it's running brings its window forward, in place of a second one. <!-- on windows --> <!-- 20261225102224-A535.md -->
- fix: The chats' list keeps its place over a quit and a narrow window, and a row you click never moves. <!-- 20261225102242-L641.md -->
- feat: Find what was said in a chat: Ctrl+F on your computer, or Find in this chat in its menu <!-- 20261225102438-A550.md -->
- feat: Ctrl+K finds a chat by its name, from anywhere. <!-- on desktop --> <!-- 20261225102438-A550.md -->
- fix: A thread's line stands under its message at once on your other device too, and on a message far up <!-- 20261225103639-A544.md -->
- fix: A file you name in a comment on GitHub is written by its path in the project, never by where it is on your computer. <!-- 20261225103849-L645.md -->
- fix: A chat you mention in a comment on GitHub is written by its name alone, with no @ that calls someone there. <!-- 20261225103849-L645.md -->
- fix: Letting go of a chat's scrollbar lands where it said, at once. <!-- 20261225104404-A545.md -->
- fix: Ruddr takes what you type as soon as its window is back after Win+D. <!-- on windows --> <!-- 20261225104532-A552.md -->
- fix: Minimize, Maximize and a drag of Ruddr's window leave the cursor where you were writing. <!-- on desktop --> <!-- 20261225104532-A552.md -->
- fix: You can pick another agent while a chat is still on its way to one. <!-- 20261225110454-S746.md -->
- feat: Lands two units that both change what a generator writes, such as Serverpod's code, with no round for it: their sources merge, and the generator writes its files again. <!-- 20261225111738-S759.md -->
- feat: Find a chat by its name, its project or its number, with the magnifier over your chats. <!-- on desktop --> <!-- 20261225112509-L646.md -->
- feat: Close Ruddr's window and it still calls you: it waits by the clock, with Quit in its menu. <!-- on windows --> <!-- 20261225112513-A546.md -->
- feat: Close Ruddr's window and it still calls you, on a desktop that shows icons in its bar: its icon waits there, with Quit in its menu. <!-- on linux --> <!-- 20261225112513-A546.md -->
- feat: Before you post on GitHub, Ruddr says when your words name a folder on your computer. <!-- 20261225112721-L649.md -->
- fix: Uninstalled from Windows, Ruddr stops running, its agents with it, and keeps your data for the next time. <!-- on windows --> <!-- 20261225142453-A554.md -->
- fix: Uninstalled from Linux, Ruddr stops running, its agents with it, and keeps your data for the next time. <!-- on linux --> <!-- 20261225142453-A554.md -->
- fix: Put in again on Linux, or opened after its server was taken out alone, Ruddr sets its server up, in place of waiting for it. <!-- on linux --> <!-- 20261225142453-A554.md -->
- fix: Put in again on a Mac after a restart, Ruddr still holds the agents it held as it was uninstalled. <!-- on macOS --> <!-- 20261225142453-A554.md -->
- fix: Cancel under a message on its way is never covered by what you've staged. <!-- 20261225142810-A555.md -->
- fix: On a slow disk, an agent that starts afresh no longer stands stopped with nothing to do. <!-- 20261225144040-S763.md -->
- fix: An agent that a restart cut short still goes on by itself after you pause all agents a second time. <!-- 20261225144040-S763.md -->
- perf: A thread open beside its chat stays light while its agent works. <!-- 20261225144137-A547.md -->
- fix: Attach an image opens on your pictures, then where you last took one from. <!-- on desktop --> <!-- 20261225145602-L643.md -->
- fix: An agent that waits for its limit says the minute it resumes at. <!-- 20261225150508-L619.md -->
- fix: Fixes a chat that didn't draw past a message whose Markdown couldn't be read: the message shows as written. <!-- 20261225154724-S758.md -->
- feat: Find marks what it found in your chats' rows. <!-- 20261225160245-L651.md -->
- fix: On Windows, a field in a web page open in Ruddr keeps your cursor as you come back to the window. <!-- on windows --> <!-- 20261225163308-A562.md -->
- fix: An agent at work keeps its minute to stop, even as Ruddr's server restarts. <!-- 20261225165948-S768.md -->
- fix: An agent started fresh that stops before its first message starts again, and one that can't come back says why. <!-- 20261225170326-S770.md -->
- fix: Undo after two fresh starts in a row brings your conversation back. <!-- 20261225170326-S770.md -->
- fix: A message that waits for its agent is Not sent if the agent ends first, never gone. <!-- 20261225170558-S766.md -->
- fix: Two quick Backs no longer leave the app from a chat you opened from another. <!-- on phone --> <!-- 20261225170641-A563.md -->
- fix: A button's tip shows as you point at it, and no longer by itself as something opens under the mouse. <!-- on desktop --> <!-- 20261225171220-L653.md -->
- fix: Whatever you write on a phone, its box stays whole over the keyboard, on its side too. <!-- on phone --> <!-- 20261225171520-L647.md -->
- feat: A swipe from the edge goes back on an iPhone, under your finger. <!-- on phone --> <!-- 20261225172138-A560.md -->
- fix: Pause all counts the agents it will stop, and no other. <!-- 20261225172832-A561.md -->
- fix: Away from home, your phone reaches your computer again within seconds as Ruddr's relays change. <!-- on phone --> <!-- 20261225172912-A564.md -->
- fix: A terminal or a message box takes what you type again as soon as a note or a menu over it closes. <!-- 20261225183052-A565.md -->
- fix: Lets a chat with Codex, Grok or Antigravity rest after a command you send it, whatever the command shows. <!-- 20261225184455-S752.md -->
- fix: Keeps a command you send, such as `/context`, in the chat as your message once its agent took it. <!-- 20261225184455-S752.md -->
- fix: Says Not sent for a command Codex or Antigravity doesn't know, which no longer joins your next message. <!-- 20261225184455-S752.md -->
- fix: Sends Codex a message that ends in a skill or a file, such as `$review`, which stayed unsent in its box. <!-- 20261225184455-S752.md -->
- fix: An agent comes back too when hc was stopped by hand and started again. <!-- 20261225184643-S772.md -->
- fix: A decision's line in its chat says which decision it is. <!-- 20261225185303-L654.md -->
- fix: Away from home, your phone reaches your computer again within seconds of being back online. <!-- on phone --> <!-- 20261225205325-A566.md -->
- fix: Tries your computer the moment you open Ruddr again, with no countdown to wait out. <!-- on phone --> <!-- 20261225205325-A566.md -->
- feat: A skill or a file you pick in a decision's box, or any other, reaches the agent as if you'd picked it in its chat. <!-- 20261225205606-A551.md -->
- feat: A coordinator can keep its members on one of your subscriptions, and each card says so. <!-- 20261225205654-S777.md -->
- fix: An answer you send as the connection comes back never says it arrived before it did. <!-- 20261225210037-A568.md -->
- fix: What you're reading in a decision stays in its place as its agent changes it. <!-- 20261225210256-A567.md -->
- fix: Roles and teams shows a role's file as an agent changes it, and never writes over it unseen. <!-- 20261225211322-A569.md -->
- fix: New team says when a member's role has no file any more, and starts once it has another. <!-- 20261225211322-A569.md -->
- fix: A role or a team that can't take a name says why, under its field. <!-- 20261225211322-A569.md -->
- fix: Escape leaves Roles and teams for the chat or the new chat you had open. <!-- on desktop --> <!-- 20261225211322-A569.md -->
- fix: On the phone, a sheet you have open stays as your computer goes out of reach. <!-- on phone --> <!-- 20261225212217-A570.md -->
- fix: What only your computer can do, as Pause all, Reset now or removing a subscription, says when it can't be reached, where it did nothing. <!-- 20261225212217-A570.md -->
- fix: Pairing a phone takes your computer's address without its port, and says plainly why a code is refused. <!-- on phone --> <!-- 20261225212259-A571.md -->
- fix: Pulling Pause all again while your agents come back stops every one of them. <!-- 20261225213215-S776.md -->
- fix: What you send Codex after `/status` or `/goal` reaches it, and is never taken by a panel. <!-- 20261225214300-S775.md -->
- fix: Holds what you send while a panel such as `/config` stands open in Claude's, Codex's or Antigravity's terminal, until you close it. <!-- 20261225214300-S775.md -->
- fix: Offers in the `/` list what Codex 0.180 runs in a chat, without what opens a menu in its terminal. <!-- 20261225214300-S775.md -->
- fix: An agent that goes on past a limit no longer stands as stopped by it. <!-- 20261225215250-S778.md -->
- fix: A thread's line in a chat takes its new width at once as you resize the window or a panel. <!-- 20261225221437-L655.md -->
- fix: Notifications on your Android phone say what they're about, even when it can't reach your PC. <!-- on phone --> <!-- 20261225230244-A576.md -->
- fix: Pause all's question no longer closes by itself while your agents come back. <!-- 20261226015008-A572.md -->
- feat: A long team shows eight faces in its chat's header, then how many are at work <!-- 20261226015234-A574.md -->
- fix: An agent at rest stays at rest: what's new for it comes with your next message <!-- 20261226024018-S782.md -->
- fix: What you send shows whole, however long the note was that you wrote <!-- 20261226031215-A579.md -->
- fix: On your phone, picking an agent, a skill or a file as you write a note, or tapping Copy, no longer closes the page's sheet. <!-- on phone --> <!-- 20261226041836-A577.md -->
- fix: Resume all and a restart of your PC start only the agents that had work under way <!-- 20261226043958-S783.md -->
- fix: A Codex chat left for a week shows its whole history again. <!-- 20261226044659-S780.md -->
- fix: Turning your phone near a chat's start keeps the line you were reading. <!-- on phone --> <!-- 20261226052139-L657.md -->
- fix: Adding a Claude subscription says whether it was added, however slow Claude is. <!-- 20261226053201-S779.md -->
- fix: Says in a chat pinned to a subscription you remove that the chat runs on Main from its next launch. <!-- 20261226053201-S779.md -->
- fix: The code you're reading in a review stays in its place as a thread above it changes. <!-- 20261226053559-A575.md -->
- fix: Gives an Antigravity agent paused in its turn up to a minute to finish the message it writes, and has it go on by itself once it resumes. <!-- 20261226055831-S732.md -->
- fix: Shows the command an Antigravity agent left running, in its chat. <!-- 20261226055831-S732.md -->
- feat: Shows a Codex chat's goal on its box's head, with where it stands and its Pause, Resume and Clear, and each of its steps in the thread. <!-- 20261226060522-S534.md -->
- feat: Sets a goal for Codex from the box's ◎, on an account whose Codex keeps goals. <!-- 20261226060522-S534.md -->
- fix: Answers what Codex asks of its goal as Ruddr resumes it or sets another over it, so your message goes in and the goal stays as it stood. <!-- 20261226060522-S534.md -->
- fix: Puts a Codex goal back going when Ruddr resumes its chat after a usage limit, or moves it to another account. <!-- 20261226060522-S534.md -->
- fix: Machine's Disk bar is filled as far as its figure says. <!-- 20261226060819-L656.md -->
- fix: Anywhere starts at once, even when Ruddr restarts meanwhile. <!-- 20261226064532-S784.md -->
- fix: Keeps what you picked in a decision in sight as the window narrows and widens, and as you send a note from its question's page. <!-- 20261226072455-A553.md -->
- fix: Compacts an agent that rested through a pause or a restart when you press Compact now. <!-- 20261226075519-S785.md -->
- fix: An agent you never used here shows the model and effort it starts on. <!-- 20261226221229-S743.md -->
- fix: Once Ruddr has looked at a subscription, its row says so <!-- 20261226222042-L660.md -->
- fix: Takes a long goal you set in Codex as its goal. <!-- 20261226223018-S786.md -->
- fix: Runs a skill or a goal of several lines, or with long words, as that command on each agent, where Claude, Codex and Antigravity took it as a message. <!-- 20261226223018-S786.md -->
- perf: Takes about half the room for each backup, and less on disk, by keeping once a file that several pages or versions use. <!-- 20261226223026-S788.md -->
- fix: A goal your agent works on goes on as you resume it, on Claude and Grok too. <!-- 20261226223219-S787.md -->
- feat: An agent's work says which of its commits aren't on GitHub yet <!-- 20261226224854-S793.md -->
- fix: A note on a file goes to the agent that last wrote that file. <!-- 20261226225245-S792.md -->
- fix: A screen reader reads Home again after you go back from a chat. <!-- 20261226225819-A583.md -->
- feat: Shows a unit that ends in a report, handed in with `ruddr unit done --report`, as done, its report a click away. <!-- 20261226231524-S794.md -->
- feat: Prints each step's note whole in a unit with `ruddr unit show --notes`. <!-- 20261226231524-S794.md -->
- fix: A photo from an iPhone goes as a photo, whatever its size. <!-- 20261226231549-A584.md -->
- fix: On an iPhone, a long press on a page pins a note to it. <!-- on phone --> <!-- 20261226233628-A582.md -->
- feat: On the phone, words you select on a page take a note that quotes them. On an iPhone, a double tap selects a word. <!-- on phone --> <!-- 20261226233628-A582.md -->
- fix: Back from what a notification opened goes to its chat's coordinator, however Ruddr was started. <!-- 20261226234040-A586.md -->
- fix: Closes a sheet left open as you open a notification, so it no longer stands over Home as you go back. <!-- 20261226234040-A586.md -->
- perf: A picture you send crosses your phone's connection once. <!-- 20261226235341-A585.md -->
- fix: A note's words are saved when its picture is refused. <!-- 20261226235341-A585.md -->
- fix: Runs a command or a skill you send with a picture, which went to Claude as a message. <!-- 20261227000407-S790.md -->
- fix: A picture with no words can be staged <!-- 20261227000537-L664.md -->
- fix: Back closes Find on the phone, with words in it too <!-- 20261227001050-L667.md -->
- fix: The phone's time and battery can be read over every screen <!-- 20261227001333-A590.md -->
- fix: On the phone, a tap on the thread puts the keyboard away <!-- on phone --> <!-- 20261227001636-A591.md -->
- feat: On Android, a swipe back shows where it goes before you let go. <!-- on phone --> <!-- 20261227002755-A587.md -->
- fix: A message that couldn't be sent is still there after the app was closed. <!-- 20261227002828-A592.md -->
- fix: Runs a command you send first to a chat you moved to another agent, once that agent has the note of what was said before. <!-- 20261227003245-S791.md -->
- fix: Scan the code says when it can't use the camera, and takes you where you allow it. <!-- on phone --> <!-- 20261227004656-A594.md -->
- fix: On the phone, the menu over the words you hold stays on the screen. <!-- on phone --> <!-- 20261227004843-A593.md -->
- feat: Ruddr says when its notifications are off, and opens where you turn them on <!-- 20261227005836-A599.md -->
- fix: With no answer from your PC, Ruddr says so within seconds, not most of a minute. <!-- 20261227010938-A597.md -->
- fix: Opened again after a while, Ruddr no longer says that it can't reach your PC while it can. <!-- on phone --> <!-- 20261227010938-A597.md -->
- fix: A screen reader hears what each of the phone's rows and fields is <!-- 20261227012240-A595.md -->
- fix: A binary file in a review says so, and one renamed with no line changed says that. <!-- 20261227014504-L662.md -->
- feat: An agent that draws a page of a screen you have draws it from the screen itself. <!-- 20261227014850-L663.md -->
- fix: A picture you stage with no connection isn't lost, and a draft you cleared on one device stays cleared <!-- 20261227015124-A589.md -->
- fix: With no network, the phone says it can't reach your PC, and no longer asks you to scan again. <!-- on phone --> <!-- 20261227015420-L673.md -->
- fix: A message with a very long word no longer stops the app <!-- 20261227015556-L675.md -->
- fix: At the largest text, a phone screen's head keeps its words and buttons apart. <!-- on phone --> <!-- 20261227015614-A596.md -->
- feat: On the phone, a message box begins your sentences with a capital. <!-- on phone --> <!-- 20261227015913-L671.md -->
- fix: An address on your PC, as http://localhost:3000, is a link in a message <!-- 20261227020251-L672.md -->
- fix: Find that finds nothing says so, and a note about a new chat names it. <!-- 20261227021429-L670.md -->
- fix: After you reset a week early, Providers' pace counts from then. <!-- 20261227024913-S799.md -->
- feat: A picture you open can be brought closer, with a pinch or a double tap. <!-- 20261227031439-A598.md -->
- fix: On the phone, a written page's words follow your text size. <!-- on phone --> <!-- 20261227031723-L674.md -->
- fix: Feedback's box offers nobody to name, as it goes to no agent <!-- 20261227041158-L668.md -->
- fix: A note sent as your disk fills no longer comes back as a draft. <!-- 20261227041749-S802.md -->
- fix: Bringing back a backup brings your other subscriptions' sign-ins too. <!-- 20261227041749-S802.md -->
- perf: The phone's first chat comes at once, however much your agents write meanwhile <!-- 20261227042325-S803.md -->
- fix: A message to an agent that ends says so at once <!-- 20261227042552-S798.md -->
- fix: A screen reader hears what each of the desktop's rows and fields is. <!-- 20261227042707-A606.md -->
- perf: On the phone, a review no longer lags as you draw a thread over it. <!-- 20261227043744-A600.md -->
- fix: A command you sent an agent is in what the next one reads, and takes a thread, as any message <!-- 20261227050546-S805.md -->
- fix: A message sent as the connection drops no longer comes back into its box after a restart <!-- 20261227051650-A607.md -->
- fix: A notification goes once you've answered, though Ruddr started again meanwhile, and an Allow? no longer shows twice on Android <!-- 20261227052220-A605.md -->
- fix: History says Binary for a file with no lines to show <!-- 20261227052403-L679.md -->
- fix: Anywhere still starts when your phone loses your computer meanwhile, as soon as the two connect again. <!-- 20261227091218-A609.md -->
- fix: A night GitHub doesn't run is said once, as that, and a red one names the lands that matter <!-- 20261227092201-S807.md -->
- fix: A picture you drag from a browser no longer leaves a copy on your computer. <!-- on desktop --> <!-- 20261227092742-L681.md -->
- fix: Send again no longer empties the box of what you're writing <!-- 20261227093331-A612.md -->
- fix: A message or a draft that is a picture alone says so in the list. <!-- 20261227093909-L682.md -->
- perf: A review of hundreds of files opens faster <!-- 20261227094119-A601.md -->
- fix: A long list comes back to the row you left it on, however far down. <!-- 20261227094119-A601.md -->
- fix: Editing a note on two devices, or while its photo goes up, loses nothing <!-- 20261227094246-A608.md -->
- fix: What you type on an issue with no connection reaches your other devices once it's back <!-- 20261227094246-A608.md -->
- feat: A line of finished units can land as one pull request, each a commit of its own <!-- 20261227094512-S806.md -->
- fix: Handing in a unit no longer leaves a file of its patch in your project's folder <!-- 20261227095109-S812.md -->
- perf: An agent's shots of a page it draws come in a second, several in one call. <!-- 20261227095437-S810.md -->
- fix: An agent's shot of a page no longer shows its drawing part way down while the page scrolls itself to its section. <!-- 20261227095437-S810.md -->
- perf: A review goes to its next file faster <!-- 20261227100023-A604.md -->
- perf: Your projects, roles, models and chats open at once, however much your agents do meanwhile <!-- 20261227100415-S808.md -->
- fix: On Android, the cursor's handle no longer stands over a sheet <!-- 20261227100424-L678.md -->
- fix: A note on lines you drag up over holds the line you began on <!-- 20261227101018-L683.md -->
- fix: On the phone, a commit in History reads with no dots left at its lines' ends <!-- 20261227101531-L685.md -->
- fix: What you add to a review's summary while it's being posted stays in the box <!-- 20261227140744-A613.md -->
- fix: Your terminal has the keys back when you close Find with Escape <!-- on desktop --> <!-- 20261227141036-L687.md -->
- feat: An update that can't start puts the version before it back, with your data <!-- 20261227142909-S814.md -->
- fix: Fixes `restore.sh` and the hourly backup failing with "Cannot allocate memory" on Windows' disk when WSL is short of large stretches of memory. <!-- 20261227143128-S817.md -->
- fix: Ruddr opens at once on the phone, and looks for your PC behind its window. <!-- on phone --> <!-- 20261227144034-A614.md -->
- fix: A notification that starts Ruddr opens straight on what it is about, with no Home before it. <!-- on phone --> <!-- 20261227144034-A614.md -->
- fix: After a restart of your PC, the window opens at once, not once WSL has been looked for. <!-- on windows --> <!-- 20261227144034-A614.md -->
- perf: Away from your Wi-Fi and with no tailnet, Ruddr finds your PC through Anywhere over a second sooner. <!-- on phone --> <!-- 20261227145057-A615.md -->
- perf: Reads only the chats that changed, instead of every chat, when your phone or another device comes back after your server restarted, as an update restarts it. <!-- 20261227145521-S819.md -->
- fix: Holds what other agents send an agent that waits for its usage limit until it goes on, instead of losing a refused turn to each message. <!-- 20261227151309-S818.md -->
- feat: Says on `ruddr agent send` when the message waits, for a usage limit and until when, or for a resume. <!-- 20261227151309-S818.md -->
- fix: A note on lines of a file stays on those lines, whatever its agent writes meanwhile <!-- 20261227152055-A617.md -->
- fix: A usage limit that still holds an agent is said once in its chat, whatever comes to the agent meanwhile <!-- 20261227152514-L689.md -->
- fix: A note with a picture that you post as an issue keeps its picture, and links the issue <!-- 20261227153906-A618.md -->
- fix: A chat's terminal has the keys again as you come back to Chats from Projects <!-- on desktop --> <!-- 20261227190449-L690.md -->
- fix: A second comment on an issue joins the one that waits for Post, and nothing takes the place of what you wrote <!-- 20261227192930-A620.md -->
- perf: What you do is kept at once, however many agents are at work <!-- 20261227193404-S811.md -->
- perf: Unlock your phone away from home, and Ruddr reaches your PC again in under a second, where it took four or five. <!-- on phone --> <!-- 20261227193730-A616.md -->
- perf: Ruddr opens with your list sooner on the phone, as it reaches your PC in fewer trips. <!-- on phone --> <!-- 20261227193730-A616.md -->
- perf: Your chats are up to date sooner when your phone or another device comes back: Ruddr no longer rebuilds the ones that didn't change. <!-- 20261227194431-S820.md -->
- feat: Ruddr opens on your phone with your chats as you last saw them, with a signal or none, and what changed since moves into place once your PC answers. <!-- on phone --> <!-- 20261227194938-A619.md -->
- fix: A reply is never marked read before Ruddr has shown it to you, as when your connection comes back or a chat is still on its way. <!-- 20261227194938-A619.md -->
- fix: Send notes sends a note as you've just edited it <!-- 20261227201505-L691.md -->
- fix: An option you'd picked on one device goes once you answer on another <!-- 20261227202308-L693.md -->
- feat: A file you have open in Files shows what an agent writes in it as it writes, and the line you read, your selection and your notes stay where they are <!-- 20261228003034-A625.md -->
- perf: Keeps your server answering while it starts a program, such as `gh` or `git`, however much memory it holds. <!-- 20261228003319-S825.md -->
- fix: Providers no longer shows less used than a moment before, as an agent at rest draws its line again <!-- 20261228003440-S823.md -->
- perf: Cuts the server's first start on a new machine to about a third. <!-- 20261228004230-S827.md -->
- fix: Stops Ruddr's motion when Windows' Animation effects are off, or a Mac's or an iPhone's Reduce Motion is on, as Ruddr opens or while it's open. <!-- 20261228004405-L694.md -->
- fix: On your phone, a site you open from a chat never leaves you before a blank page, or with a Back that does nothing <!-- 20261228012638-L696.md -->
- fix: Says that a chat's folder is gone, instead of leaving your message waiting for it, and makes a folder in your home a project of its own. <!-- 20261228012659-S831.md -->
- fix: Keeps unread, on every device, what an agent says while your device is telling that you read what came before. <!-- 20261228014653-S830.md -->
- fix: Starts a reply you began on another device with the message it answers, keeps an item's history open as you read the item elsewhere, and orders what needs you by since when it waits now. <!-- 20261228015022-A626.md -->
- fix: A terminal stops its program right after you copy from it, takes a real keyboard's keys on the phone, takes none until it's back after a lost connection, and says when it ended. <!-- 20261228050450-A627.md -->
- fix: A question asked on a page opens with its page from its notification, however long your phone was away <!-- 20261228051435-A628.md -->
- fix: Keeps New team open and says why when your PC can't start it, runs each member on what its role says now, and tells the coordinator which member couldn't start and why <!-- 20261228052153-L698.md -->
- feat: Find among your chats looks in your messages too, on the phone as well <!-- 20261228052900-A630.md -->
- fix: Calls you on your phone when its line drops in your hand, when the push couldn't leave, and after a restart of the server, and says why an agent stopped and what it answered in a side thread, which a tap opens. <!-- 20261228052909-S834.md -->
- perf: Shows the lines you open in a long file of a review at once, and keeps your server answering meanwhile. <!-- 20261228053011-S835.md -->
- feat: An agent can keep a text in a file for `ruddr agent start`, `ruddr state set` and `ruddr state item` too, with `--file`, as for every other call. <!-- 20261228054305-L702.md -->
- fix: A model's and an effort's name is taken in any case by `ruddr agent pick` and `ruddr agent start`, as `opus` for Opus. <!-- 20261228054305-L702.md -->
- fix: A message an agent sends from a file shows in its chat as whom it went to, as “To coordinator”, no longer as its command. <!-- 20261228054305-L702.md -->
- perf: Ruddr costs your PC less while it's only open, most of all with many agents at work. <!-- on desktop --> <!-- 20261228054336-A623.md -->
- feat: A project you are done with can be archived or deleted, and one whose folder you moved goes on from its new place <!-- 20261228054444-A631.md -->
- fix: New project makes the folder you typed, never one whose name only begins so, and Bring in says why a session was refused <!-- 20261228054903-L697.md -->
- fix: Enter in a message box picks what you've typed, never what its list showed a moment before, and /model opens the agent's card at once <!-- 20261228060621-L699.md -->
- fix: When something doesn't go through, Ruddr tells you what happened and what you can do about it, in plain words. <!-- 20261228061928-S839.md -->
- fix: In the demo's terminal, what you're typing stays under the agent's command as it comes, and Enter sends the whole of it. <!-- on phone --> <!-- 20261228100641-L705.md -->
- feat: Ruddr says one thing one way: what happened, and what you can do about it, with no codes or program names <!-- 20261228101250-L700.md -->
- fix: Says when a file's threads on the desktop, or a project's routines and chats in its Overview, are on their way or couldn't be read, with Try again, instead of showing none. <!-- 20261228101306-L704.md -->
- fix: Draws a page an agent made, Markdown or from the kit, in Ruddr's own letters, so it looks right with no network and Google hears nothing as you open it. <!-- 20261228101505-A633.md -->
- fix: With a VPN on, a phone still pairs with your Windows PC, and Pair a phone says why instead of showing a code that leads nowhere, as on a PC with no Wi-Fi. <!-- 20261228102924-A634.md -->
- fix: A review you gave the window and closed opens again where you left it, as one docked beside its chat does. <!-- on desktop --> <!-- 20261228102928-A636.md -->
- fix: Shows Threads in a chat's head while a first thread you began there waits, on each of your devices, and opens and folds a chat's doors in their place. <!-- 20261228103212-A632.md -->
- fix: Keeps what you write with no connection until it goes: a second message to a chat that hasn't started, a note's picture back in a chat's box, a reply to an issue, and what you wrote in a note that was deleted or posted meanwhile, which comes back as a new note. <!-- 20261228103515-A635.md -->
- fix: Keeps a note you've begun on a review's lines on those lines as commits come and Ruddr is closed and opened again, and says it's outdated once they changed. <!-- 20261228110541-A639.md -->
- fix: Keeps your dotfiles out of a chat's review, page and worktree where your home folder is their repository and the chat is in a project of its own. <!-- 20261228111314-S845.md -->
- perf: The hourly backup writes only what's new since the last one, not everything again. <!-- 20261228111351-S841.md -->
- fix: Keeps an issue you post from a note known until GitHub answers, so that closing Ruddr in the middle of it and posting the same words again makes no second one. <!-- 20261228111608-A640.md -->
- fix: A phone newer than your PC's Ruddr goes on with what that Ruddr has: what you write in a note reaches it, and Issues and Find say what its update brings. <!-- on phone --> <!-- 20261228111920-A642.md -->
- feat: What still waits for you as you leave your PC goes to your phone, what called on the phone you put down stands there silent as its screen goes off, and what comes in with nobody there stays unread. <!-- 20261228112005-S838.md -->
- perf: Your server does less for each line your agents write, however long their chats and however many run. <!-- 20261228112202-S789.md -->
- fix: Paste in a message box's own menu takes a picture you copied, as Ctrl+V does, so a screenshot goes from its Copy into a message on the phone. <!-- 20261228140443-A644.md -->
- fix: Keeps an ask you give an agent, or an answer you report, known until your computer answers, so that closing Ruddr in the middle of it and sending the same words again counts once. <!-- 20261228140805-A646.md -->
- perf: While your agents work, Files says who works in each worktree in a third of the time and who wrote a file in half, and a panel of threads opens in half. <!-- 20261228140845-S828.md -->
- fix: On a slow disk, a message that waits behind another goes in once your agent took that one, also when your agent already rests. <!-- 20261228141412-S856.md -->
- fix: Where something can't go on, Ruddr says what happened and what you can do next, as when your agents can't run, a pairing code is refused, or a team's role is gone. <!-- 20261228141852-L706.md -->
- fix: A command you send a paused agent that stays in its box says Not sent, and what you send after it goes in once the box is clear. <!-- 20261228143719-S853.md -->
- fix: A message your agent hadn't taken as it ended says Not sent, or goes in once it's back, in place of staying on its way. <!-- 20261228143723-S853.md -->
- fix: Keeps your server up when an agent loses its connection just as Ruddr writes about it, in place of leaving your apps without it for some seconds. <!-- 20261228145527-S860.md -->
- perf: Your server answers at once while it measures your disk. <!-- 20261228150118-S865.md -->
- fix: Ruddr runs on the agents you have. <!-- 20261228150640-A652.md -->
- fix: The day a login runs out and the time a subscription's week comes back read by the clock of the device you're on. <!-- 20261228150715-S846.md -->
- perf: Your server answers at once while a land waits for GitHub. <!-- 20261228150725-S867.md -->
- fix: When you remove Ruddr, its hooks leave Codex's settings too, and yours stay as they were. <!-- 20261228151454-L709.md -->
- fix: A file you come back to on the phone, or as you narrow Ruddr's window to a phone's width, stands at the line you were reading. <!-- 20261228151828-A641.md -->
- fix: A link to a line that its file no longer has says so, also where Ruddr still showed the file as it was. <!-- 20261228151828-A641.md -->
- fix: A chat's file given the whole window stays at the line you were reading. <!-- on desktop --> <!-- 20261228151828-A641.md -->
- fix: An agent you install or sign in to yourself is seen while Ruddr runs. <!-- 20261228152454-S864.md -->
- fix: A usage limit is said once in its chat even when it names no reset or its reset moves, and the chat, its row and Interrupted say the same time it resumes. <!-- 20261228153000-S855.md -->
- feat: After an update, the version before stays within reach until the new one has run for an hour, and one command puts it back: install.sh --back. <!-- 20261228154216-S862.md -->
- fix: On a slow disk, a message of yours that never reached its agent is typed again by itself, and one that stayed in its agent's box says Not sent. <!-- 20261228154245-S853.md -->
- fix: A model or an effort you pick for a chat goes in even when its command stays in the agent's box at first. <!-- 20261228154633-S853.md -->
- fix: A message you send just as your last one goes in no longer stays waiting. <!-- 20261228154633-S853.md -->
- perf: Ruddr rests while its window is minimised or closed, and has what your agents wrote as you open it again. <!-- 20261228154911-A653.md -->
- fix: With large text on a small phone, or in a small window, everything can be read and pressed <!-- 20261228155648-A649.md -->
- fix: After a crash or a power cut, your answer to a decision and a routine's run go into their agent once, not twice. <!-- 20261228155959-S853.md -->
- fix: What Ruddr passes on to an agent, as your answer to a decision, goes in even when it stays in the agent's box at first. <!-- 20261228155959-S853.md -->
- fix: What you answered elsewhere leaves your phone's notifications as you open Ruddr <!-- on phone --> <!-- 20261228160219-A650.md -->
- fix: What an agent answers in a thread while Ruddr restarts shows in that thread, counted and unread, no more in the chat. <!-- 20261228160507-S869.md -->
- fix: With larger text, a staged image's name is no larger than the words around it. <!-- on phone --> <!-- 20261228162020-L711.md -->
- fix: What came due while your computer slept is seen to as it wakes, and an agent that lost its connection is tried again instead of given up. <!-- 20261228162331-S866.md -->
- fix: Messages that reach Claude Code together each show as their sender's, and none of them shows as a message of yours. <!-- 20261228162550-L710.md -->
- feat: In a review on the phone, a pill takes you from one change to the next, through every file: ‹ and › go to the ones left, and its check marks the one in front of you and goes on. <!-- on phone --> <!-- 20261228163050-A656.md -->
- fix: The notification of a page's questions stays until you've answered the last of them, and a tap on it opens the first that still waits. <!-- 20261228163311-S874.md -->
- feat: On the phone, the lines of code you hold for a note can be copied from its sheet, in a review, its History and Files. <!-- on phone --> <!-- 20261228163354-A657.md -->
- fix: A menu near the window's foot opens upward and reads whole, as a project's from its row does. <!-- on desktop --> <!-- 20261228164141-L708.md -->
- feat: You see an option's picture whole, beside its words where both have room, and a click opens it over the window, where ← and → go to the other options' on your computer. <!-- 20261228164227-A654.md -->
- fix: An option's picture stays in sight while its agent changes the decision, and only a new one fades in over it. <!-- 20261228164227-A654.md -->
- feat: Find in a review on your phone, first on its list: a file, a symbol, a thread or words in its code <!-- on phone --> <!-- 20261228164449-A658.md -->
- feat: A pull request's actions show by its title, and cover none of its columns. <!-- 20261228165140-L712.md -->
- fix: The demo answers every press: Find, threads, Code, Files and terminals show what its made-up projects hold, and its agents call you as they finish. <!-- 20261228165213-A651.md -->
- fix: Resting on a name near the window's foot shows its card whole. <!-- on desktop --> <!-- 20261228165428-L714.md -->
- feat: Another project opens on the page you're on, and the project list closes as you pick one. <!-- 20261228165645-L713.md -->
- feat: A pull request opens beside its list, as a page does <!-- 20261228165725-A659.md -->
- perf: A pull request's files show as soon as they're fetched, and one no longer waits for another's. <!-- 20261228165922-S875.md -->
- perf: On your phone, the faces and clocks a sheet covers stand still behind it until it goes down. <!-- on phone --> <!-- 20261228170133-A647.md -->
- feat: Ruddr works on Android tablets and folding phones. <!-- 20261228170451-A655.md -->
- fix: A chat with Grok keeps saying what Grok does as it goes on to your next message, and its row shows that answer as new. <!-- 20261228172815-S873.md -->
- perf: Old reviews and old patches give your disk back their room, and come back as you open them. <!-- 20261228174511-S863.md -->
- fix: On a busy PC, a message your agent took no longer says Not sent. <!-- 20261228200907-S877.md -->
- fix: Another agent's message that waits in Claude's queue as you pause goes in once, not twice. <!-- 20261228202237-S878.md -->
- fix: Another agent's message that waits in Claude's queue as its chat goes on with another subscription goes in once, not twice. <!-- 20261228202635-S881.md -->
- feat: You can ignore a pull request: it waits at the foot of its list until your review is asked for again. <!-- 20261228202851-A663.md -->
- feat: With a keyboard attached to your phone or tablet, the keys for Find, a new chat, Back and Send work there, and Ctrl+/ lists them. <!-- on phone --> <!-- 20261228203442-A660.md -->
- fix: In a review, the list's headings stay at its top after you go back from a thread. <!-- 20261228203442-A660.md -->
- fix: An agent waiting for another to finish goes on after Resume all, too <!-- 20261228203503-S884.md -->
- feat: A pull request shows its conversation at once, and says how far its code is. <!-- 20261228204013-A662.md -->
- fix: What your team lands is in your project's folder too, so your next commit there never takes it back. <!-- 20261228204225-S883.md -->
- perf: Your server answers at once as a Grok agent ends a turn of a long chat, and while it gives back memory it no longer needs. <!-- 20261228204813-S868.md -->
- fix: Ruddr no longer closes its window by itself to take a new version. <!-- on windows --> <!-- 20261228205603-A664.md -->
- feat: A team can land by pull request with its checks run on your computer. <!-- 20261228210131-S885.md -->
- fix: After your connection drops or changes, what was on its way goes on as soon as your PC is heard again, where it could wait 20 seconds. <!-- 20261228210641-A638.md -->
- fix: On Windows and Linux, a new version of Ruddr that can't start no longer leaves you with none: the one you had goes on, and tells you. <!-- on desktop --> <!-- 20261228212132-A665.md -->
- fix: Going back to the Ruddr you had works whatever the newer one wrote. <!-- 20261228212342-S888.md -->
- fix: A Grok agent's answer lands where you asked, in the chat or in a thread, however soon the next message comes. <!-- 20261228213031-S880.md -->
- fix: A long Grok chat says it's done at once, as a short one does. <!-- 20261228213031-S880.md -->
- fix: A pull request, an issue and what you haven't posted say their age one way, and one opened today says its minutes or hours <!-- 20261228214221-L719.md -->
- fix: Your own comments from GitHub say You, with their hour today, wherever you read them <!-- 20261228214221-L719.md -->
- fix: A review with questions for you says Open review in what needs you <!-- 20261228214221-L719.md -->
- fix: Beside an open review, a pull request that waits for yours says Requested, no longer cut short <!-- 20261228214221-L719.md -->
- fix: A resolved thread says who resolved it and when, on a page, a file and a review too, and reads right on a later day: "Resolved by you yesterday". <!-- 20261228214340-L718.md -->
- fix: A thread with no reply yet doesn't say "0 replies" in a chat's Threads. <!-- 20261228214340-L718.md -->
- fix: In a page's or a review's list of threads, a note that waits for Send notes says "Waits for Send notes", and "Not sent" is only for what the server refused. <!-- 20261228214340-L718.md -->
- fix: The times in a chat's threads change to Yesterday at midnight. <!-- 20261228214340-L718.md -->
- feat: Your computer stays awake while an agent works or waits for you, plugged in, and sleeps as usual once none does. <!-- on windows --> <!-- 20261228214911-A667.md -->
- fix: A question you ask on a chat's state wakes its agent, as your notes do. <!-- 20261228215047-S893.md -->
- fix: A note you write to a paused agent reads Queued, as it wakes the agent. <!-- 20261228215047-S893.md -->
- fix: A chat that finishes as your phone reconnects still calls you, unless you're there to read what it says. <!-- on phone --> <!-- 20261228215140-A674.md -->
- fix: A tap on the notification of a page's questions opens the first that still waits, even when you answered one on your PC meanwhile. <!-- on phone --> <!-- 20261228215140-A674.md -->
- fix: A chat that finishes under its threads, a decision or a page tells you so, instead of taking you to have read it. <!-- 20261228215140-A674.md -->
- fix: In a project's PRs, a screen reader names each row "Pull request" with its number and title, as it does in Issues. <!-- 20261228215156-A671.md -->
- feat: Machine says what keeps your computer awake, and lets you pick: while your agents work, always or never. <!-- 20261228215158-A668.md -->
- feat: Your phone says that your computer is asleep, and since when. <!-- on phone --> <!-- 20261228215639-A669.md -->
- fix: What you save in a page reaches its agent as its turn ends, with a command it left running too, such as a server. <!-- 20261228215720-S896.md -->
- fix: A review and Work show what an agent wrote with its commands as its turn ends, with a command it left running too. <!-- 20261228215720-S896.md -->
- fix: A routine runs in a Codex chat beside a command its agent left running. <!-- 20261228215720-S896.md -->
- fix: A chat tells when its context will be compacted while a command its agent left running goes on. <!-- 20261228215720-S896.md -->
- fix: A member is handed its next unit, and `ruddr wake rest` fires, once the commands it left running have ended. <!-- 20261228215720-S896.md -->
- fix: Pause all and Resume all read as on the desktop, and a press too short says to hold. <!-- on phone --> <!-- 20261228220039-A673.md -->
- fix: Find in Unposted finds a reply by its issue's title as you read it, code and all. <!-- 20261228220458-A679.md -->
- feat: Change or remove the line that goes with your notes when you ask an agent about a pull request <!-- 20261228220534-A675.md -->
- fix: A decision with no answer to show yet gives that room to its question, so a long one isn't cut beside an empty column. <!-- 20261228220849-L722.md -->
- fix: A new reviewer always gets your ask, however slowly its agent starts <!-- 20261228221005-S899.md -->
- fix: What you do as Ruddr's server starts is done once it's ready, as turning a routine off, adding a subscription or answering a check, where it failed or went to another chat. <!-- 20261228221226-S901.md -->
- fix: A land or a review no longer waits for ever on a repository whose password nobody gives. After 2 minutes it says so, and it asks again once you try again. <!-- 20261228221529-S895.md -->
- fix: Going to a change, a thread or a line no longer flashes it in gold, in a review or in a file that a chat names. <!-- 20261228222413-L723.md -->
- feat: The number of the line you're on is drawn in ink, in a review and in Files, on the desktop and the phone. <!-- 20261228222413-L723.md -->
- feat: Every menu can be used with the keyboard: the arrows, a letter, Enter and Esc <!-- 20261228222805-A680.md -->
- feat: A Mac or a Linux computer stays awake while an agent works or waits for you. <!-- 20261228222900-S892.md -->
- feat: Times read as your computer's and your phone's clock has them, 12 or 24 hours <!-- 20261228223348-A676.md -->
- fix: A decision, a page or a chat still opens, with the rest of what was said in it, when your disk damaged one line. <!-- 20261228223442-S903.md -->
- feat: A comment, a reply or a summary you delete before posting it to GitHub comes back with Undo, wherever you delete it. <!-- 20261228223526-A670.md -->
- fix: Undo brings back all of a reply you deleted, with the pictures in its box, even after Ruddr's server starts again. <!-- 20261228223526-A670.md -->
- fix: A pull request's conversation and checks take the whole width of a phone turned sideways. On a tablet they stand in the middle, and so do an issue and a decision's history. <!-- on phone --> <!-- 20261228224201-L724.md -->
- fix: Your phone is told that your PC's disk is low or full even when the network was away as it began. <!-- 20261228224435-S894.md -->
- fix: A decision is Built once its commit is on its project's main branch, whatever that branch is called, not only `main`. <!-- 20261228224436-S894.md -->
- fix: With WSL frozen, Ruddr says "WSL isn't answering", and continues automatically once it answers <!-- on windows --> <!-- 20261228224736-A683.md -->
- fix: A review you ask an agent for shows only your own words in its chat, no longer its address and your notes as a message of yours. <!-- 20261228224849-S900.md -->
- perf: Decisions and Pages stay light beside a chat while your agents work <!-- 20261228224958-A678.md -->
- fix: A notification, `ruddr savings` and what an agent is told give a chat the name it has in the chat list. <!-- 20261228225302-L721.md -->
- fix: A line that's cut never ends in half an emoji or half a flag. <!-- 20261228225302-L721.md -->
- fix: What an agent is told writes each list, time and duration the same way. <!-- 20261228225302-L721.md -->
- fix: A program of your system that never answers no longer keeps Ruddr from starting, stops a land or freezes the figures of your PC. Ruddr ends it and goes on. <!-- 20261228225606-S902.md -->
- fix: A pull request whose checks GitHub cancelled says so, as "2 cancelled", where it read as passed. <!-- 20261228225648-S897.md -->
- fix: A plan that starts as a gift, on the site or by a slow card works as soon as Ruddr shows it, or as you come back to its window. <!-- on desktop --> <!-- 20261228230239-S891.md -->
- perf: A file you open in Files has its colours sooner, as its language server reads it once, not twice. <!-- 20261228230313-S907.md -->
- fix: When a package of a pull request can't be prepared, its line in the review says why, and Try again downloads what your PC lacks. <!-- 20261228230944-L725.md -->
- feat: A check, an after-land script or a nightly that hangs wakes its coordinator once its log has said nothing new for an hour, and the land's row in To land says since when. `ruddr unit land --stop` ends it whole, and its units stay passed, to land again. <!-- 20261228231757-S905.md -->
- fix: Open file lands on the definition in a review too, and with a keyboard on a tablet, Ctrl+click adds a note in a Markdown file. <!-- 20261228232041-A689.md -->
- feat: An issue you give an agent stands in its chat as a card, as a review does, and Open issue shows it <!-- 20261228232318-A688.md -->
- fix: Ruddr's server stops for a moment less often while your agents work, as reading what runs on your PC no longer fills its memory. <!-- 20261228233128-S913.md -->
- perf: Shows a pull request's files at once as you open it, from what its list already fetched, and brings what was pushed since in place. <!-- 20261228233618-S911.md -->
- feat: Tab reaches every button, and the arrows go through a list, with a ring on the one you are on <!-- 20261228233640-A681.md -->
- fix: A screen reader can press every button it names, as Staged and ‹ Threads <!-- 20261228233640-A681.md -->
- fix: When something is refused or can't be read, Ruddr says why: in reviews, in Roles and teams, in a chat's older messages, and for a message you staged. <!-- 20261228233817-A684.md -->
- fix: When git can't read a review or a project's files for a moment, you can try again from there. <!-- 20261228233817-A684.md -->
- perf: Your longest chat opens without a pause <!-- 20261228234057-A687.md -->
- fix: Rename a team's agent to a name it can't have, and the field keeps what you wrote and says why, and the team doesn't start until you change it. <!-- 20261228234310-L726.md -->
- fix: Open the name of a session to bring in and leave it as it was, and its chat still follows its title. <!-- 20261228234310-L726.md -->
- fix: Holds what an agent's team sends it while it waits on your Allow? or answer, and gives it once you answered, after your own messages, instead of refusing it. <!-- 20261228235519-S916.md -->
- feat: Says on `ruddr agent send` when the message waits for the owner's answer. <!-- 20261228235519-S916.md -->
- fix: A routine's run whose instructions name an image shows as the routine's, no longer as a message of yours. <!-- 20261229000517-S918.md -->
- fix: When your PC refuses something you press, as Pause all, Resume all, Unpair or a project's colour, Ruddr says why, on the desktop and on the phone. <!-- 20261229000703-A685.md -->
- perf: With many chats, a line an agent writes and a chat you open take the app less work. <!-- 20261229003302-A661.md -->
- fix: With WSL's disk on another drive than C:, Machine's Disk shows that drive's name, size and free space, as your work stands there. <!-- 20261229004137-S920.md -->
- perf: A coordinator's state opens faster when its week holds many reviews. <!-- 20261229004317-A691.md -->
- perf: A project's Overview stays light while its agents work. <!-- 20261229004318-A691.md -->
- perf: A file, or a small review, opens without a stall while its code is coloured. <!-- 20261229004319-A691.md -->
- fix: A message with an image that waits in Claude's queue as you pause, or as its chat goes on with another subscription, goes in once, with its image. <!-- 20261229004403-S919.md -->
- fix: A routine's run that waits in Claude's queue at a usage limit goes in once as the chat goes on with another subscription. <!-- 20261229004403-S919.md -->
- feat: With a keyboard, → goes to a row's own buttons and links, such as a message's Copy, and ← goes back <!-- 20261229004723-A690.md -->
- fix: A scroll stops at the end of what it began on, such as a note, and moves the page only when it begins there. <!-- 20261229005449-A694.md -->
- fix: A draft for GitHub is edited where it stands, in place of a second box. <!-- 20261229005531-L727.md -->
- feat: On a PC with WSL's disk on a drive of its own, Disk shows both drives, and its figure is of the one closest to full. <!-- 20261229005718-A695.md -->
- feat: Sizes of 1024 GB and more read in TB. <!-- 20261229005718-A695.md -->
- perf: Ruddr does less work for each line an agent writes in a chat with a long history. <!-- 20261229010757-S922.md -->
- fix: Backspace after a chip takes the space alone, and the chip only with one more. <!-- 20261229010939-A698.md -->
- fix: The option your agent goes on with says that it's until you answer. <!-- 20261229011507-L728.md -->
- fix: The help of `ruddr decision open` says what to write when an agent goes on with another option than the one it recommends. <!-- 20261229011507-L728.md -->
- fix: With a keyboard, → also goes to what only the pointer showed, such as Copy on a note, or the buttons of a check, a paired phone and a subscription <!-- 20261229011935-A696.md -->
- fix: A screen reader hears which button the keyboard is on wherever it goes, and the item alone while a menu is open <!-- 20261229011935-A696.md -->
- fix: In a review, the box for your agent says it's for your agent, and its button is Add note. <!-- 20261229012308-L729.md -->
- perf: A coordinator's chat comes with less to download, on the phone above all: its team's units older than a day come as you open its state. <!-- 20261229013012-A697.md -->
- fix: On a team's day, each unit keeps its colour for as long as it shows. <!-- 20261229013012-A697.md -->
- perf: On your phone a chat slides in as soon as you tap it. <!-- on phone --> <!-- 20261229013402-A692.md -->
- fix: Pause all says that an agent on an older version updates with its next message, and a team's Pause asks in fewer words. <!-- 20261229014910-L730.md -->
- fix: To the latest and Your previous message stand at the edge again, clear of what you read, and the scrollbar's thumb stops over them <!-- on phone --> <!-- 20261229015420-A699.md -->
- fix: Cancel in an issue's box keeps your words for the next time, as a review's does. <!-- 20261229021957-A701.md -->
- fix: A note you send from an issue at a glance says who has it, with Open for its thread. <!-- on desktop --> <!-- 20261229021957-A701.md -->
- fix: When a pull request's folder can't be made on your PC, its review says why, with Try again. <!-- 20261229022101-S933.md -->
- fix: A resolved thread's box says that writing there reopens it, in a chat and in a review. <!-- 20261229022302-L732.md -->
- fix: A decision's box says whom your note is for. <!-- 20261229022302-L732.md -->
- fix: Another folder… in a new chat's project menu completes the path as you type, as New project does. <!-- 20261229022302-L732.md -->
- fix: The clip says Attach an image wherever it stands. <!-- 20261229022302-L732.md -->
- fix: Ask an agent's box asks what it should do once you empty it. <!-- 20261229022302-L732.md -->
- fix: Each message box takes back only what you queued in it: ↑ in a thread's empty box, or a tap on its Queued line on the phone, leaves the chat's messages and its other threads' queued <!-- 20261229022919-A703.md -->
- fix: What you change in a note that waits, or in Post as an issue, is kept when you close it, for the next time you open it. <!-- 20261229023431-A702.md -->
- fix: In a review, the box says Draft again once a draft stands, where it said Drafted. <!-- 20261229024549-L735.md -->
- fix: On Comment, a review's or an issue's box takes no image, and says so as you paste or drop one. <!-- 20261229024549-L735.md -->
- feat: A note you begin stays where you began it, in a row marked Begun: a box you open elsewhere is empty, with Bring here to move your words into it, and lines that take in the first ones take your words too. <!-- 20261229030137-A704.md -->
- fix: A thread or a question on a page's first state takes the page back to it, whatever tab you've picked since. <!-- 20261229030137-A704.md -->
- feat: In a review, the comment drafted for GitHub stands first in its note, and your talk with the agent under it. <!-- 20261229030905-L736.md -->
- fix: A message you send as Ruddr updates always reaches its agent. <!-- 20261229033559-S938.md -->
- feat: A project's views stand as icons in one row, so your chats start higher. <!-- 20261229033738-L737.md -->
- feat: In a review, a thread stands whole under its lines and scrolls with the code. <!-- 20261229034005-A708.md -->
- feat: In a review, the box you write in grows with your words and scrolls with the code. <!-- 20261229034005-A708.md -->
- feat: Rest on Send notes, and see what it sends. <!-- 20261229034058-A710.md -->
- fix: Find in Pages keeps up with your typing <!-- 20261229034318-A711.md -->
- fix: Clicking a chat no longer opens the list of what waits in it. <!-- 20261229034519-L740.md -->
- feat: Notes, tips and warnings written GitHub's way are drawn, in messages and pages. <!-- 20261229035552-A714.md -->
- feat: The side panel keeps a width for decisions, and a wider one for pages, reviews, issues and pull requests. <!-- 20261229035736-A712.md -->
- feat: In a review, a Markdown file reads as its page, with what changed marked in it. Its pictures are drawn, its links open, Find finds what it says, and a note goes on words you select. <!-- 20261229035748-A705.md -->
- fix: A comment waiting for Post review no longer says Not sent. <!-- 20261229040425-A715.md -->
- fix: Scrolling a review no longer jumps to the next thread, nor moves your cursor to its box. <!-- 20261229041615-A716.md -->
- fix: Selecting text past the edge of a box no longer loses where you began. <!-- 20261229042107-A718.md -->
- fix: A review's thread no longer waits on you once you've edited its draft, and does once an agent writes one. <!-- 20261229042518-A717.md -->
- fix: What an agent tells you after answering your note now reaches you as a message, not folded among its steps. <!-- 20261229042644-S941.md -->
- fix: When a job an agent left running for you ends, what it found now shows as new and calls you, not only in its chat. <!-- 20261229042644-S941.md -->
- fix: An update no longer goes back when your computer is only busy. <!-- 20261229042900-S942.md -->
- fix: What you're writing in a pull request's Conversation stays in place as answers arrive above it. <!-- 20261229043207-A721.md -->
- feat: On a wide window, Threads opens beside what you're reading, in a lane of its own. <!-- 20261229043456-A713.md -->
- fix: On your phone, Copy and the rest of the menu over a held word work beside a button too. <!-- 20261229044919-L733.md -->
- fix: Your phone no longer says your PC moved when it was only busy. <!-- 20261229045902-A726.md -->
- feat: A long thread shows each earlier message as a line, and your last question with its answer. <!-- 20261229050036-A722.md -->
- fix: A comment you post with your review stays in its thread, where you wrote it <!-- 20261229050927-A724.md -->
- fix: A link on a page opens in a tab beside it, and the page stays where you left it. <!-- 20261229051649-A727.md -->
- fix: A Glance closes when the panel goes from the page or the site under it to Decisions, or to anything else. <!-- on desktop --> <!-- 20261229051649-A727.md -->
- fix: Ruddr stays quick while it reads the chats you bring in. <!-- 20261229052436-S945.md -->
- feat: Post review opens as a card from its button, with your verdict first and each comment a click away in the code. <!-- 20261229052948-A725.md -->
- fix: A comment for GitHub on lines its diff doesn't show no longer stops your whole review. <!-- 20261229053357-A723.md -->
- feat: An old session you bring in is there at once, and its agent starts only when you write to it. <!-- 20261229053631-S944.md -->
- fix: Ruddr holds less memory the longer it stays open. <!-- 20261229055312-A729.md -->
- fix: A comment on a removed line of a renamed file is posted with your review. <!-- 20261229060055-A730.md -->
- fix: In a review, the file you stop at gets its colours before those you scrolled past. <!-- 20261229061855-A732.md -->
- fix: Beside a panel, the items of a chat's state show their names whole where there's room, and the time over the plan is never cut short. <!-- 20261229063247-L743.md -->
- fix: Finding a thread keeps up with your typing in a chat with many. <!-- 20261229063955-A719.md -->
- fix: On the phone, the menu over the words you hold stands out from what's under it, in dark too. <!-- 20261229064108-L744.md -->
- fix: On a page with several drawings, a note keeps the state of the one it's on. <!-- 20261229065652-A734.md -->
- fix: A chat you open shows sooner, long ones too. <!-- 20261229070413-A692.md -->
- fix: Your own words no longer carry a face in Threads and in a chat's Find. <!-- 20261229070919-L742.md -->
- fix: A link between two Markdown files opens the other in Files. <!-- 20261229071803-A731.md -->
- fix: After Ruddr starts, the chat you look at comes first, and the list waits for no chat. <!-- 20261229073900-S840.md -->
- fix: Closing a page no longer closes Ruddr at times on Windows. <!-- on windows --> <!-- 20261229074005-A736.md -->
- fix: A page left open beside your chat no longer keeps the app drawing. <!-- 20261229074245-A735.md -->
- fix: A step of one unit no longer makes the app stop for a moment with a long team. <!-- 20261229085051-A738.md -->
- fix: A reply that waits in a thread is still shown when you come back to it. <!-- 20261229085713-A739.md -->
- fix: No website you open can reach Ruddr through your browser. <!-- 20261229091834-S955.md -->
- feat: The `ruddr` command says its version, with `ruddr --version`. <!-- 20261229093223-S952.md -->
- fix: Pages your agents draw are shown to you alone on a computer you share. <!-- 20261229093622-A740.md -->
- fix: Send feedback quotes the agent's answer in the chat you're in, even when you came back to it from another. <!-- 20261229094540-A741.md -->
- fix: A turn that finishes behind its chat's state in full screen calls you. <!-- 20261229094540-A741.md -->
- fix: On a computer you share, nobody else's account can read your chats or reach your agents. <!-- 20261229095329-S956.md -->
- fix: A Markdown file you open runs nothing it brings with it. <!-- 20261229101002-S959.md -->
- feat: A pull request from somebody you don't work with is read without running any of its code, until you press Prepare. <!-- 20261229102028-S961.md -->
- fix: A Linux that lacks something Ruddr needs is told what, and how to add it. <!-- 20261229110157-S953.md -->
- fix: What your agent says in a turn that its team or Ruddr began no longer shows as said to you <!-- 20261229120823-S966.md -->
- fix: A project keeps its repository while GitHub is asked about its new name. <!-- 20261229121312-S964.md -->
- fix: What you write an agent while it can't take it goes in in the order you wrote it, notes and messages alike. <!-- 20261229123901-S967.md -->
- perf: As you scroll up a chat, its older messages are in before you reach them. <!-- 20261229125002-A747.md -->
- fix: Closing Ruddr after reading a page no longer ends in a crash. <!-- on phone --> <!-- 20261229125500-A748.md -->
- perf: An update takes some seconds less when a phone of yours is out of reach. <!-- 20261229131442-S968.md -->
- fix: In a review, a toast keeps clear of the bar at its foot. <!-- 20261229131746-A744.md -->
- fix: Shows a thread's card whole in a chat's Threads, scrolled by the list, with its gap under the title. <!-- 20261229132656-L748.md -->
- fix: Marks an answer in a chat's Threads as read once you've scrolled to it, with To the latest to take you there. <!-- on phone --> <!-- 20261229132656-L748.md -->
- fix: Opens what you click at the very foot of a list, as in the chats, a chat's Threads and Find. <!-- 20261229132656-L748.md -->
- fix: Only opens a note's card beside a file when you click its title, which you rename with the next click. <!-- on desktop --> <!-- 20261229132656-L748.md -->
- fix: In a pull request's Conversation, what others answer on its lines shows in their words. <!-- 20261229133058-A749.md -->
- fix: An answer on an issue opens the issue. <!-- 20261229141623-A751.md -->
- feat: An issue opens beside its chat. <!-- 20261229141932-A752.md -->
- fix: Ctrl+Enter sends your notes on an issue. <!-- 20261229142933-A754.md -->
- fix: An issue is named by its number in a chat's lines and its notifications. <!-- 20261229143601-A755.md -->
- feat: A link to a project's issue opens the issue beside the chat. <!-- 20261229143856-A753.md -->
- feat: A failed check's log opens in its review, where it failed. <!-- 20261229145822-A750.md -->
- fix: A thread's card is level with its place on the page from the moment its threads open <!-- 20261229155732-A742.md -->
- fix: Your server goes on when a read fails that several of your devices wait for. <!-- 20261229162206-S971.md -->
- feat: Pick a code block's language from its corner as you edit a page. <!-- 20261229163812-A759.md -->
- feat: Ruddr says when your Linux runs short of file watchers, and what gives it more. <!-- 20261229164216-S972.md -->
- feat: A Markdown page is drawn by the app itself, and shows sooner. <!-- 20261229172753-A756.md -->
- fix: In a thread from GitHub, each comment new to you stands whole. <!-- 20261229173039-A763.md -->
- feat: Type in a Markdown page right where you read it. <!-- 20261229175340-A758.md -->
- feat: A Markdown page draws its badges, its SVG pictures and its Mermaid drawings. <!-- 20261229180042-A764.md -->
- fix: An agent with a large context still compacts first on Pause all and Resume all when Ruddr's server restarts meanwhile. <!-- 20261229181239-S768.md -->
- fix: What you send in a thread comes into sight, even where you never scrolled to its end. <!-- 20261229184035-A768.md -->
- fix: In a narrow panel, a page's Read, Edit and Markdown are never cut: they show as icons, or move into its ⋯ menu where even those don't fit. <!-- on desktop --> <!-- 20261229184237-A767.md -->
- feat: Says at a chat's foot how many commands its agent left running, or one by its own words and since when, and opens the list of them with a click. <!-- 20261229185009-A765.md -->
- feat: Gives each subagent of an agent a line at its chat's foot, with its kind, its task, its tokens and its time. <!-- 20261229185009-A765.md -->
- feat: Says in Chats and in a team's strip how many subagents and commands an agent left running, where it said the newest command alone. <!-- 20261229185009-A765.md -->
- feat: Opens a subagent's run beside its chat, as a thread you read, from its line at the foot, its row in the list or its call, and says how it ended. <!-- 20261229185923-A766.md -->
- feat: Opens a command an agent left running on what it printed so far, or says why that is not shown. <!-- 20261229185923-A766.md -->
- fix: In a chat, a screen reader says that each step you can open is a button, and whether it's open. <!-- 20261229185923-A766.md -->
- fix: After you delete a project, the next decision that waits on you calls you, as every other does. <!-- 20261229191326-S978.md -->
- fix: A lone · at the start or the end of an agent's message no longer shows, in its chat or in the list. <!-- 20261229191338-L751.md -->
- feat: On the phone, a Markdown page is typed in where you read it, from the pen in its head. <!-- 20261229191823-A762.md -->
- fix: A check's log no longer shows the marks a terminal hides. <!-- 20261229192401-S973.md -->
- feat: On the phone, a Markdown file in Files is typed in where you read it, as a page is. <!-- 20261229192625-A769.md -->
- fix: A review's card says which repository and pull request it is, as `rocket-sled#212`, over the pull request's title, and so do what waits on you, its row in Code, its closing line and its own bar. <!-- 20261229193041-L752.md -->
- fix: Bring in offers no session of a Codex subagent, which its agent started, never you. <!-- 20261229193448-S975.md -->
- fix: In a chat, what Codex asks of a subagent is a line with its short name, and so is its end. <!-- 20261229193448-S975.md -->
- fix: A pull request's review opens it on GitHub, from a button in its bar, from its number over its conversation, and on the phone from its menu. <!-- 20261229193521-L753.md -->
- feat: What you write an agent under a draft for GitHub that you edited brings it the draft as you left it, and says when you edited it. <!-- 20261229195000-S979.md -->
- feat: An agent reads back a thread of its page, its review or its decision with `ruddr note show`, a draft you edited beside its own from before, and lists a page's threads with `ruddr note ls`. <!-- 20261229195000-S979.md -->
- fix: An issue's card draws its title as words, as GitHub does. <!-- 20261229202642-L754.md -->
- feat: Edit a picture's or a drawing's lines from its corner. <!-- 20261229203248-A760.md -->
- fix: What you post on an issue stays in it when you open it again, and its row says at once that you spoke last. <!-- 20261229203756-S985.md -->
- fix: A message you cancel just as it goes in no longer leaves those behind it waiting. <!-- 20261229203851-S967.md -->
- feat: What you change in a page or a Markdown file follows you to your other devices, what you typed last standing. <!-- 20261229203951-A772.md -->
- fix: Ruddr's server keeps answering when it has many files open at once, where it could stop answering at 1,024. <!-- 20261229204041-S981.md -->
- fix: An update puts the new version in within seconds, even while Ruddr reads a long chat. <!-- 20261229204057-S983.md -->
- fix: After Ruddr's server starts, an agent whose limit ended goes on without waiting for your other chats to be read. <!-- 20261229204420-S984.md -->
- fix: An agent whose subagent is still at work isn't launched again over it, whichever way that subagent was started. <!-- 20261229204546-S977.md -->
- fix: A screen reader reads a Markdown page, and follows you as you type. <!-- 20261229204939-A761.md -->
- fix: An issue you open from a chat, a review or a link shows what others wrote since, and keeps up while you have it open. <!-- 20261229205509-S986.md -->
- feat: Long lines of code and of a suggested change go on under themselves, in a chat, a page's note, a decision and a comment, on the desktop and the phone. <!-- 20261229205759-A773.md -->
- feat: Wrap stands beside a code block's Copy where a line of it is too long, and puts its lines back whole. <!-- 20261229205759-A773.md -->
- feat: A wide table shares the room among its columns, in a message, a note and a decision, as it does on a page. <!-- 20261229205759-A773.md -->
- feat: A suggested change marks the words that changed inside a line. <!-- 20261229205759-A773.md -->
- fix: A scrollbar never covers the words of what it scrolls sideways. <!-- 20261229205759-A773.md -->
- fix: After Pause all, the members a coordinator asked for start in the order it asked, though it stays at rest itself. <!-- 20261229210053-S988.md -->
- fix: After your PC restarts, your chats show at once, without waiting for what each agent ran on to be read. <!-- 20261229210853-S987.md -->
- fix: A screen reader says when an agent asks for you, and why something was refused. <!-- on desktop --> <!-- 20261229211203-A775.md -->
- fix: An issue you open says since when it stands while GitHub can't be reached. <!-- 20261229211935-L756.md -->
- fix: After your server restarts, a chat never stays as it was before: what its agent says next shows in it at once. <!-- 20261229213446-S991.md -->
- fix: A plan you pick for a subscription while your server starts is kept. <!-- 20261229213446-S991.md -->
- fix: A model or an effort you picked for a resting agent stays, though your PC restarts before its next answer. <!-- 20261229213625-S989.md -->
- fix: A first note on words of an issue that Ruddr couldn't confirm asks you to check the issue before you send it again. <!-- 20261229221401-L757.md -->
- feat: Says how many subagents work, where an agent is at the call that started one, over the lines that say what each does. <!-- 20261229222429-A771.md -->
- fix: An agent that waits for its subagents no longer shows as quiet after ten minutes. <!-- 20261229222429-A771.md -->
- fix: An app older than its server no longer keeps it busy when it meets something it can't read. <!-- 20261229225121-A778.md -->
- fix: A project's Terminals section follows its terminals after your phone changes network too. <!-- on phone --> <!-- 20261229235317-A783.md -->
- feat: You answer somebody on a pull request from its Conversation, with a comment of its own rather than a review. <!-- 20261230011702-A784.md -->
- feat: Post review opens on somebody else's pull request with nothing drafted, so you can approve it at once. <!-- 20261230011702-A784.md -->
- fix: An issue's box closes to its line once your reply is posted. <!-- 20261230011702-A784.md -->
- fix: A note stays in sight as you paste many lines into it. <!-- 20261230011702-A784.md -->
- fix: In a project's Work and a chat's Code, a pull request's row leads with its title, so two of the same chat are told apart. <!-- 20261230022135-L758.md -->
- fix: An answer or an Allow you give while Ruddr can't reach your PC goes to it once it can, or says that it came too late. <!-- 20261230023846-A785.md -->
- fix: A chat's Code, and the review of its work, hold what changed since the chat began, not what stood in its folder before. <!-- 20261230024403-S1001.md -->
- fix: Two reviews of one pull request, in two of your projects, each say when its packages are prepared and offer Prepare, and dropping one no longer stops the other's <!-- 20261230025158-S1003.md -->
- fix: A thread's reply that waits in Claude's queue as you press ↑ in another box still goes in when Ruddr's server restarts in that moment <!-- 20261230032259-S1005.md -->
- feat: On a pull request's lines, GitHub's thread and your talk with the agent stand as two cards, each with a box of its own, so what others answer there never looks like the agent's words. <!-- 20261230034043-A786.md -->
- feat: Comment on a note of yours in a pull request's review writes your comment for GitHub on the same lines. <!-- 20261230034043-A786.md -->
- feat: A click on the head of your talk with the agent in GitHub's thread folds it to one line, until the agent says something new. <!-- 20261230034043-A786.md -->
- feat: In a pull request's review, its state on GitHub stands after its title, and a click on it makes a draft ready, turns one back into a draft, opens one again, or closes it with a word of yours. <!-- 20261230042251-A787.md -->
- feat: A pull request's Conversation shows its reviewers and what each last said, and Ask for a review asks more, asks one again or takes back an ask. <!-- 20261230042251-A787.md -->
- feat: The ✓ on a GitHub thread resolves it on GitHub too, with Undo, from the lines and from the Conversation; where GitHub doesn't let you, it resolves it here alone. <!-- 20261230042251-A787.md -->
- feat: In a project's list, a draft says so after its title, and a pull request's menu, on a right-click or from its ⋯, holds what you do to it on GitHub. <!-- 20261230042251-A787.md -->
- perf: Pages opens at once, however much your team has reviewed <!-- 20261230042741-S1007.md -->
- feat: Each page of a review stands under its key: Conversation in Threads, Tests in Files, History in Commits, and a pull request's checks under a key of their own. <!-- 20261230043018-A788.md -->
- feat: A review's keys are icons, each with its count. <!-- 20261230043018-A788.md -->
- refactor: What's left to review and the lines it changes stand on one line, with no bar. <!-- 20261230043018-A788.md -->
- fix: In a chat's Threads, To the latest never covers Resolve and Open in the panel. <!-- 20261230112802-L760.md -->
- fix: On Android, the swipe back keeps up with your finger. <!-- on phone --> <!-- 20261230115148-A789.md -->
- fix: Your computer stays awake for as long as a command of an agent's runs, even while that agent waits for you. <!-- 20261230115902-S1014.md -->
- fix: Saving a page keeps every line you didn't touch, however you pasted and typed <!-- 20261230121411-A791.md -->
- perf: Ruddr's server uses far less of your computer while Codex works in a long chat. <!-- 20261230124605-S1018.md -->
- feat: A second click on a panel's button closes the panel. <!-- on desktop --> <!-- 20261230132901-A793.md -->
- fix: Beside the chat alone, the side panel keeps its width between a decision and a page. <!-- on desktop --> <!-- 20261230132901-A793.md -->
- fix: A chat whose agent never wrote a record no longer keeps your computer busy <!-- 20261230143619-S1023.md -->
- fix: Closing Threads beside a page is one smooth move, and the page's own threads stay where they are <!-- on desktop --> <!-- 20261230144328-A794.md -->

## 1.1.0-49
<!-- at 1d56f916 -->

- feat: Pause all shows every agent as it stops, how many are left and what each is still doing. <!-- 20261224143415-A492.md -->
- fix: A message waiting in a chat Pause all holds says it goes in once the chat resumes. <!-- 20261224143415-A492.md -->
- feat: On the phone, a chat, a decision or a page says when Ruddr can't reach your PC. <!-- on phone --> <!-- 20261224214111-L610.md -->
- fix: Ruddr's button in the taskbar brings its window back after a notification too. <!-- on windows --> <!-- 20261225101727-A549.md -->
- fix: An agent that needs you shows in your chats even with its project hidden, and the filter's button says that it's on. <!-- 20261225110112-L644.md -->

## 1.1.0-48
<!-- at 9dc83d1d -->

- feat: A click on Pause all asks first, and can compact large contexts before they stop. <!-- 20261224202237-A494.md -->
- fix: On Linux, Attach an image says what to do when your system doesn't open its file dialog. <!-- on linux --> <!-- 20261225085251-L634.md -->
- fix: A double click on To the latest no longer stops the agent. <!-- 20261225094453-L639.md -->
- fix: In a decision's box, # and $ offer their files and skills too. <!-- 20261225095124-L640.md -->
- fix: On Windows, with screens at different scales, Ruddr's window opens where you left it. <!-- on windows --> <!-- 20261225095209-A548.md -->
- fix: Find in your chats shows an archived one it found, and finds by a project's name and a chat's number. <!-- on phone --> <!-- 20261225104946-L642.md -->

## 1.1.0-47
<!-- at ff861f2c -->

- fix: A note you post as an issue makes one issue on GitHub, even when the connection drops before GitHub answers. <!-- 20261224182012-S714.md -->

## 1.1.0-46
<!-- at 088f58e3 -->

- feat: On the phone, a page's threads have Open, Resolved and All, and a review's stand in one list. <!-- on phone --> <!-- 20261224180152-A500.md -->
- fix: A review shows what its agent changed with a command, as it does with its editing tool. <!-- 20261224232929-S736.md -->
- fix: Ruddr opens on a new chat when you had begun none, in place of an empty window. <!-- on desktop --> <!-- 20261225074910-L633.md -->
- fix: On a Mac, leaving full screen gives the window back as it stood. <!-- on macOS --> <!-- 20261225075208-A540.md -->
- fix: On a Mac, Ruddr's window opens at the size and the place a window tool, or macOS's own tiling, left it. <!-- on macOS --> <!-- 20261225075208-A540.md -->
- fix: On Windows, Ruddr's window opens at the size and the place Win and the arrows, or a window tool, left it. <!-- on windows --> <!-- 20261225075208-A540.md -->
- fix: On Linux, Ruddr's window opens at the size you left it. <!-- on linux --> <!-- 20261225075208-A540.md -->
- fix: Where an agent stopped shows in its chat on every device, and after you open Ruddr again. <!-- 20261225081122-S747.md -->
- feat: Shortcuts are named by your own keyboard's keys, on German, French and Brazilian ones too. <!-- on desktop --> <!-- 20261225085155-L637.md -->
- fix: Keeps a thread's Resolve in sight as you scroll its messages on the phone, and gives a review's thread its colour there. <!-- on phone --> <!-- 20261225085430-A534.md -->
- fix: A screen reader tells you each chat's name, and what the window's buttons do. <!-- 20261225092520-L635.md -->

## 1.1.0-45
<!-- at 7692738e -->

- feat: A project's issues are on your phone too: the list, an issue with its comments, your notes and your reply. <!-- on phone --> <!-- 20261224100028-A473.md -->
- feat: An issue opened from its row names the pull request that closes it, and a click on it opens its review. <!-- on desktop --> <!-- 20261224100028-A473.md -->
- fix: A session you bring in is no longer ended when its agent is slow to load it. <!-- 20261224185401-S693.md -->
- perf: Your chats show sooner after Ruddr restarts. <!-- 20261224202803-S723.md -->
- fix: Shows a review's code, a page's question, What's new and the demo's band whole with your phone's text at its largest. <!-- on phone --> <!-- 20261224210255-A497.md -->
- perf: What you mark in a review, Send notes, Stop and Compact now show the moment you press them. <!-- 20261224210726-A519.md -->
- feat: After a Pause all, your agents resume automatically once your PC has restarted, unless you turn that off. <!-- 20261224212535-S700.md -->
- perf: A chat you open while Ruddr is still reading shows its messages first. <!-- 20261224215615-A518.md -->
- feat: Pausing compacts large contexts only when you ask it to, and an agent back after an hour compacts before it resumes. <!-- 20261224221149-S708.md -->
- feat: A question on where things stand shows as you send it, with Copy, and its answer with its time and Copy. <!-- 20261224225009-A502.md -->
- fix: An answer to your question on where things stand shows as it comes, with the item open. <!-- 20261224225009-A502.md -->
- fix: A window with no chat open says so, and Delete names the routines that go with a chat. <!-- 20261225001423-L620.md -->
- fix: A chat whose thread you started on words pauses at once again. <!-- 20261225003255-S740.md -->
- fix: A skill you send Claude shows in the chat, which rests and pauses once it has answered. <!-- 20261225003255-S740.md -->
- fix: An agent started fresh on a slow disk no longer reads as ended while it works. <!-- 20261225065115-S753.md -->
- fix: A review you come back to stands where you left it, with the note you were writing in sight. <!-- 20261225065120-L627.md -->
- fix: On a Mac, Attach an image opens your files, and a picture you copied in Finder pastes as a picture. <!-- on macOS --> <!-- 20261225070156-A538.md -->
- fix: On Windows, a picture you copied in Explorer pastes as a picture. <!-- on windows --> <!-- 20261225070156-A538.md -->
- fix: On Linux, a picture you copied in your files app pastes as a picture. <!-- on linux --> <!-- 20261225070156-A538.md -->
- fix: Stops an answer from skipping a decision that still waits, after a look at the history of the one you answer. <!-- on desktop --> <!-- 20261225070200-A520.md -->
- fix: Reopen brings a review back at the line you were reading. <!-- on desktop --> <!-- 20261225071939-L630.md -->
- fix: On a Mac and on Linux, the figures at the window's foot name your machine, not Windows. <!-- on desktop --> <!-- 20261225072726-L628.md -->
- fix: Opening Ruddr starts its server again, whatever ended it. <!-- on desktop --> <!-- 20261225073604-A539.md -->
- fix: Ruddr put in the Trash stops running, and keeps your data for the next time. <!-- on macOS --> <!-- 20261225073604-A539.md -->
- fix: On Linux, Ruddr opens even where your system can't load its icons. <!-- on linux --> <!-- 20261225073944-L632.md -->
- fix: On Linux, opening Ruddr while it's running brings its window forward, in place of a second one. <!-- on linux --> <!-- 20261225074829-L626.md -->
- fix: In a narrow window, what the foot says no longer pushes its figures out. <!-- on desktop --> <!-- 20261225074905-L629.md -->
- fix: An agent's ✅ and ❌ are drawn in colour, as everywhere else on your system. <!-- 20261225080725-L631.md -->
- fix: Ctrl+Shift+` opens a terminal on a Mac and on Linux too. <!-- on desktop --> <!-- 20261225083109-L636.md -->
- fix: Ctrl+/ opens Keys from a Brazilian keyboard's own / key. <!-- on desktop --> <!-- 20261225083109-L636.md -->

## 1.1.0-44
<!-- at 954dafa9 -->

- perf: Your chats show sooner after Ruddr restarts. <!-- 20261224190952-S713.md -->
- perf: The app stays light while many agents work. <!-- 20261224191000-A507.md -->
- fix: Ruddr's first start goes on from where it stopped when you open it again. <!-- on desktop --> <!-- 20261224211338-A523.md -->
- feat: Ruddr turns on what it needs in an older Ubuntu of yours, by your click. <!-- on windows --> <!-- 20261224212713-A510.md -->
- fix: A chat you hand to an agent you never used here starts on the model and effort you pick. <!-- 20261225002711-A526.md -->
- fix: A pick on the card of a chat that the server refuses says why at the foot of the card. <!-- 20261225002711-A526.md -->
- fix: A new Antigravity chat keeps an effort you pick with no model. <!-- 20261225002711-A526.md -->
- fix: A file open beside a chat has the whole panel, its tree behind a button. <!-- on desktop --> <!-- 20261225003202-L623.md -->

## 1.1.0-43
<!-- at 0dd1bad1 -->

- fix: An agent that's slow to start says Starting… with its time, in place of a stop after 20 seconds. <!-- 20261224135451-A487.md -->
- fix: A unit is no longer sent back as not applying when git was busy with another worktree <!-- 20261224162829-S703.md -->
- perf: A pull request's review opens at once, and its code comes in as it's read. <!-- 20261224163144-S712.md -->
- fix: An agent you signed in again goes on where it stopped, however slowly it starts. <!-- 20261224173615-S701.md -->
- fix: An agent's fix comes into the review by itself once none of your notes is open in front of you, and a narrow review keeps its name. <!-- 20261224192359-A513.md -->
- feat: A message you send with no connection goes by itself once it's back. <!-- 20261224194131-A515.md -->
- fix: Whatever you send in a short gap of the connection, or as the server restarts, goes once it's back, not at the next drop. <!-- 20261224194131-A515.md -->
- perf: A project with hundreds of open PRs stays up to date without using up GitHub's hourly limit. <!-- 20261224194249-S720.md -->
- perf: A chat's older messages show sooner as you scroll up. <!-- 20261224195305-S727.md -->
- feat: A pause stops every agent within a minute, each at the step it's on, and it resumes from there. <!-- 20261224200822-S699.md -->
- perf: Ruddr answers sooner on a PC with many programs running. <!-- 20261224210934-S726.md -->
- fix: Ruddr's server restarts in a second while it's backing up too, no longer a minute and a half. <!-- 20261224235608-L613.md -->
- fix: Bring in's list stays in place as each one comes in. <!-- 20261225000548-L616.md -->
- fix: Bring in lists the sessions that aren't running too, under each repository. <!-- on phone --> <!-- 20261225000548-L616.md -->
- fix: A terminal that keeps printing shows its dot while you're away from it. <!-- 20261225000555-L621.md -->

## 1.1.0-42
<!-- at 4ca2b791 -->

- fix: The phone's screens hold when your phone's text is larger. <!-- on phone --> <!-- 20261224161811-A496.md -->
- feat: A decision's thread looks like every other: your words plain, what they're on and when over them. <!-- 20261224192448-A516.md -->
- fix: A note on a file's last lines opens whole in sight. <!-- 20261224231134-L617.md -->
- fix: New project takes the folder you typed, and its field takes your keys as it opens. <!-- 20261224232327-L615.md -->
- fix: An agent that gets its chat back is told which of its own commands ended as it left. <!-- 20261224233742-S717.md -->

## 1.1.0-41
<!-- at fed110c2 -->

- fix: A chat's next agent is told which running commands ended as the chat moved. <!-- 20261224150037-S707.md -->
- fix: A message you sent while its agent worked stands under the reply before it, where it stood above it until you opened the chat again. <!-- 20261224195508-A514.md -->
- fix: Sending a message while you read further up a chat takes you to its end, where your message stands. <!-- 20261224195508-A514.md -->

## 1.1.0-40
<!-- at f0b826fd -->

- fix: Post and your reviews no longer wait when Ruddr has used up only the other of GitHub's two hourly limits. <!-- 20261224190745-S724.md -->
- fix: A decision's Built in names the newest commit that built it. <!-- 20261224213303-L611.md -->

## 1.1.0-39
<!-- at a043349e -->

- fix: Deny works again on Claude's own question about a tool. <!-- 20261224180636-S716.md -->
- fix: Says that Claude lost its connection after 3 minutes, where the newest Claude read as working for an hour. <!-- 20261224180636-S716.md -->
- fix: A new chat runs at the effort its card shows, which starts at the one you saved for your default model in Claude. <!-- 20261224180636-S716.md -->
- fix: Asks for the restart that finishes WSL's install on Windows 10, where Ruddr said that WSL couldn't start. <!-- on windows --> <!-- 20261224181010-A508.md -->
- fix: Tells you that your PC's virtualization is off before it downloads Ubuntu, whatever letters your Windows name has. <!-- on windows --> <!-- 20261224181010-A508.md -->
- fix: Installs WSL where Windows' old one is on, where Ruddr said that WSL couldn't be installed. <!-- on windows --> <!-- 20261224181010-A508.md -->
- fix: Tells you to update Windows first, where yours is too old to install WSL. <!-- on windows --> <!-- 20261224181010-A508.md -->
- fix: Installs Ubuntu as WSL's version 2 on an older Windows whose default is 1, where Ruddr said that Ubuntu's systemd didn't start. <!-- on windows --> <!-- 20261224181010-A508.md -->
- fix: Asks you to restart your PC where Windows installs no WSL until it starts again, where Ruddr said that the installer had failed. <!-- on windows --> <!-- 20261224181010-A508.md -->
- fix: Asks you to restart your PC where WSL turned a part of Windows on before Ubuntu goes in, where Ruddr said that WSL couldn't be installed. <!-- on windows --> <!-- 20261224181010-A508.md -->
- feat: The agent that runs a team can move a member's tests on GitHub ahead of the others. <!-- 20261224201226-S722.md -->
- fix: A decision you answer with no connection says your answer is on its way, never that its agent has it <!-- 20261224202521-L607.md -->
- fix: An option you pick in a page's question on the phone stays whole in sight as the button to answer opens under it <!-- 20261224202521-L607.md -->
- fix: An agent started on an issue closes it with its pull request. <!-- 20261224211123-L593.md -->
- fix: An issue you open stands in the middle of its view. <!-- on desktop --> <!-- 20261224213640-L612.md -->
- feat: Dropping a unit that others leave work to asks what becomes of that work, and those units land with no new round. <!-- 20261224213703-S721.md -->

## 1.1.0-38
<!-- at c130ca54 -->

- fix: Words that couldn't be sent always say why, in a new thread and on a file too. <!-- 20261224163000-A499.md -->

## 1.1.0-37
<!-- at f053e43d -->

- feat: What you haven't posted on GitHub stands in a tab of its project's PRs and issues. <!-- 20261224150201-A398.md -->
- fix: A new chat's first message and its row stay in their place as its agent starts. <!-- 20261224193142-L602.md -->
- fix: A chat's row says what its agent does right after you allow a command. <!-- 20261224193955-L603.md -->
- fix: The first message of a thread, the one you answered, no longer shows as new <!-- 20261224201847-L606.md -->
- fix: Find in a project's work and issues reads a title without its backticks <!-- 20261224210845-L591.md -->

## 1.1.0-36
<!-- at b6f7bdb4 -->

- feat: An issue opened takes your notes on its words in its margin, as a page's: select words, or Ctrl+click a paragraph, and Note opens a thread there for your agent, here only; with no agent yet, your first note asks who answers in Start's sheet. Start or its chat stands in its head, its box turns to Note with Draft reply, ▷ on its glance starts it, and what you wrote and didn't post waits on all your devices. <!-- 20261224084109-A429.md -->
- fix: Ask an agent's sheet stands whole from a row near the window's foot, over its button. <!-- 20261224084109-A429.md -->
- fix: Pause all stops every agent: nothing new reaches one that's pausing, and a command left running no longer holds it up. <!-- 20261224105828-S685.md -->
- fix: A chat whose move to another agent failed goes back to the first one with nothing of the other's failure. <!-- 20261224105828-S685.md -->
- fix: Pause all stops every agent, one that was just starting or coming back too. <!-- 20261224142629-S696.md -->
- fix: A chat you're reading on your computer no longer shows as new on your phone, nor the other way round. <!-- 20261224185617-A512.md -->
- fix: A chat named after your message no longer ends in a full stop. <!-- 20261224201008-L605.md -->
- fix: A team's chat no longer shows an empty bar under its name before its agent has written where things stand. <!-- 20261224201918-L608.md -->
- feat: On the phone, a page says that your notes wait to be sent, and sends them from there. <!-- on phone --> <!-- 20261224201918-L608.md -->

## 1.1.0-35
<!-- at 14e7a026 -->

- fix: An agent that's slow to start is no longer called stopped. <!-- 20261224103227-S677.md -->
- fix: A long team's list under the chat's head scrolls, where it took the thread's room. <!-- on desktop --> <!-- 20261224182743-L599.md -->
- feat: A project's pull requests say when GitHub is out of reach, and as of when they stand. <!-- 20261224184947-L584.md -->
- fix: A chat's row says its newest message after its session changed while Ruddr was away. <!-- 20261224191101-S725.md -->

## 1.1.0-34
<!-- at d2877ccf -->

- perf: A new commit in a large review shows at once, and what you were reading stays where it was. <!-- 20261224022601-A475.md -->
- feat: A project's issues follow the repository you pick for its PRs, and the pick is in their head too. <!-- 20261224145331-A493.md -->
- fix: A project whose folder holds your fork and its source shows the source's pull requests, where it showed your fork's. <!-- 20261224145331-A493.md -->
- fix: On the phone, a decision says its version and what it was built in. <!-- 20261224161204-A503.md -->
- fix: On the phone, a file's notes scroll in the same sheet as a page's, so none is out of reach, and a page's thread there says On its way while your Resolve is. <!-- on phone --> <!-- 20261224163921-A498.md -->
- feat: The threads beside a file have Open, Resolved and All, and count the open ones, as a page's do. <!-- on desktop --> <!-- 20261224163921-A498.md -->
- fix: A note on a file that didn't go now says why, as a page's does. <!-- 20261224163921-A498.md -->
- feat: On the phone, a project's Overview says all an agent is on, and when a stopped one goes on. <!-- 20261224164728-A505.md -->

## 1.1.0-33
<!-- at 022a550c -->

- fix: A chat at rest reads as resting, and its next unit comes, on a computer whose clock steps back. <!-- 20261224031705-S674.md -->
- fix: Waits for you to answer your own Ubuntu's questions, however long you take, where Ruddr set itself up in it after 3 minutes. <!-- on windows --> <!-- 20261224165612-A506.md -->
- perf: After a restart, the chat you have open and your clicks answer sooner. <!-- 20261224173539-S715.md -->

## 1.1.0-32
<!-- at bfc16d31 -->

- fix: Keeps WSL's own welcome window from opening over Ruddr as Ruddr installs WSL. <!-- on windows --> <!-- 20261224110026-A466.md -->
- fix: Waits until the WSL you put in from a terminal is whole, where Ruddr said that WSL couldn't start. <!-- on windows --> <!-- 20261224110026-A466.md -->
- fix: Goes on by itself once you've answered the questions of the Ubuntu that Install WSL opens, where Ruddr waited until you closed its window. <!-- on windows --> <!-- 20261224110026-A466.md -->
- perf: A project's PRs show at once as you open them, after an update too. <!-- 20261224152045-S672.md -->

## 1.1.0-31
<!-- at 3e665497 -->

- feat: A PR's review shows its checks, what failed first. <!-- 20261224120926-A488.md -->
- feat: Ruddr opens where you left it, with the chat and the panel you had open. <!-- on desktop --> <!-- 20261224134306-A490.md -->
- fix: On your phone, a team's sheet says what each member is on, as the desktop does. <!-- on phone --> <!-- 20261224135851-L578.md -->
- fix: In This PC, a working agent's ring is no longer cut at its left. <!-- 20261224141155-L567.md -->
- feat: A routine can start its chat fresh at each run, when the agent you asked sets it so. <!-- 20261224142627-S705.md -->
- perf: Ruddr answers faster while a big team works. <!-- 20261224161105-S711.md -->
- feat: A whole file, commit or unit is marked reviewed in one tap on the phone too, and taken back the same way. <!-- 20261224161917-A504.md -->
- fix: In a narrower window, a project's Overview still says when a stopped agent goes on. <!-- 20261224163931-L592.md -->
- perf: Bring in opens sooner, and Ruddr reads each session's start once. <!-- 20261224165858-L594.md -->
- fix: Ruddr no longer uses the processor while nobody is at its window. <!-- 20261224170420-L596.md -->

## 1.1.0-30
<!-- at 55b496bd -->

- fix: A PC with an ARM processor hears at once that Ruddr's server doesn't run there yet. <!-- on windows --> <!-- 20261224143320-A495.md -->
- fix: Changes a chat's model at once when it had no turn since it started fresh or last compacted, instead of compacting it again first. <!-- 20261224143727-S695.md -->
- fix: A long chat's pages and work no longer wait for minutes while its agent writes. <!-- 20261224160414-L588.md -->
- perf: Ruddr answers sooner in its first seconds after a restart. <!-- 20261224160859-L589.md -->

## 1.1.0-29
<!-- at 5c548c7e -->

- fix: On Linux, only your click opens a page in your browser. <!-- on linux --> <!-- 20261224143856-A491.md -->
- fix: Code in a pull request's title is drawn as code, as in an issue's. <!-- 20261224155244-L587.md -->

## 1.1.0-28
<!-- at ed41c535 -->

- feat: The PRs' head names the repository it reads, and opens the source of your fork or your fork. <!-- 20261224042816-A471.md -->
- fix: Another agent's message that waited through a restart no longer shows as yours. <!-- 20261224052441-S684.md -->
- feat: A project's Overview says what each agent runs on, what it's on, and for how long. <!-- 20261224075743-A480.md -->
- fix: Keeps a chat's routines or terminals as they stood while their sheet goes down, with no list fading in and no tab leaving first. <!-- on phone --> <!-- 20261224145338-L577.md -->
- fix: A chat started on an issue or a pull request is named without its title's backticks. <!-- 20261224150603-L583.md -->

## 1.1.0-27
<!-- at d13298b3 -->

- feat: A project on GitHub has its issues in a view of their own: what's new since you last looked stands first, each says who spoke last, Find reads their comments too, and Start gives one to a chat. <!-- 20261223051103-A400.md -->
- fix: A review keeps each reset of its branch in its history, whatever lands right after. <!-- 20261224094220-S691.md -->
- fix: A decision built in another repository of yours reads Built once its commits are on that repository's main. <!-- 20261224132948-S702.md -->
- fix: A subscription added as Ruddr starts is read at once. <!-- 20261224134304-L576.md -->
- fix: On Ubuntu, the command that lets Ruddr draw pages stands on one line. <!-- on linux --> <!-- 20261224143421-L581.md -->

## 1.1.0-26
<!-- at fea3f350 -->

- feat: Moves a chat to another agent: pick Codex on a chat Claude had, and your next message goes to it, told where to read what was said. <!-- 20261224032627-S656.md -->
- fix: Signed in with no plan, the R says whose account it is <!-- on desktop --> <!-- 20261224105356-S678.md -->

## 1.1.0-25
<!-- at e942f51c -->

- feat: A chat's routines stand behind the clock in its head, each with its next run and a switch. <!-- 20261224042637-A477.md -->
- feat: What a project's agents do by themselves stands first in its Overview. <!-- 20261224045500-A478.md -->
- feat: Ask an agent for something at a time that comes back, and it sets a routine. <!-- 20261224050821-S682.md -->
- feat: A chat's menu is six rows, and starts a thread, a page or a terminal from one. <!-- 20261224052321-A479.md -->
- feat: Pause asks before it stops an agent at work. <!-- 20261224052321-A479.md -->
- fix: An agent that waited on a command goes on after a pause or a restart, told that the command ended with it. <!-- 20261224082944-S683.md -->
- fix: A chat no longer reads working at rest after a resume, when a command of its had ended with its terminal. <!-- 20261224082944-S683.md -->
- perf: Runs `ruddr unit try` as soon as GitHub has room for it, a review's first, and says how many go before it. <!-- 20261224091210-S692.md -->
- fix: Lands a pull request only once its whole CI run ended, never in the moment before GitHub lists its tests. <!-- 20261224091210-S692.md -->
- feat: On Linux, pages and sites open inside Ruddr, with your notes on them. <!-- 20261224093105-A485.md -->
- fix: Two messages from agents that went in as one show as theirs, never as yours. <!-- 20261224113409-S697.md -->
- fix: A review's History counts each commit's files right. <!-- 20261224115530-S690.md -->
- feat: A first start lets you take another agent than the one already on your computer. <!-- 20261224120334-L559.md -->
- fix: A GitHub thread's lines and its buttons all fit in a narrow panel. <!-- 20261224120749-L551.md -->
- fix: A comment that comes in while you read an issue's foot no longer stays new. <!-- 20261224130615-L572.md -->

## 1.1.0-24
<!-- at 4018d87d -->

- perf: Coming back to your phone reads only the chats that changed. <!-- 20261223165319-A460.md -->

## 1.1.0-23
<!-- at 90c2eb0a -->

- fix: A message you send as Ruddr restarts still starts its agent. <!-- 20261223201912-S662.md -->
- perf: In a review of thousands of files, a mark or a note shows at once. <!-- 20261223205745-A462.md -->
- perf: In a review of thousands of files, an agent's answer shows at once. <!-- 20261223215037-A464.md -->
- fix: A first start that can't start hc's core says why the first time. <!-- 20261224080716-L554.md -->
- perf: Claude no longer drafts a next message that Ruddr doesn't show. <!-- 20261224093127-S680.md -->
- fix: An issue left open while you're away keeps its new comments new. <!-- 20261224093326-L562.md -->
- feat: A member hands in any of its units once it's finished, whichever it has in hand. <!-- 20261224094607-S688.md -->
- fix: A PR you open from its row starts on its conversation, and Ask an agent shows the whole line that goes with your notes. <!-- on desktop --> <!-- 20261224103821-L565.md -->
- fix: Star Ruddr leaves the R's menu when you've starred it on GitHub yourself. <!-- 20261224103823-L564.md -->

## 1.1.0-22
<!-- at 6370138e -->

- fix: Makes a Codex or Antigravity chat at its limit wait and go on as a Claude chat does, its line naming the window that ran out and Providers showing that window out until it resets. <!-- 20261223160149-S640.md -->
- fix: A thread you start or resolve, and a new chat's first message, go again by themselves when their answer is lost on the way, and the server takes each once. <!-- 20261223215504-A445.md -->
- fix: Two threads started with the same words, or a new chat beside another device's with the same face, each stand in their own place as the server tells them, where one could take the other's. <!-- 20261223215504-A445.md -->
- fix: The window you set for Claude's compaction reaches the chats already running, and each says the one it runs with. <!-- 20261224000836-S596.md -->
- fix: A coordinator's chat no longer lists each of its agents' pauses. <!-- 20261224073901-A482.md -->
- fix: In Pause all's sheet, the first agent's ring is whole. <!-- 20261224073901-A482.md -->
- fix: Prevents `ruddr unit commit`, called as a land moves your branch, from taking back what that land brought. <!-- 20261224084138-S689.md -->
- fix: A video in a page plays on from where you click on its bar. <!-- 20261224093918-L557.md -->
- fix: A link to your local app opens its page again in place of a second tab. <!-- 20261224094121-L552.md -->

## 1.1.0-21
<!-- at d73535d1 -->

- fix: Keeps going from Chats to a large project smooth, and stops its faces freezing each time you come back to it. <!-- 20261223051612-A421.md -->
- perf: Answers `ruddr review open` as soon as the review is written, whatever its size, before it is read. <!-- 20261223100157-S606.md -->
- perf: Keeps answering while a large review is read, and keeps less of it in memory. <!-- 20261223100157-S606.md -->
- fix: Two calls pushed to an iPhone at once each keep their notification until you answer that one. <!-- 20261223203508-S564.md -->
- fix: A new project's Overview, and Code with no changes, say so in the middle. <!-- 20261224035440-L550.md -->
- fix: Start fresh keeps a chat's name, where you never gave it one too. <!-- 20261224052311-L553.md -->
- fix: Waits for another land's merge to reach the branch here, and brings in what someone else pushed to it, when a unit lands by pull request, instead of failing the land as the branch is behind its remote. <!-- 20261224075120-S687.md -->
- feat: On a phone that has never paired, Ruddr says where to get it for your PC. <!-- on phone --> <!-- 20261224082733-L556.md -->

## 1.1.0-20
<!-- at 0d7bb527 -->

- feat: Antigravity's card has Helium beside Hydrogen. <!-- 20261223031949-L521.md -->
- feat: Downloads a Mac's next version by itself, and turns Reopen gold once it's there: a click installs it and opens it where you were, and quitting installs it too. <!-- 20261223053910-A409.md -->
- fix: A reply that comes while you're away stays unread, and its notification stays on your phone, whatever Ruddr was showing on your computer. <!-- 20261223123259-A450.md -->
- fix: Prevents a new message from joining one still in Claude's box after a Send again was refused. <!-- 20261223190115-S660.md -->
- perf: Makes going to Projects smooth from the first time, on a project with hundreds of pages. <!-- 20261223214610-A440.md -->
- feat: Installs WSL for you on a PC that has none, behind one permission of Windows'. <!-- on windows --> <!-- 20261223224024-A465.md -->
- feat: Your ended plan says the day it ended. <!-- on desktop --> <!-- 20261224011655-A457.md -->
- fix: R's menu shows the plan you bought, which it had stopped reading. <!-- on desktop --> <!-- 20261224011655-A457.md -->
- fix: A declined card's toast says the charge will be tried again, and names no seller. <!-- on desktop --> <!-- 20261224011655-A457.md -->

## 1.1.0-19
<!-- at 1fbd6439 -->

- feat: Opens a page's localhost links on an iPhone at your PC's localhost, through Ruddr's server, as on Android, and says why below iOS 17, which can't. <!-- 20261221130231-S552.md -->
- perf: A commit's changes in a large review show at once. <!-- 20261223182841-S625.md -->

## 1.1.0-18
<!-- at 4c42c93a -->

- feat: Names a call's chat, kind and title in its iPhone notification before Ruddr opens, as Android's does, with the words sealed in its push so Ruddr's relay reads none of them. <!-- 20261221170228-S557.md -->
- fix: Cuts a call's long title between whole characters, so an emoji where its notification cuts it never shows broken. <!-- 20261221170228-S557.md -->
- fix: Your phone no longer asks for Anywhere again and again once it's been refused. <!-- 20261223133221-A441.md -->
- feat: Codex runs on more than one ChatGPT login, added from Providers. <!-- 20261223182421-A449.md -->

## 1.1.0-17
<!-- at 1de95e4d -->

- perf: Lands a team's pull requests in a row: each opens on top of those ahead of it that share a part with it, so its CI runs once and none waits for the one before to merge. `prs_at_once` in `team.yaml` says how many run their CI at once, 2 unless named. <!-- 20261224020334-S670.md -->

## 1.1.0-16
<!-- at 7c115f2f -->

- feat: A chat started on a model's short name, as Opus, moves to its newest version by itself at its next rest, for every agent <!-- 20261222031644-S568.md -->
- fix: A permission whose hook came late no longer leaves a second line, or calls you twice. <!-- 20261223183550-S657.md -->
- fix: Prevents a message sent to an agent at work from answering a permission the agent asks for at that moment: it waits, shown as waiting, and goes in once the permission is over. <!-- 20261223201737-S661.md -->
- feat: A project's PRs are on your phone too: its lanes, a PR's review at a tap, and Ask an agent. <!-- 20261224012635-A472.md -->
- fix: After a restart of Windows, Ruddr comes back by itself even where WSL is slow to start. <!-- on windows --> <!-- 20261224050815-A481.md -->

## 1.1.0-15
<!-- at 046d6e68 -->

- feat: A coordinator can list its project's sessions and bring them in on your ask, from Orca, herdr or a terminal, as chats of their own or as its members <!-- 20261222162956-S565.md -->
- feat: Downloads for a Mac as one disk image, and installs itself into Applications when you open it from anywhere else. <!-- 20261223010337-A408.md -->

## 1.1.0-14
<!-- at 16eac369 -->

- feat: Calls you with macOS's own notifications on a Mac while another app is in front, a click on one opening what it's about, once you allow them as the first one comes. <!-- 20261222102041-A405.md -->
- feat: Calls you with the desktop's own notifications on Linux while another app is in front, a click on one opening what it's about. <!-- 20261222102041-A405.md -->
- feat: Sends your calls to your phone when a Mac or a Linux PC is locked, or has had no input for 5 minutes, with Ruddr in front on it. <!-- 20261222102041-A405.md -->
- fix: Takes a notification away as soon as you answer on another device while Ruddr's window is minimized or closed, not once the window is back. <!-- 20261222102041-A405.md -->
- fix: Takes a notification away once you read its reply or its finished turn on another device, or hand its decision back with a note, not only once it's settled. <!-- 20261222102041-A405.md -->
- fix: Keeps a reply on a decision unread, and its notification up, while the decision is open in a window behind another app. <!-- 20261222102041-A405.md -->
- feat: A PR's row opens its review for you alone, and Ask an agent sends it to one of the project's chats or to a new reviewer, without leaving the list. <!-- 20261222143256-A392.md -->
- fix: Sign in on a first start, clicked again after Cancel, opens your agent's sign-in, where the server answered that the one you cancelled still waited, or nothing opened. <!-- 20261223172425-A459.md -->
- fix: Try again, after your agent's install failed on a first start, says Installing… on its tile at once, where the tiles stood plain and clickable until the server told it. <!-- 20261223172425-A459.md -->
- fix: Ruddr's stop on a first start says Setting up Ruddr while hc's core starts after Ruddr installed hc, where for a moment it said hc's core couldn't start, with Try again. <!-- 20261223172425-A459.md -->
- fix: A first start on Windows starts your WSL itself when it's stopped, as WSL stops when idle, and goes on to your agent, where it waited for Start the WSL; a WSL that won't start says why at Setting up Ruddr, with Try again. <!-- 20261223172425-A459.md -->

## 1.1.0-13
<!-- at 31bbea6a -->

- feat: Anywhere is offered behind the R, with its price and 7 days free. <!-- on desktop --> <!-- 20261223103205-A438.md -->
- fix: A declined card's toast says Creem tries it again, as Creem sells Ruddr now. <!-- on desktop --> <!-- 20261223103205-A438.md -->
- fix: A role that turns off a Codex feature that's gone still starts its agent. <!-- 20261223180256-S631.md -->
- fix: A project's empty Decisions, Pages, Notes and Terminals say so in the middle, where a line stood at the top. <!-- 20261224014652-A474.md -->

## 1.1.0-12
<!-- at 0d07a1b8 -->

- feat: Opens the issue a PR closes at a glance over its lane, from a click on its badge or its card: its post and comments as a thread, GitHub's door, and a box whose reply waits as a draft until Post reply sends it. <!-- 20261221230941-A397.md -->
- feat: Try a demo opens the whole app on made-up projects on your computer too. <!-- 20261222173957-A402.md -->
- feat: Opens an issue in its list's place with ⤢ on its glance, reading as a PR's Conversation, at its top the first time and then at the first comment new to you, with the review's box at its foot and your agent's draft on Your reply's card, its face beside its name. <!-- 20261222221711-A432.md -->
- fix: Shows at once, on a connected phone you unpair, that it's unpaired, instead of a lost connection at times. <!-- 20261223234035-S667.md -->
- fix: A project with no open PRs says so, where its list stood blank. <!-- 20261224002341-A470.md -->
- fix: A decision changed since you read it says so once at its top, where its title and its text each said it. <!-- 20261224011310-L546.md -->

## 1.1.0-11
<!-- at 7f20aabe -->

- fix: Coming back to Chats, the chat you have open stands where you left it. <!-- 20261223183742-L530.md -->

## 1.1.0-10
<!-- at 476afaf6 -->

- fix: Your answer with a picture in a thread stays in the thread, and no longer shows in the chat too <!-- 20261222151507-L510.md -->
- feat: Downloads the Microsoft Store's next version of Ruddr by itself on Windows, then turns Reopen gold, which installs it and opens it where you were. <!-- 20261223033759-A456.md -->
- perf: Your team's `ruddr unit` calls answer at once while another unit lands, is dropped or its coordinator's chat is deleted, where they waited for git, the briefs and the roles to be read <!-- 20261223135215-S613.md -->
- fix: A land refused in words that hold a NUL tells its coordinator why, where it stopped with no word <!-- 20261223135215-S613.md -->
- feat: Ruddr asks you once for a star on GitHub, from your second day, and never again once you close it. <!-- 20261223144012-A452.md -->
- fix: Keys names Ctrl+S, which saves a page you edit <!-- 20261223183801-L529.md -->
- fix: On your phone, Reset now and Delete ask at the middle of the screen, like everything that can't be undone. <!-- 20261223200811-L538.md -->

## 1.1.0-9
<!-- at 65b27e58 -->

- feat: Installs Ruddr on Linux with one command, `curl -fsSL https://ruddr.sh/install.sh | sh`, and downloads its next versions by itself, for Reopen to open. <!-- 20261222074308-S585.md -->
- feat: Opening Providers looks again at a subscription that ran out, so one you reset yourself shows at once <!-- 20261223205615-S663.md -->

## 1.1.0-8
<!-- at 2c705dda -->

- fix: Home and pairing fit a narrow phone with its largest text <!-- 20261222192153-L513.md -->
- feat: Runs Codex on more than one ChatGPT login, each added from Providers, so a chat whose week runs out goes on with a login that has room. <!-- 20261223111236-S572.md -->
- fix: Ruddr sees again when a subscription that ran out has room, such as one you reset yourself. <!-- 20261223195947-S664.md -->

## 1.1.0-7
<!-- at e371a1d1 -->

- fix: An agent goes by its chat's name in every thread, row and list: one with a team no longer shows as coordinator <!-- 20261223193540-L539.md -->

## 1.1.0-6
<!-- at d48a7779 -->

- feat: Opens Pair a phone on its QR code in Ruddr from the Microsoft Store on Windows, with nothing to allow first and nothing asked again after an update. <!-- 20261223094930-A410.md -->

## 1.1.0-5
<!-- at a293421a -->

- fix: A rename, a pause, a pick, Archive, Delete and an Allow show on the chat's row as you press them. <!-- 20261223111711-A426.md -->
- fix: A message you send can no longer answer a permission that Claude asks for at the same moment. <!-- 20261223163015-S653.md -->
- fix: A Deny on Antigravity or Grok can no longer press Enter while the dialog is still up, which would choose its Yes. <!-- 20261223163015-S653.md -->

## 1.1.0-4
<!-- at 55d5347c -->

- feat: Adds a project's PRs view, after Notes, for a project on GitHub: its Collaborators and Community lanes with how many each holds, its pinned first, then your move, then the rest oldest first, each row with its author's face, its tag, its review load, its CI and its age, the issues it closes as badges whose card shows on hover, and dependabot's upgrades and the drafts folded at its end, a pinned one kept at the top, with CI, then the review load, then part of Whose move giving way to the title in a narrow window. <!-- 20261221032147-A381.md -->
- feat: Adds the Collaborators list to a project's PRs view, opened from its head: GitHub's members by how many PRs each has open and the logins you added, dependabot from the start, Add a login… moving a login's PRs to Collaborators, and each login's ✕ taking it off the list, its PRs to Community. <!-- 20261221084449-A385.md -->
- feat: Fits a project's PRs head into a narrow window as Code's does, its Collaborators list turning to its icon, then its lanes' switch moving to a row of its own over the lane. <!-- 20261221084449-A385.md -->
- feat: Shows Running over how many of a PR's checks are done in its CI while they still run and none has failed. <!-- 20261221084449-A385.md -->
- feat: Parts a PRs lane's pinned rows from the rest with a hairline. <!-- 20261221084449-A385.md -->
- feat: Reads each project's PRs view from GitHub, as your gh login, as it opens and every minute while it's open: whose move each PR is, its lane by its author's association and your Collaborators list, its review load, its CI, a check still running included, the issues it closes and your review pending, with your pins, in the order you pinned them, and your Collaborators list kept the same on every device. <!-- 20261221112954-S556.md -->
- feat: Sets apart as generated, in a review and in a PR's row, each file a repository's `.gitattributes` marks `linguist-generated`, as GitHub does. <!-- 20261221112954-S556.md -->
- fix: The Collaborators list shows a member's ✕ only on the row you point at <!-- 20261221224907-L490.md -->
- feat: A coordinator can give a unit its base after adding it, with `ruddr unit move <unit> --over <unit>`. <!-- 20261223024021-L519.md -->

## 1.1.0-3
<!-- at ffe9ad4c -->

- feat: Unpairs one phone, from Pair a phone's list of your phones on your PC, or from Machine on the phone, while the others stay paired. <!-- 20261222034404-S574.md -->

## 1.0.1-2
<!-- at c5b766fa -->

- fix: A Claude or Codex chat starts at once in a folder that agent hasn't seen, without stopping at its trust question. <!-- 20261223003225-S604.md -->
- fix: Shows an agent that says nothing for 20 seconds as it resumes or starts fresh as stopped, with its screen, instead of starting for good. <!-- 20261223003225-S604.md -->
- fix: A chat in your home folder no longer trusts every folder in it for Claude. <!-- 20261223071320-S612.md -->
- perf: A chat you open as Ruddr starts comes ahead of the others, so it's there sooner on a slow network. <!-- 20261223142351-A455.md -->

## 1.0.1-1
<!-- at ae50b9f0 -->

- fix: Holding Ctrl names each chat's model only while the pointer is over the list, so a shortcut no longer changes the list as you type. <!-- 20261223132232-L532.md -->
- fix: On Windows, your agents and your phone's way in stay up with no terminal open, after a restart too. <!-- 20261223142413-S644.md -->

## 1.0.0
<!-- at f71a9503 -->
<!-- released 2026-12-23T15:10:30Z -->

- feat: Lets your agents work in silence. They reach you with a decision to take, a page to approve or a blocker to lift, and a gold count marks the chat that needs you.
- feat: Brings each question with its options side by side, pictured when there's something to see, for you to answer with a click, at your desk or on your phone.
- feat: Shows designs, plans and reports as pages. Pin a note on anything you see, and its agent answers in the note's thread.
- feat: Runs Claude Code, Codex, Antigravity CLI and Grok Build as you would: signed in as you, on your own plans with their makers.
- feat: Brings your agents back where they stopped after a crash, a restart or a lost connection, and goes on with your next subscription when one reaches its limit.
- feat: Turns a chat into a team when the work needs more hands: one agent builds, another reviews, each on the agent you pick.
- feat: Opens a chat's branch or a pull request beside the chat, where a note on a line goes to the agent that wrote it.
- feat: Reaches your computer from your phone on your own Wi-Fi or Tailscale, encrypted end to end, with no account.
- feat: Reaches it from anywhere, and calls you when something waits, with the Anywhere plan.

## 0.326.1
<!-- at f71a9503 -->

- fix: A page you leave while it loads no longer shows as failed when you come back. <!-- 20261223090840-A436.md -->
- fix: Ruddr's server no longer stops when your system runs out of file watchers. <!-- 20261223115623-S601.md -->
- fix: Your phone finds your computer through Anywhere after ruddr.sh was out of reach while it started. <!-- 20261223120541-S633.md -->

## 0.326.0
<!-- at d879dcd3 -->

- fix: Ruddr's download no longer carries the piece that reads Grok's conversations: your machine fetches it once, if you have Grok <!-- 20261222065817-S575.md -->
- feat: Lists what Ruddr is made with, each with its licence, from Changes' head. <!-- 20261222151722-A412.md -->
- fix: Scrolls what a golden Reopen brings when it's more than the window has room for, where its last changes were cut off. <!-- 20261222155227-A411.md -->
- perf: A page scrolls as smoothly under a thread's sheet as under any other. <!-- 20261223035823-A428.md -->
- perf: Your phone's first opening takes 1 MB less, since no chat is sent twice. <!-- 20261223042418-S614.md -->
- perf: On a slow network your chats are all there sooner. <!-- 20261223042926-S617.md -->
- fix: A phone you've just paired reaches your PC from another network at its first try. <!-- 20261223082718-S610.md -->

## 0.325.0
<!-- at 1fa0114a -->

- feat: Reports an agent's answer to Ruddr's makers from Send feedback, with no account, on your PC and your phone. <!-- 20261222155206-A403.md -->
- fix: What you do shows as you do it: a new chat, a message, a reply in a thread, an answer. <!-- 20261222231835-A425.md -->

## 0.324.3
<!-- at 57baa35a -->

- fix: Scrolling up a chat shows its messages as you go, with its long runs folded, and reads ahead of you. <!-- 20261223013820-A430.md -->
- fix: Answers at once while your team hands in, reviews and lands its work, however many units its review holds. <!-- 20261223024026-S605.md -->
- fix: When Ruddr's relay turns your PC away by mistake, your PC tries again within minutes. <!-- 20261223065337-S608.md -->
- fix: A reply in a thread, a new thread and an answer show at once, whatever else Ruddr is doing. <!-- 20261223093727-S600.md -->

## 0.324.2
<!-- at cccfc4f8 -->

- fix: Keys, with Ctrl+/, reads in Ruddr's own font. <!-- 20261223094257-A447.md -->

## 0.324.1
<!-- at ee8e05bf -->

- fix: Goes back to your Wi-Fi by itself as your phone comes home, where it stayed on Ruddr's relay. <!-- 20261223025529-A435.md -->
- fix: Your messages, replies and answers no longer wait while the team's work is being moved or landed. <!-- 20261223030716-S599.md -->

## 0.324.0
<!-- at 9cc4fd9d -->

- fix: Every run rests folded as you open a chat <!-- 20261221225314-A396.md -->
- feat: A first start goes one step at a time: Ruddr's server, your agent and its sign-in, then your first chat. <!-- 20261222061904-A401.md -->
- feat: Runs on Windows from a package, as the Microsoft Store installs it, which starts WSL after you sign in, shows the calls and keeps the app's files. <!-- 20261222075803-A406.md -->
- feat: Shows every key the app has with Ctrl+/ or Keys in the R's menu, and takes the note button off the status bar, since Ctrl+Shift+N writes a note anywhere. <!-- 20261222083935-A394.md -->
- feat: Gives the Mac's window macOS's own red, yellow and green buttons, in place of Windows' three at the right. <!-- 20261222092033-A404.md -->
- feat: Leaves Ruddr in the Dock when the red button closes its window on a Mac, with the window back as it was at a click there, and ⌘Q to quit. <!-- 20261222092033-A404.md -->
- feat: Does what your Mac's own setting says at a double click on an empty part of a head: Fill, Zoom, Minimize or nothing. <!-- 20261222092033-A404.md -->
- feat: Holding Ctrl shows each chat's agent, model and effort in the list, and a hover on an avatar names them. <!-- 20261222110519-A395.md -->
- fix: Your phone asks to send notifications once it's paired, never over the address you're typing. <!-- on phone --> <!-- 20261222140716-A415.md -->
- feat: Privacy opens Ruddr's privacy page, from Machine and from Pair with your PC <!-- 20261222155024-L498.md -->
- fix: Gives your words the whole width of a decision's box on the phone, and makes that box the same on a page as on the decision's own screen. <!-- 20261222171855-A418.md -->
- fix: Keeps a decision's box whole above its answer while you write on a page's sheet on a phone turned sideways, the page's bar and the sheet's grab giving way meanwhile. <!-- 20261222171855-A418.md -->
- fix: A right-click menu near the window's foot opens upward, whole <!-- 20261222173221-L512.md -->
- fix: Projects no longer shows the chat list's filter <!-- 20261222173221-L512.md -->
- fix: Send to an agent shows which chat your pointer is on <!-- 20261222173221-L512.md -->
- fix: Brings a sheet's content down with it as you pull it down on the phone, instead of sliding the sheet over it. <!-- 20261222175219-A419.md -->
- fix: Keeps the page where it is under your pointer as you close a test in a review, or fold away a reviewed change's removed lines. <!-- 20261222183620-A416.md -->
- fix: Takes the highlight off a test in a review as you close it. <!-- 20261222183620-A416.md -->
- fix: Shows a review's tests whole, on as many lines as they need. <!-- 20261222183620-A416.md -->
- fix: A page scrolls smoothly on the phone with a note's sheet open over it. <!-- 20261222192146-A420.md -->
- feat: Gives a decision's box the same form on the desktop as on the phone, with an arrow for your words and what answers under it. <!-- 20261222213335-A424.md -->
- fix: Keeps a settled decision's context, its options and what you chose on the phone. <!-- 20261222225759-A434.md -->
- fix: Shows on the phone all that a decision says on the desktop: what changed since you looked, when you answered and when it was settled, that its agent replied, its commits, and how many notes each option has. <!-- 20261222225759-A434.md -->
- fix: Keeps what you're reading in a decision where it is as its agent answers, settles or reopens it. <!-- 20261222225759-A434.md -->
- fix: Names what you answer with on the phone's button too, as Answer B. <!-- 20261222225759-A434.md -->
- fix: Keeps the phone's streams connecting through Anywhere's relay on a slow link, waiting the time a relayed link takes before it tries again. <!-- 20261223004107-S528.md -->
- fix: Stops a push's handler from leaving a dial of its own through Anywhere behind, which could contend with the app's for the relay. <!-- 20261223004107-S528.md -->
- feat: Keeps what's left, Tests and a review's Files, Threads and Commits in sight as you scroll its list, and says which folder you're in. <!-- 20261223014338-L520.md -->
- fix: Heads an agent's own note on a page or a review, and its reply on a decision, by the name it has everywhere else. <!-- 20261223014338-L520.md -->
- perf: A chat takes a fifth less to reach your phone. <!-- 20261223042421-S615.md -->
- fix: On a Mac, the window's lights stay in line with Ruddr's name after full screen, and a double click on the head zooms or minimizes it on macOS 26 too. <!-- 20261223083458-A442.md -->

## 0.323.1
<!-- at eeeb94fe -->

- fix: A message of yours that Claude's box still holds says Not sent on a slow machine too, never staying on its way <!-- 20261222065157-L504.md -->

## 0.323.0
<!-- at 35b74962 -->

- feat: Opens a chat's thread with a click instead of a hover, and says each one's last words, so its list no longer moves under your pointer. <!-- 20261222190739-A423.md -->

## 0.322.2
<!-- at 1a062ac9 -->

- perf: Keeps the server answering while your team hands in and lands: a review's read and a unit's show no longer read the team's whole history of lands, and adding a unit after another no longer moves those that landed. <!-- 20261223001420-S597.md -->

## 0.322.1
<!-- at 0a651e47 -->

- fix: Runs the check of a team that names its own `check:` on a checker, whatever its land touches, so its land never holds every other commit on the machine. <!-- 20261222085004-S582.md -->
- fix: Starts the check that runs in a commit's turn at once, whatever room the guard's other runs set aside, so a docs commit never waits there while holding every other commit. <!-- 20261222085004-S582.md -->
- fix: Ruddr no longer closes by itself on Windows as you leave a page that's still speaking to it. <!-- 20261222154320-A422.md -->

## 0.322.0
<!-- at 78128a13 -->

- feat: Shows Copy and Start a thread right where you let go of words you select in a chat. <!-- 20261222163156-A417.md -->
- feat: Your phone reaches your PC from any network, through Ruddr's relay when no direct way opens, on Anywhere. <!-- 20261222221725-L517.md -->

## 0.321.3
<!-- at 0ee18f68 -->

- fix: F2 puts the cursor in the rename box, so Esc cancels the rename and leaves the panel open. <!-- 20261222021015-A393.md -->

## 0.321.2
<!-- at 1049145d -->

- fix: Runs a team's lands and guarded test runs as written on a machine with systemd 258 or later, such as Ubuntu 26.04, where systemd expanded the `$` in their commands first. <!-- 20261222071655-S583.md -->

## 0.321.1
<!-- at 8ad82fb2 -->

- fix: Home's foot on the phone draws no line before CPU when no agent is on the machine <!-- 20261222000345-L499.md -->
- fix: A note's light line on the phone rises by the sheet's edge, clear of the thread's ‹ and ›, and ends on its ring <!-- 20261222000345-L499.md -->
- fix: Now's time at Next's head on the phone reads whole, Next taking the room left beside it <!-- 20261222000345-L499.md -->

## 0.321.0
<!-- at 14e53d62 -->

- feat: No PC near you? Try a demo, at the foot of Pair with your PC, opens Ruddr on made-up projects whose agents answer as they would <!-- 20261222005834-A391.md -->

## 0.320.0
<!-- at f86b1f4d -->

- feat: Pairs your phone with a Mac or a Linux PC on its own Wi-Fi or Tailscale, from Pair a phone in the R's menu. <!-- 20261221233348-S573.md -->

## 0.319.4
<!-- at f103db92 -->

- fix: A test's lines in a review's Tests show the code's colours, as its file's lines do in the code <!-- 20261221164059-A388.md -->

## 0.319.3
<!-- at b73dad80 -->

- fix: Keeps a Claude chat's history expiry date on the retention its settings name now: a change to `cleanupPeriodDays` moves it to the new period's date alone, never first to one of a period it replaced. <!-- 20261221154000-S558.md -->

## 0.319.2
<!-- at 64835156 -->

- fix: The nightly counts each file its batched run and the units' run passed whole, never as not run when a units test runs a job of its own that writes a report <!-- 20261221155756-L486.md -->

## 0.319.1
<!-- at 4afc8d08 -->

- fix: The server's PowerShell loop on Windows ends within four of its turns of its server's end, even when a server killed as it started a program leaves a copy of itself holding the loop open <!-- 20261221132705-L485.md -->

## 0.319.0
<!-- at aee011d6 -->

- feat: Keeps a closed decision's message box, and reopens the decision for its agent when you send a note there, its answer and linked commits kept. <!-- 20261221062054-A383.md -->

## 0.318.0
<!-- at 6a35e24d -->

- feat: Runs Ruddr on iPhone as on Android: it pairs with your PC by its code, shows your chats and agents' pages, and sends your messages. <!-- 20261221015615-S548.md -->
- fix: Shows your `/goal pause` in a Grok chat as yours when you pause while the server restarts or just as Ruddr starts following the session, and the pause Grok makes as its process ends as Grok's, even when its store was being rewritten then. <!-- 20261221111810-S554.md -->

## 0.317.1
<!-- at af894ef2 -->

- fix: Shows a thread's answer after a usage limit or a failed try as the agent's own words, Codex's after its limit's reset too, with Ruddr's line of the limit, its switch or its wait, or of the tries, in place of the agent's notice of them, live as well as on a reopen. <!-- 20261221015431-S549.md -->
- fix: Leaves out Claude's own "Usage limit reached · set to continue automatically" line after a limit, in the chat and its threads, where Ruddr's limit line and the switch's or the wait's say what happened. <!-- 20261221015431-S549.md -->
- fix: Never counts an API error Ruddr can't name, such as Claude's request too large, as the agent answering you: a chat's answered mark, its row's line and a thread's replies leave it out, its words still shown. <!-- 20261221015431-S549.md -->
- fix: Brings a thread from before this version in line as the server starts: a turn whose only reply was the agent's limit notice no longer counts as answered, and the limit's switch or wait line shows in it. <!-- 20261221015431-S549.md -->
- fix: Fits Code's head in a narrow window: the folder after its name gives way first, then its switch's tabs narrow, then the worktree's name ends in …, then Code's, and where even that can't hold them the switch moves to a row of its own under the head. <!-- 20261221075120-L482.md -->
- fix: A land's check the guard stops for this machine's memory, disk or drive checks again, never splitting its land nor sending its units back with findings <!-- 20261221091217-L483.md -->

## 0.317.0
<!-- at 741ae578 -->

- feat: Builds the Android app for Google Play as `sh.ruddr.app`, signed with your upload key, so your phone's Ruddr installs as a new app that you pair once. <!-- 20261221013105-A377.md -->

## 0.316.7
<!-- at 1fbee252 -->

- fix: Shows a model's own week, as Fable's, with the room its chats can start in: a subscription that reports no such week, as a token, counts its own week's room there, and none while a limit on that model holds it out, until that limit's reset. <!-- 20261221013812-A378.md -->

## 0.316.6
<!-- at 69f4c60e -->

- perf: Serves your chats as soon as the server starts again after an install, reading the reviews' and decisions' git and Bring in's lists after them, so the app hears the server again within a few seconds, not 15 to 30. <!-- 20261220171751-S545.md -->

## 0.316.5
<!-- at 33183e63 -->

- fix: Ruddr's servers no longer leave PowerShell running on Windows once they've ended. <!-- 20261220234902-S547.md -->

## 0.316.4
<!-- at b5f68c13 -->

- perf: Starts the server's git runs from a small process of its own, so a land's, a review's and the decisions' git no longer copy the whole server's memory at each run. <!-- 20261220181304-S546.md -->

## 0.316.3
<!-- at efceea6b -->

- perf: Stops the app from asking the server for its agents twice a second while a chat is open, on the desktop and the phone. <!-- 20261220172705-A376.md -->
- fix: Sends back at the generated check a land that changes a model's `.spy.yaml` or an endpoint without generating again, as a part's paths can name the files under a folder by how their names end. <!-- 20261220182843-L477.md -->

## 0.316.2
<!-- at ebf474b8 -->

- fix: Brings back a Grok chat's goal and loop as they ran after a resume or a restart, with each loop's interval, and draws each stop of its loop as a line of its own. <!-- 20261220083359-S541.md -->
- fix: Stops drawing the end of a Grok loop's spent wake as a second firing. <!-- 20261220083359-S541.md -->

## 0.316.1
<!-- at e6298b80 -->

- fix: Resumes a chat a usage limit holds as soon as Ruddr's own read of its account shows room again, before the reset its limit named, whatever brought the room back, an early reset, credits, a change of plan or Reset now, for Claude's subscriptions, Codex and Antigravity alike. <!-- 20261220015605-S539.md -->
- fix: Sends a chat started fresh while a usage limit holds it on as soon as its window reads room, a reading before the fresh start included, where it stayed interrupted and took nothing typed for it until nudged. <!-- 20261220015605-S539.md -->
- fix: A land takes a unit whose `Leaves:` line names a unit that landed since, the one that took what it left; a dropped unit, or none, is still refused <!-- 20261220140044-L474.md -->

## 0.316.0
<!-- at 0a5635b2 -->

- feat: Lets a land run the app's tests through `tool/ci/app.sh`, its batches in processes of their own, and still stop them at a first failure, run a flake again alone and run only the files that didn't pass whole. <!-- 20261220035721-S538.md -->
- feat: Offers a new chat's ◎ before its first message, for Claude and Grok, so its agent starts with the goal or the loop it sets. <!-- 20261220083937-A375.md -->
- fix: Shows a goal or a loop still waiting for its agent as its words under its line, as the agent's own copy shows it, rather than as its `/goal` or `/loop` command. <!-- 20261220083937-A375.md -->

## 0.315.2
<!-- at 22161818 -->

- fix: Draws pages and sites on the Mac in the theme you turned to with ⇧⌘L, not the system's, as Windows does. <!-- 20261220073700-A374.md -->
- fix: A loop you set in a Claude chat, from the ◎ or typed, shows as your message with its interval again, now that Claude writes its command's tags in another order <!-- 20261220103707-L473.md -->

## 0.315.1
<!-- at e25f0916 -->

- perf: Takes each decision's and page's card alone from the server, and its thread, its options' words and its commits only as you open it, a page standing as still bars till they first come and one you opened before showing as it stood at once. <!-- 20261219155501-A366.md -->

## 0.315.0
<!-- at fd103355 -->

- feat: Answers a decision on the phone on the option's screen itself: your note's field stands above the golden Answer, with no sheet to open, and keeps your words as you swipe from option to option. <!-- 20261220035440-A373.md -->

## 0.314.0
<!-- at 07729963 -->

- feat: Turns the theme with Ctrl+Shift+L on the desktop, from Auto, which follows the system, to Light, to Dark and back, the window's foot saying which for a moment, kept on the device for the next window, and pages and sites drawn in it too on Windows. <!-- 20261220040652-A371.md -->

## 0.313.1
<!-- at 0470dc4f -->

- fix: Keeps other apps' text actions, as Translate's or an assistant's, out of the menu of words you select on the phone, in a chat, the box, a field or a page. <!-- 20261220034939-A372.md -->
- fix: Puts Start a thread first in the phone's menu of words you select in a chat, before Copy, Select all and Search, and leaves Share out of the app's menus on the phone. <!-- 20261220034939-A372.md -->

## 0.313.0
<!-- at 0d54b60e -->

- feat: Goes back to the chat you had open before with Ctrl+Tab on the desktop, and held, each Tab one further back through the chats in the order you opened them, Ctrl+Shift+Tab the other way, from the box, a terminal or a page alike. <!-- 20261220034843-A370.md -->

## 0.312.1
<!-- at 593d2859 -->

- perf: Brings a chat's decisions and pages in at once as the app connects, and takes a note you send meanwhile without waiting for them. <!-- 20261219112528-S527.md -->
- fix: A land's check is no longer called lost in a restart while it still runs: its runner holds its lock until the check's exit is written <!-- 20261220070956-L471.md -->

## 0.312.0
<!-- at 6abe66f0 -->

- feat: Sets a goal or a loop for a chat's agent from the box's ◎: its chip holds the goal or the loop's interval as you write, and Send types the agent's own `/goal` or `/loop`. <!-- 20261219172036-A368.md -->
- feat: Shows a chat's goal or loop on its box's head while it lasts, with where it stands and its Clear, Pause, Resume or Stop. <!-- 20261219172036-A368.md -->

## 0.311.0
<!-- at 2b212118 -->

- perf: Runs each step of a land's check under its own guard, sized from that step's last whole runs in any land, so a 7 s project check no longer waits for a whole suite's room, and a run a land's stop cut short or a rerun of a few files never shrinks it. <!-- 20261219214254-S537.md -->
- feat: Lets a part of `team.yaml` name its own `guard:`, which its check and tests run under in place of its checker's or its project's, so only that part takes a larger cap. <!-- 20261219214254-S537.md -->

## 0.310.1
<!-- at 6b63cd2c -->

- fix: In What's new, Close and All changes stand clear of the line the changes scroll under, on the desktop and the phone <!-- 20261220033912-L470.md -->

## 0.310.0
<!-- at 23e52ba2 -->

- feat: Sets a Claude loop with no interval again, with its words, when its agent comes back from a pause, a restart or a crash, since Claude drops such a loop on a resume, and shows it in the thread as the loop set again. A loop you stopped stays stopped. <!-- 20261219175028-S532.md -->
- feat: Stops asking an agent back from a restart to set its wakes again, and types no restart line at all when its wakes were all the restart ended, since Ruddr now sets its loop again itself. <!-- 20261219175028-S532.md -->

## 0.309.0
<!-- at 6f12d31b -->

- feat: Shows each step of a Claude or Grok goal and loop in its chat's thread: your goal or loop as your message, each check not met with its reason, each firing and goal turn, a pause or a resume of Grok's goal with who took it, a stop or a clear, and the goal met with its checks, time and tokens. <!-- 20261219153618-S531.md -->
- feat: Sends `/goal` from the box to Claude, and lets a chat rest once a `/goal`, `/goal pause`, `/goal resume` or `/loop` sent from the box is taken. <!-- 20261219153618-S531.md -->
- feat: Lets the app stop a chat's loop with a message marked as the loop's stop, which its thread never shows: the agent's own stop of the loop in the turn it opened shows as the loop stopped by you. <!-- 20261219153618-S531.md -->
- fix: Never shows a Claude loop's firing's prompt, or Claude going on toward its goal by itself, as your message. <!-- 20261219153618-S531.md -->

## 0.308.0
<!-- at 20b6b13b -->

- feat: Marks a folder or a file reviewed from the review's tree: a folder under the pointer shows its lines and its check, which marks every change in it and folds it, a file's dot grows into its check, and a green check takes the marks back. <!-- 20261219233000-A363.md -->

## 0.307.3
<!-- at f6975110 -->

- fix: A suggestion's Suggested change head, in a note's Preview, stands on the composer's grey, as the words over it do, never on the code's white or black <!-- 20261220003857-L469.md -->

## 0.307.2
<!-- at 7061fa4e -->

- fix: Keeps line 1, or the fold standing there, in its place as Whole file opens or folds back at a file's top, on the desktop and the phone. <!-- 20261219152620-A367.md -->
- fix: Puts the cursor on the word you click, and the path bar on the symbol of the line under it, after you scroll far into a long file in Whole file. <!-- 20261219152620-A367.md -->

## 0.307.1
<!-- at 1fb622c4 -->

- fix: Runs a land's failing tests once more when their test runner crashes on its own, ending at exit 255 with no kill counted, so the land goes on past the crash rather than failing as if the tests were killed. <!-- 20261219115107-L460.md -->

## 0.307.0
<!-- at 2c459831 -->

- feat: Shows each fold in a review's code as the line that opens the scope it hides, its chevron opening it whole and its buttons showing only under the pointer. <!-- 20261218202109-A359.md -->
- feat: Underlines the name under the pointer at once in a review's code and in Files, in its own colour on a faint ground. <!-- 20261218202109-A359.md -->
- feat: Opens a test's code in the Tests view in a box of its own at its row's depth, on the code's ground, its long lines wrapping inside the box. <!-- 20261219114111-A365.md -->
- fix: Stops a working Grok agent's turn on Pause now, Pause all now and Stop by pressing Ctrl+C, the key Grok takes: Esc left its turn running. <!-- 20261219194147-S535.md -->

## 0.306.1
<!-- at 14cf68c9 -->

- fix: Shows a row's ground in Providers whole under the pointer, or tapped on the phone, reaching past its words. <!-- 20261218151717-A354.md -->

## 0.306.0
<!-- at 11f17bb7 -->

- perf: Shows an agent's new messages, a turn that moves on and a page that comes as soon as they're read, on every device, each new card standing as still bars until its decision or page comes, rather than waiting for every record they point at. <!-- 20261219001334-S523.md -->
- feat: Lets a coordinator rename a member of its team with `ruddr chat rename`, its sends, its units not yet landed and its `team.yaml` line following the new name. <!-- 20261219072745-S525.md -->
- fix: Lists each member in `ruddr chat ls` by its name in its team, never its transcript's title. <!-- 20261219072745-S525.md -->

## 0.305.0
<!-- at ee70d181 -->

- feat: Shows a review's tests as the sentences they assert, in a Tests view opened from the list's Tests row: each file's tests nested or whole, what the review added, reworded, regrouped or removed, the code of each in place, and a mark for each test, group and file. <!-- 20261219000845-A364.md -->
- fix: Fixes a review's or Files' go to definition, hover or code of a Dart file just opened coming back empty on a busy machine: it waits for Dart's analysis of the file, however late that begins. <!-- 20261219142744-L464.md -->

## 0.304.1
<!-- at ed05a2d9 -->

- fix: A Claude chat resumed after an interruption no longer shows "No response requested." as its agent's reply, a line Claude writes itself <!-- 20261219134707-L463.md -->

## 0.304.0
<!-- at 63c326a2 -->

- feat: Draws a review's note card as the app's thread card in its kind's colour, a note pink and a GitHub comment blue, on its edge and on the lines it takes, and every thread card of a review wears its own. <!-- 20261219035229-A362.md -->
- feat: Gives a review's note card Preview and Note and Comment on its head, and a suggestion that puts its lines in as a `suggestion` block, which Preview and the thread draw as the change it makes. <!-- 20261219035229-A362.md -->
- feat: Gives a review's note card Cancel and its own buttons in place of Send: Add note, with Draft comment on a PR's review, and on Comment Add single comment, Start a review, or Add review comment once a review waits. <!-- 20261219035229-A362.md -->
- feat: Opens a review thread's box into the same tools and buttons once you're in it, its Note and Comment moved to its head and no words left under it. <!-- 20261219035229-A362.md -->

## 0.303.0
<!-- at abc413da -->

- fix: Shows a file's folds and its head's symbol only once its lines come, rising with them in the same fade, so no fold, button, name or line of Whole file stands before its code. <!-- 20261218142558-A361.md -->
- feat: Adds Resume to a stopped agent's card after an error, an exit or no status, which brings it back on its session and says why under the card when the server refuses. <!-- 20261219095234-L458.md -->
- feat: Resume all opens Pause all's sheet, each agent saying Coming back until its terminal joins and then ✓ Back; the bar and the phone's foot count only the agents back, open the sheet again, and give way to Pause all once all are back <!-- 20261219112343-L459.md -->

## 0.302.3
<!-- at 0eecf85b -->

- fix: A page's title in the side panel's head gives up its words last: New page goes into ⋯ first, then the tools' words fold to their icons, and in the narrowest panel the tools go into ⋯, Threads last, before the title loses its first letter <!-- 20261219064645-L452.md -->

## 0.302.2
<!-- at fd9f5dc9 -->

- perf: Loads the chat you open first on every device, as the app connects or reconnects and right after the server starts, ahead of the other chats, which follow newest first a few at a time. <!-- 20261218163401-S520.md -->
- perf: Reads a chat's running turn once for its list row, its open thread and Up. <!-- 20261218163401-S520.md -->

## 0.302.1
<!-- at 96873796 -->

- fix: Names a chat's agent the same way everywhere: coordinator only for a chat with members, a member by its name in its team, and any other chat by its own name, in its thread's replies, its threads, its resolved band and its row. <!-- 20261219042351-L454.md -->

## 0.302.0
<!-- at 403af32f -->

- feat: Adds ↑ and ↓ to a review's path bar, which step through every change of the file in view, reviewed ones too, each landing under the bar with a short amber mark at its edge. <!-- 20261218063032-A360.md -->
- feat: Makes Whole file an icon toggle beside Wrap, pressed while the file shows whole, its tip saying what a click does, and Wrap takes the same pressed look in place of its gold. <!-- 20261218063032-A360.md -->
- fix: Keeps the line under the bar where it was as Whole file opens a file whole or shows only its changes again, on the desktop and the phone, instead of opening at the file's top. <!-- 20261218063032-A360.md -->
- feat: Lets the code of a review and of Files, where it's taller than its view, scroll past its last line, as far as the view less a line, as VS Code's does, so that the pill, Go to, ↑ and ↓ land a file's last change where they land every other one. <!-- 20261218063032-A360.md -->

## 0.301.0
<!-- at e083e951 -->

- feat: Shades the line of a review's code or of Files under the pointer, unless it's added or removed, and shows a pink + in its gutter that starts a note on it with a click, or on the lines a drag from it passes. <!-- 20261218231855-A358.md -->
- feat: Lets Shift and a click on another line of a new note's change widen the note's lines to there. <!-- 20261218231855-A358.md -->

## 0.300.2
<!-- at dce08f97 -->

- fix: Ends a chat row's counts and time at its right edge, where every other row's time ends, however many working faces show under them. <!-- 20261219022031-L453.md -->

## 0.300.1
<!-- at 89555935 -->

- perf: Opens a chat on a device that just connected from the turn the server keeps, whatever that device's view, the history its larger view needs read after it, so the phone's first open after an install no longer reads every chat again. <!-- 20261218185322-S521.md -->

## 0.300.0
<!-- at 010cccfb -->

- feat: Draws the code in a review, Files and History on its own ground, near black in the dark theme and white in the light one, with solid grounds for added and removed lines. <!-- 20261218145746-A357.md -->
- feat: Draws every block's guide in the code at a third of its grey, the cursor's block's still in its brackets' colour. <!-- 20261218145746-A357.md -->

## 0.299.2
<!-- at c2da5c36 -->

- fix: Sends every Ctrl and Alt press in a terminal to its program as a terminal does, so Ctrl+A, Ctrl+R, Ctrl+W, Alt+B and Ctrl+← reach the agent's input. <!-- 20261218120058-A356.md -->

## 0.299.1
<!-- at b6423d7c -->

- fix: Keeps a review's place in its code, its open folds and its selection as Expand gives it the window and Collapse docks it again, the panel growing from its place and back, where a new one opened at the top of its file. <!-- 20261217161659-A353.md -->

## 0.299.0
<!-- at 8facfbc2 -->

- feat: Adds a Grok subscription from the + on Grok's head in Providers, signed in through Grok's own sign-in in a terminal there and named by its account. <!-- 20261217073823-S411.md -->
- feat: Removes any subscription but Main from the icon on its head in Providers, signing a Grok one out first. <!-- 20261217073823-S411.md -->
- feat: Combines Grok's subscriptions in one row by the tier Grok reads for each, weighed as Grok's pricing gives Plus, Premium, Super and Ultra. <!-- 20261217073823-S411.md -->

## 0.298.0
<!-- at a1409274 -->

- feat: A Grok chat waiting on a background command shows it on its row, and goes on after a restart. <!-- 20261214054023-S453.md -->
- feat: Draws a mermaid block as its diagram in chats, threads, notes and decisions, in the app's light or dark colours, and shows a block it can't read as its code with why under it. <!-- 20261217230448-A346.md -->
- fix: Draws the cursor's block's guide where VS Code draws it, at its closing bracket's column when its lines stand right of it, meeting both its brackets with no gap. <!-- 20261218010933-A355.md -->
- feat: Lets a reviewer pass a unit with the tests it rewrote, `ruddr unit pass --tests <file>`, so the unit lands with each test file as the reviewer's patch has it and the member's own changes besides. <!-- 20261218011941-S513.md -->
- perf: Opens a chat the server hasn't read since it started with its newest messages at once, its history above them coming in after, so a long running turn after an install no longer keeps it blank for seconds. <!-- 20261218112134-S519.md -->
- perf: Keeps each chat's history map up to date as its agent writes, so a restart in the middle of a long turn doesn't have to read that turn back when the chat opens. <!-- 20261218112134-S519.md -->
- perf: Shows an opened file's code in a review as soon as its lines are read, its commits marking them once its blame is read, so a slow blame no longer holds the code. <!-- 20261218113945-S517.md -->

## 0.297.0
<!-- at 5b6e6214 -->

- fix: Draws a chat's cards and its State panel as still bars until they're read, then fills them in place, nothing under a card moving, on the desktop and the phone. <!-- 20261217134829-A351.md -->
- feat: Teaches agents that a change you ask them to review opens as its review in Ruddr first, each point a note of theirs on its lines saying what to change and why, and a summary or that all is well on the review itself, while their chat says only that it's open and how many notes it holds. <!-- 20261218033824-S514.md -->
- feat: Teaches a team started from Ruddr's own roles to check a rule in every place it holds: its coordinator's brief lists each place with its test and row, its implementer writes those tests, names the decision each one pins and tests a settled glide's frames, its reviewer checks each place has its test, and its navigator compares a page's drawings with the app once its units have all landed. <!-- 20261218060503-S515.md -->
- feat: A chat's card says when a pick becomes your default for the agent's every new session: a running Claude, Codex or Grok chat's, and a paused or new Grok chat's <!-- 20261218070139-L446.md -->
- fix: Keeps the face in sight when a second review, page or file is chosen while the first is still on its way, with no new 500 ms wait before it shows again. <!-- 20261218082849-L447.md -->
- fix: Colours Python, Go, Rust, C, C++, Objective-C, TSX, JSX and JSONC files in their first frame in Files and in a review, as Dart files are, before their language server's colours come. <!-- 20261218094129-L448.md -->
- feat: Teaches a team started from Ruddr's own roles to judge each finding before it goes on: its coordinator keeps a finding the owner wouldn't meet in its unit's record, blocks after round 1 only on a regression of the last fix or a defect the owner meets, rules a repeat that parks a unit once, from its root cause, and adds no mechanism for a window the owner wouldn't meet. <!-- 20261218101708-L450.md -->

## 0.296.8
<!-- at fb935db5 -->

- fix: Start fresh on a chat whose agent runs background shells waits for them to end, its toast saying so at once, then starts fresh at its next rest; `ruddr agent fresh` says the same <!-- 20261218060940-L445.md -->

## 0.296.7
<!-- at 4c645f43 -->

- fix: Ends a land's check whole, its tests included, when a land it was checked over leaves the queue, before the land is checked again, so nothing of the land that left is checked with it. <!-- 20261217174524-S510.md -->

## 0.296.6
<!-- at 1327d3b2 -->

- fix: Keeps a review's card with the review, worked out once as each push comes, so a chat that points at it opens without waiting for git, and is told the card again only when it changes. <!-- 20261217225807-S512.md -->

## 0.296.5
<!-- at 58c2c308 -->

- fix: Says on a chat stopped on a model its plan doesn't include which model it is, as "GPT-6 Luna isn't in Grok's plan · pick another model", and its stop's Pick another model opens its agent's card. <!-- 20261217082027-A348.md -->
- fix: Tells on a Grok chat that its plan doesn't include the model it runs on, naming the model, and waits for you, then goes on with the model you pick, where it stopped on an error with no word of why. <!-- 20261217085740-S506.md -->
- fix: Compacts a big chat resumed or brought in at rest past its idle time once its agent is back, with its line "Compacted after 50 min idle". <!-- 20261218042141-L444.md -->

## 0.296.4
<!-- at b15f76d7 -->

- fix: Keeps where each chat's Pages, Decisions, Threads and Code stand, on the desktop and the phone, with the groups you opened in them, the threads you chose to see and Work's Reviewed, so a chat you come back to shows them where you left them, Find leaving that place as it was, and Pages' list where you left it as you come back from a page. <!-- 20261217053201-A344.md -->
- fix: Keeps the side panel's head to one row, with what each panel holds right under it, so no empty band stands over Pages' Find when the chat's head takes two rows. <!-- 20261217053201-A344.md -->
- fix: Grows an agent's words opened in a run from where their line stands, with nothing repeated, a click on them folding them alone, and stops a From or To line quoting the words it opens under it. <!-- 20261217053201-A344.md -->

## 0.296.3
<!-- at 881a8246 -->

- fix: Opens a chat as soon as its messages are read, on the desktop and the phone, its cards' decisions and pages, its map and its state each coming as it's read. <!-- 20261217151344-S511.md -->
- fix: Shows a page of a chat's history as soon as its messages are read as you scroll up, its cards' decisions and pages coming after it. <!-- 20261217151344-S511.md -->

## 0.296.2
<!-- at 35c77b11 -->

- fix: A chat that was waiting on a command or a wake it set when WSL restarted picks up again by itself. <!-- 20261214054525-S452.md -->
- fix: Ctrl+` opens the agent's terminal and Ctrl+Shift+` starts one of yours while a page has the keys, as they do from anywhere else in the window <!-- 20261217150342-L441.md -->

## 0.296.1
<!-- at 09d085c3 -->

- fix: Keeps History's view still as a commit's files open and close and as another commit opens: what you clicked stays under the pointer, the commit before folding away where it stood, and a file clicked again mid-motion folds back or opens from where it stands. <!-- 20261215091501-A334.md -->

## 0.296.0
<!-- at 6ea1316a -->

- feat: Moves a note to another project from Move to another project, beside Copy and Delete, its pictures with it, and every device's Notes follow. <!-- 20261216231616-S501.md -->
- fix: Ranks a Grok chat in Files by the shell commands it ran in its own folder, where Grok 4.7 names no folder for them and the chat ranked by when it was made. <!-- 20261217095924-S507.md -->
- fix: A land's check keeps its notes when a run of its tests ends at once, so it reruns a failing test and goes on rather than failing on a machine under load <!-- 20261217115815-L438.md -->

## 0.295.3
<!-- at 9c6a382b -->

- fix: Picks the latest of its family that the agent lists for a model tab named with no version, as astra, so each new release takes the tab with no update of Ruddr, and the one before shows under ⋯. <!-- 20261216231221-L428.md -->
- fix: Names a chat still on a model's version before its tab's by that version, as soon as the agent's list moves on, so a click on the tab moves it to the latest, and a pick goes to the very model its tab showed. <!-- 20261216231221-L428.md -->
- fix: Keeps each chip in a message box a word of its own, spaces on each side, sent with it even at the end of a note, an answer or a question, so a phone's keyboard never reads one as a letter of the word you type, an agent reads a picked file's path apart from what follows it, and a backspace takes a chip whole. <!-- 20261217001820-A343.md -->
- fix: Opens a picture whole from its chip in a message box as you write, your words and caret kept. <!-- 20261217001820-A343.md -->

## 0.295.2
<!-- at 6ce5becd -->

- fix: What's new opens once on the phone after an update, never again when the server answers after you closed it <!-- 20261217090623-L437.md -->

## 0.295.1
<!-- at 9afce09c -->

- fix: On the phone, a chat's doors are their icons with their counts on their corners, as on the desktop, their names in their tips <!-- 20261217084116-L436.md -->

## 0.295.0
<!-- at 68462a82 -->

- feat: Puts Role first on an agent's card, above Agent, Model and Effort, since a role brings its own agent, model and effort, which a model or effort you pick after it overrides for that chat. The Role row stands from the start, and its list shows still bars until the roles come. <!-- 20261217010217-A345.md -->

## 0.294.6
<!-- at 111d364a -->

- fix: Keeps the review's code clean at its edges: a name's hover card keeps room inside its box and its wheel rolls, a list's row shows its hover and a file's lines added and removed only once the pointer moves onto it, never as the list scrolls under it, a long file name stays on one line, cut in its middle, and a GitHub comment's icons stand after its head, never over it. <!-- 20261216184026-L431.md -->
- fix: On the phone, a page's last block comes above the sheet when one of its threads is picked, as a Markdown file's does in Files <!-- 20261217063759-L435.md -->

## 0.294.5
<!-- at 374a1813 -->

- fix: A land whose app tests stop at their first failure reruns it and goes on, a test file for another platform, as Windows', no longer refusing it <!-- 20261217072215-L439.md -->

## 0.294.4
<!-- at d6b31c8e -->

- fix: A coordinator's wakes go in after the database refused to keep its last ones told, never held back until something else is typed into it <!-- 20261217041626-L434.md -->

## 0.294.3
<!-- at 0bec157c -->

- fix: Stands a page's threads in one column under the margin's tabs, the cards with no place beside the page taking the room the others leave, and a pile forming only of those that don't fit, counting at each end the cards it holds out of sight. <!-- 20261216230808-A341.md -->
- fix: Keeps the margin's cards where they stood however often you rest on one card and then another, each peek taking back what the fold before it left. <!-- 20261216230808-A341.md -->

## 0.294.2
<!-- at a10658fe -->

- fix: A file's end in the review has no words: its last line, the room "End of" took, then the next file's head, where it stood <!-- 20261217010304-L433.md -->

## 0.294.1
<!-- at b4e81855 -->

- fix: Lists Grok 4.7's 500k context as a model of its own, Grok 4.7 500k, which a chat can start on or move to and back from; Grok's tabs now read Composer, 4.7 256k and 4.7 500k, with Grok 4.6 under ⋯, and your Grok default at 500k reads 4.7 500k in a new chat; an agent's own dialog you allowed or denied in the app reads Allowed or Denied on its line, never No answer, even when it closes before hc confirms its key; and Grok 2.0.21's dialog for deleting a file names Delete and the file, never ?. <!-- 20261217025243-S499.md -->

## 0.294.0
<!-- at 06e9cf36 -->

- feat: Lands a unit whose migration a sibling's land made stale without a remake round, its migration made again over the branch by the project's own `serverpod_cli` at its hand-in, review and land, and sends back one whose migration holds SQL the generator doesn't make, saying so. <!-- 20261216091021-S496.md -->

## 0.293.1
<!-- at c065047a -->

- fix: Says which model's own week ran out, as its Fable week, on a chat's limit and wait lines, in Interrupted and in its team's rows, where they named no window. <!-- 20261216215857-S502.md -->

## 0.293.0
<!-- at da489e72 -->

- feat: Lets a GitHub thread's box in a review write your reply on GitHub, into your review, by a switch between Note and Comment, the reply standing Pending under the comment it answers until Post review sends it. <!-- 20261216030155-A339.md -->

## 0.292.1
<!-- at 73888fef -->

- fix: Opens a unit's card, with its item's row, when you choose it in the list a lane's +N shows in Next, on the desktop and the phone, where it opened the row alone or nothing you could see. <!-- 20261216164309-L427.md -->

## 0.292.0
<!-- at 53430b41 -->

- feat: Takes a note's go on the phone to the block that holds its lines when its Markdown file reads drawn, marked as on the desktop and in the room above the sheet. <!-- 20261216062302-A340.md -->

## 0.291.3
<!-- at e30e1c67 -->

- fix: A new chat's face shows whole on the phone, ↻ a small badge at its corner, and on Windows a decision's message box keeps the same room above its words as below them <!-- 20261216230623-L432.md -->

## 0.291.2
<!-- at 1e705ae5 -->

- fix: Starts a new chat where its model has room, its model's own week counting too, so a Fable chat starts on another subscription while one's Fable week is out, and a limit on a model's own week holds out that model's chats alone, the subscription's other models keeping their room. <!-- 20261216212023-S500.md -->

## 0.291.1
<!-- at 7f0da0a7 -->

- fix: Sends a page's notes and its questions' answers together on Send notes, so its count falls to none in one step. <!-- 20261216082833-S494.md -->

## 0.291.0
<!-- at 53dcf0a5 -->

- feat: Sends each push to your phone through Anywhere alone, sealed so only your phone can read it. <!-- 20261213075726-S449.md -->
- fix: Commits a land whose check needs none of its parts' checks, such as one of docs alone, or one whose branch moved under it outside its parts, running its project's check as it commits, so it no longer waits for a free checker. <!-- 20261215182612-S489.md -->
- fix: In a Markdown page's Markdown view, Ctrl+C copies what you selected every time. <!-- 20261216045654-L424.md -->
- fix: Takes your question on the state, and your edit of a waiting note or of a GitHub draft, once, so none lands twice when the app sends it again after losing the server's answer. <!-- 20261216101547-S497.md -->
- fix: Stops a land's tests at their first failure and runs that failure again at once, so a failing land frees its checker as soon as the rerun confirms it, and the rest of its tests run only once the rerun passes. <!-- 20261216131919-S487.md -->
- fix: Reads a Grok chat's session while Grok writes or ends it, waiting for Grok's write to end, where a busy store once left the read to fail until the session's next change. <!-- 20261216180828-L430.md -->

## 0.290.0
<!-- at d67ca3fd -->

- feat: Opens a Markdown file in the phone's Files as it reads, drawn as its page is on the desktop, where a long press on a block notes its lines, and shows its lines there for a go to one of them, a found line's or a thread's. <!-- 20261212220607-A302.md -->
- fix: Shows a chat's first lines in its new transcript after `/clear` or a fresh start, however soon its agent writes them. <!-- 20261216014744-S493.md -->

## 0.289.1
<!-- at 6f297739 -->

- fix: Takes your notes and answers at once as lines go into a chat with many pages and decisions, or as main moves, where they waited up to 30 s and a note that went read Not sent. <!-- 20261215202145-S491.md -->
- fix: Lists the units behind a lane's "+N" in Next on a click or a tap, on the phone too, as a rest on it does. <!-- 20261216011520-L422.md -->

## 0.289.0
<!-- at 3eee6b7d -->

- feat: Runs a land's failing tests once more in their company when they fail alone, so a land goes on past a flake and wakes its coordinator with it; a failure names the part and the step it failed at. <!-- 20261214221553-S469.md -->
- fix: A thread on words you chose shows only those words once sent too, and your message in it without the line that tells its agent them. <!-- 20261215192242-L421.md -->

## 0.288.0
<!-- at 3b135650 -->

- feat: Opens a commit in History with its header, who landed it, when and its files, and each file's lines under its row in the review's code, with their colours, folds, blame, hovers and notes at the commit; scrolled down, the commit and the file stay at the top. <!-- 20261212181029-A296.md -->

## 0.287.2
<!-- at 8f441951 -->

- fix: Opens a long chat's map faster. <!-- 20261215065641-S475.md -->
- fix: Shows a chat's newest message on its row as soon as its agent resumes another session, not only once the agent writes again. <!-- 20261215073937-S474.md -->
- fix: Relaunches an idle agent at once when its role changes what it leaves out while the server is looking at its chat, not a minute later. <!-- 20261215073937-S474.md -->
- fix: Runs a member's compaction with whatever its focus holds: every agent types a bare /compact and takes the whole focus after it, and its coordinator hears when that compaction wasn't seen. <!-- 20261215085813-S483.md -->

## 0.287.1
<!-- at 37d2cdbe -->

- fix: Opens a review's file with its code on a phone paired by its QR, which fetched it without the PC's key and was refused. <!-- 20261215014816-A327.md -->
- fix: A test build on your phone installs beside Ruddr, never in its place <!-- 20261215024518-A329.md -->

## 0.287.0
<!-- at f188cd98 -->

- feat: Shows a team's review narrowed to the unit you pick, with its own code, threads and commits alone, until you clear it. <!-- 20261212170639-A297.md -->

## 0.286.1
<!-- at 6e88ccc1 -->

- fix: Shows Ruddr's mark with its r on the phone's Pair with your PC, where it drew a plain square. <!-- 20261215025724-L415.md -->
- fix: Keeps a card you opened in the margin level with its words, whole, as an answer comes in. <!-- 20261215192559-A337.md -->

## 0.286.0
<!-- at 653d1de7 -->

- feat: Notes a Markdown file in Files where it reads, as a page: a Ctrl-click on a block, or Note on words you select, notes their lines, and each thread's card stands beside its block under the file's head, which spans the page and its threads. <!-- 20261212195626-A301.md -->
- fix: Draws the state's Today and Next as its design draws it: Next › in its outline, the day no wider than drawn so the line at now stands where drawn, Next's blocks at their drawn widths, and the land being checked named by its unit's code before its title. <!-- 20261214231915-L409.md -->
- fix: Lists the units a "+N" beside a block in Next stands for when the pointer rests on it, however narrow Next is. <!-- 20261215011527-L412.md -->

## 0.285.0
<!-- at d8c7e571 -->

- feat: Opens a review's thread in the code's place, never in its list: one whose file left the review, or one on the review itself, stands alone there, its lines as written, and the code comes back as it stood once the thread closes. <!-- 20261212224409-A306.md -->
- fix: Leaves Resolved folded in a review's Threads as a resolved thread opens from the code or a chat, and lists Resolved newest first. <!-- 20261212224409-A306.md -->
- perf: Opens a thread in a review with thousands resolved without placing or sorting them again, and reads a page's notes once for each change of its thread. <!-- 20261212224409-A306.md -->

## 0.284.4
<!-- at 947ac667 -->

- fix: The path bar's symbols change once the code stops scrolling, the kept scopes still following it <!-- 20261212171837-A298.md -->
- fix: The scopes kept over the code stand on its own ground under a hairline, in place of a shadow <!-- 20261212171837-A298.md -->
- fix: Files' path bar names the folders, the file and its symbols alone, with no count of lines or language <!-- 20261212171837-A298.md -->
- fix: A review's code stands on the same ground as Files', its list and path bar on the page's <!-- 20261212171837-A298.md -->
- fix: The list a box opens at its mark stands still as the box's words lay out again, on whole pixels of the screen, and draws no line at its ends <!-- 20261214173453-A326.md -->

## 0.284.3
<!-- at 8c25782f -->

- fix: A new thread on words you chose shows those words alone, in quotes, not their whole message <!-- 20261214024031-L405.md -->

## 0.284.2
<!-- at 6f32d06c -->

- perf: Checks each land over the lands ahead of it that share its parts, so none checks twice, and frees its checker as soon as its check passes. <!-- 20261214103515-S456.md -->

## 0.284.1
<!-- at 2c9c9a9c -->

- fix: Wakes a paused chat when your note or answer on its decision, page or review goes to it, as your message does, and gives it the note once it is back. <!-- 20261214165714-S462.md -->

## 0.284.0
<!-- at 0e08e177 -->

- feat: Forwards a phone's connection on your Wi-Fi from Ruddr's Windows app to the server, after one Allow, and says how to undo it when Windows said no. <!-- 20261213042009-A310.md -->

## 0.283.0
<!-- at 1fecf45b -->

- feat: Offers Start a thread on the words you select in a chat's message on the phone, after the toolbar's own items, opening a thread on them in Threads with the words marked in the message, as on the desktop. <!-- 20261212224700-A304.md -->
- fix: Keeps a chat going on under its Threads on the phone, so a thread's mark leaves as the thread closes and what arrived meanwhile is in place as Back takes the screen off. <!-- 20261212224700-A304.md -->

## 0.282.0
<!-- at f4db684a -->

- feat: Requires a token on every call to Ruddr's server, your paired app's for your calls and an agent's own `RUDDR_TOKEN` for its calls, while the open claim, `ruddr pairing reset` and `ruddr savings` take none from this machine alone. <!-- 20261213003835-S446.md -->

## 0.281.1
<!-- at 47353f1c -->

- fix: A note on a page's words quotes only the words you can see, finds them again where they show, and leading to it brings them into sight, the page's own scroll first; with Edit on, selected words show no Note chip <!-- 20261212232634-A305.md -->

## 0.281.0
<!-- at d387a1fd -->

- feat: Names a thread's file and lines on its card in a chat's Threads, as `lib/src/picker.dart:42-43`, and opens Files there with its card focused on a click, or the file's screen at those lines on the phone. <!-- 20261212222507-L399.md -->

## 0.280.1
<!-- at 45339214 -->

- fix: Spaces Today and Next's lanes on the desktop as the design draws them, their faces, bars and blocks where they stood. <!-- 20261212215745-L398.md -->
- fix: Sets Next alone's heads in bold and its rows closer together, each under its head's name. <!-- 20261212215745-L398.md -->
- fix: Brings a unit's item row nearer its steps in its phone sheet, so the sheet stands lower. <!-- 20261212215745-L398.md -->

## 0.280.0
<!-- at 5500cbb3 -->

- feat: Shows your plan in the R's menu, with your account's email, when it charges next and the card, and Manage your plan, which opens your plan's page on ruddr.sh in your browser. <!-- 20261212154228-A286.md -->
- feat: Turns the R's dot amber while your plan waits on you, with a declined card, a cancel ahead or an ended plan, and says once when your card is declined or your 7 days end tomorrow. <!-- 20261212154228-A286.md -->
- feat: Runs Ruddr on your machines with no account: signed out, the window shows your chats as ever, and the R's menu offers Sign in, for Anywhere and its pushes. <!-- 20261212172719-A299.md -->
- feat: Adds Pair a phone to the R's menu on Windows: a QR that carries this PC's Wi-Fi and tailnet addresses, a one-time code, the server's key and the machine's name, which you can change, with a fresh code as each one ends and Can't scan? showing them in words. <!-- 20261213030334-A313.md -->
- feat: Pairs a phone with your PC on your Wi-Fi: a new phone opens on Pair with your PC, where Scan reads the QR from the R's menu's Pair a phone, or Type it takes its address and code and shows the key to match, and Scan again pairs it anew once its PC's address changes. <!-- 20261213100238-A315.md -->

## 0.279.1
<!-- at 2f2e1e9b -->

- fix: On the phone, Home's Find stands as its glass beside Chats and Projects, and a tap opens it across the bar <!-- 20261212145754-L397.md -->

## 0.279.0
<!-- at d0e82999 -->

- feat: Opens the lines around a review's changes anywhere, above the first, between two and below the last, 20 at a time toward the change or all at once, and says where a file ends. <!-- 20261210102838-A273.md -->
- feat: Shows a review's file whole with Whole file in its code's head, on the phone and in a narrow head too, and its changes alone again. <!-- 20261210102838-A273.md -->
- fix: Keeps a review's code still as a file's lines come, its rows standing as still bars at their count meanwhile, so the scroll never stops at it. <!-- 20261210102838-A273.md -->
- fix: Colours the lines a review's fold opens as its changes' lines are coloured. <!-- 20261210102838-A273.md -->
- perf: Decodes a review's file's code away from the window's frame, so a long file's colours coming never stall it. <!-- 20261210102838-A273.md -->

## 0.278.1
<!-- at 0ee9ab4d -->

- fix: Lets a checker on another machine prepare its tools there before each check, sends a check its prepare or its guard there stopped back to check here without failing its unit, counts what a check there needs as no more than its guard's cap, and tells its coordinator once, with the figures, when its guard words can never fit that machine, as the Mac's never did. <!-- 20261212185006-S438.md -->

## 0.278.0
<!-- at dbc0086b -->

- feat: Opens a Markdown file in Files as it reads, with Read, Edit and Markdown, and saves the blocks you edit to the file in the folder you picked, telling the chat working there. <!-- 20261211191655-A269.md -->

## 0.277.1
<!-- at 95102fab -->

- fix: A Codex extension's call line names what it ran, as clock.sleep, in place of Extension <!-- 20261212102441-L396.md -->

## 0.277.0
<!-- at a75a372a -->

- feat: Adds Find to a chat's Code Work, to Bring in and to a decision's History, on the desktop and the phone, as every list has it. <!-- 20261212114334-A295.md -->

## 0.276.0
<!-- at 2457a198 -->

- feat: Updates Codex as Claude Code updates itself: Ruddr runs `codex update` as it starts and once a day, and each Codex agent moves onto the new version at its next rest. <!-- 20261212025526-S436.md -->

## 0.275.0
<!-- at 18365616 -->

- feat: Gathers every chat's terminals in the project's Terminals, after Code, dotted when one printed while hidden, each row opening its chat on it. <!-- 20261210014255-A258.md -->

## 0.274.0
<!-- at b174c155 -->

- feat: Opens Providers with a provider's agent alone from its figure on the status bar, swaps another's in place on its figure's click, and opens every agent on Shift+click. <!-- 20261211183227-A284.md -->

## 0.273.0
<!-- at a8772776 -->

- feat: A phone on your Wi-Fi reaches the server over https, pinned to the key its pairing code carries, through a listener of its own that takes nothing but pairing without a paired app's token. <!-- 20261213053201-S448.md -->

## 0.272.0
<!-- at 114a5e1f -->

- feat: Sends a waiting land whose patch stops applying back to its member as soon as another land commits, naming the files it conflicts in and the commits that changed them, and queues the unit's next land where its last one stood. <!-- 20261212213855-S443.md -->

## 0.271.1
<!-- at 482054a8 -->

- fix: In a page's Markdown, Files and the review's code, ↑ and ↓ move by the rows drawn, a wrapped line's each a row, at the column they keep, and Shift with them selects so <!-- 20261211185948-L390.md -->

## 0.271.0
<!-- at bf2a4cfc -->

- feat: Shows in a unit's row in Next the land it waits for: "after A244 lands" for one added with `--after-land`, and "held until A244 lands" for one held with `--until-land`. <!-- 20261211175900-S407.md -->

## 0.270.0
<!-- at 3725d4e9 -->

- feat: Codex's resets say when the first one expires, and This PC's ↻ turns until its measure is done. <!-- 20261207140359-A239.md -->

## 0.269.1
<!-- at 4e9357e5 -->

- fix: Opens the list @, $, / or # brings up over the line you write on, at the mark, in a tall box such as a note, rather than at the box's top, and under that line where there's no room over it. <!-- 20261211164416-A281.md -->

## 0.269.0
<!-- at 1100b40c -->

- perf: Next alone builds only the queue a step changes, each other's head and rows standing as they were <!-- 20261211170130-L387.md -->
- feat: Wakes the coordinator when an implementer rests with nothing it can start, saying what holds each unit of its queue, or that it has none. <!-- 20261212165912-S439.md -->

## 0.268.4
<!-- at 1837af26 -->

- perf: Keeps the chat list's slide from Projects back to Chats smooth beside a page in the side panel: the page and its margin's cards stand as they were, and only its view goes to the chat's preview meanwhile and comes back. <!-- 20261210014101-A283.md -->
- fix: Keeps a page in one view as its chat's preview, put away by a key, fades out while Chats comes back, rather than opening it again in a second. <!-- 20261210014101-A283.md -->
- fix: Shows a page's last picture, rather than nothing, when you come back to Chats after its chat's preview, until the page draws again. <!-- 20261210014101-A283.md -->

## 0.268.3
<!-- at d70f3db4 -->

- fix: Reads a Grok chat at rest once Grok rests, its avatar no longer behind the dashed ring, where its own messages had begun turns between two rests and its rest ended an older one. <!-- 20261212010535-S435.md -->

## 0.268.2
<!-- at 5176b9a1 -->

- fix: Shows Today and Next in a team's chat before its first unit, saying nothing landed today and no units queued. <!-- 20261211134025-A288.md -->
- fix: Keeps only Installed at the foot of a team's chat's state. <!-- 20261211134025-A288.md -->

## 0.268.1
<!-- at e5cca13e -->

- fix: Sets an agent's description of a command it runs in the chat's own type on the live line, as its run does, and keeps code for a command, a path's pattern, a URL or a patch. <!-- 20261210234458-S426.md -->

## 0.268.0
<!-- at 3bb61008 -->

- feat: Shows a new chat's agent, role, model and effort in its chat area from the start, with no click, until its first message starts the agent. <!-- 20261208022017-A262.md -->
- feat: Draws a new chat another face when its avatar is clicked, the whole avatar dimming under ↻ while the pointer rests on it. <!-- 20261208022017-A262.md -->
- feat: Stands the rows of an agent's card closer together. <!-- 20261208022017-A262.md -->
- feat: Folds a new chat's box away on the phone while you search its card's models, so the search and what it finds stay over the keyboard. <!-- 20261208022017-A262.md -->

## 0.267.0
<!-- at 292c1e87 -->

- feat: Takes a reply queued in a thread back into the thread's box, with ↑ in its empty box on the desktop, and on the phone with a long press on it or a tap on its Queued line. <!-- 20261209194618-A282.md -->

## 0.266.0
<!-- at 9c69c3ba -->

- feat: Asks you to sign in to ruddr.sh while Ruddr is signed out, the window holding only the sign-in and the bar only its figures, and brings back your chats as you left them once your browser has signed you in. <!-- 20261210183201-A285.md -->
- feat: Adds the R at the end of the status bar, whose menu names your plan and signs you out. <!-- 20261210183201-A285.md -->

## 0.265.2
<!-- at b28ccef2 -->

- fix: On the phone, Threads on a file with notes lists them instead of crashing <!-- 20261211034347-L393.md -->

## 0.265.1
<!-- at 7654bc23 -->

- fix: A chat's row and its card count each question that waits, a page's each one, as the chat's Decisions badge does <!-- 20261211014603-L392.md -->
- fix: Shows the messages Grok wrote itself in a chat from before this release as notices too, never as messages in your name. <!-- 20261211191048-S432.md -->

## 0.265.0
<!-- at 0222f230 -->

- feat: On the phone, Home's Chats and Projects and a project's Overview have Find, as every list does <!-- 20261210223301-L391.md -->
- fix: Names what Grok's Allow? card asks, Run and its whole command or Edit and the file, as Grok's dialog shows it. <!-- 20261211154312-S430.md -->
- fix: Gives a member whose land's CI run failed each failed job's own failures, its failed tests whole with their expected and actual values, rather than the last lines of the `checks` job that only says another failed. <!-- 20261211163759-S431.md -->
- fix: Gives a unit back to its member, with findings that name the job, when a job of its land's CI run was cancelled in a run that failed, as one past its time, rather than ending the land as if GitHub had cancelled the whole run. <!-- 20261211163759-S431.md -->

## 0.264.0
<!-- at 4d642a8d -->

- feat: Leads each call's line in a chat with an icon for what it did, run, read, edit, search, web, agent, plan or skill, in place of its tool's name, which resting the pointer on the icon shows. <!-- 20261211001423-A287.md -->

## 0.263.1
<!-- at 98ba0a64 -->

- fix: Says on a Grok chat's card whether one of its subscriptions ran out of its week or its month, as a pick refused to it says, where the card called every Grok window a month. <!-- 20261210163435-S421.md -->

## 0.263.0
<!-- at 616bb94e -->

- feat: Lets a drag on the line between a review's list and its code set the list's width, which every review keeps, and a double click bring back the width drawn. <!-- 20261210082528-A271.md -->
- feat: Rings the box of the change in front of you in the accent, in place of the bar down its start. <!-- 20261210082528-A271.md -->
- feat: Writes the blame at the cursor's line as VS Code does, who (when) • what, in the code's own type and muted, and marks that line with two faint edges alone. <!-- 20261210082528-A271.md -->
- feat: Shares a review list's width evenly between its keys while every key's words fit. <!-- 20261210082528-A271.md -->
- feat: Rounds the code's pill to follow its button's corners. <!-- 20261210082528-A271.md -->

## 0.262.0
<!-- at 8a759127 -->

- fix: Makes Reopen bring Files back as you left them, in a project's Code and in a chat's Code door: the worktree you picked, the file and line you left and the folders open, a file gone since leaving Files at its worktree with no file. <!-- 20261209045832-A278.md -->
- feat: Lets words you select on a page or in a chat take a note or a thread, which quotes them and keeps them marked while it's open: a page's Note chip or a Ctrl-click inside them, a message's Start a thread. <!-- 20261210142202-A270.md -->
- feat: Stands a new thread, started on words or with Reply in thread, under New in Threads, and folds the other cards while you write it. <!-- 20261210142202-A270.md -->
- feat: Hands a unit held with `ruddr unit hold --until-land <unit>` back to its member once that unit lands, with a line naming the land and its commit. <!-- 20261211134147-S428.md -->

## 0.261.0
<!-- at 8b0feb38 -->

- feat: Opens a chat's own terminals from Terminals in its head, in the side panel on the desktop and in a sheet on the phone, and starts one from New terminal in its ⋯, + in their tabs, or `` Ctrl+Shift+` ``. <!-- 20261209214616-A257.md -->

## 0.260.1
<!-- at 14bca80f -->

- fix: Names on a chat's row at rest its newest line, of your words, its agent's, or Ruddr's limit, wait, switch and lost connection lines, so a limit's notice no longer stands over what came after. <!-- 20261210025227-A264.md -->

## 0.260.0
<!-- at e023a7fe -->

- fix: A chat's row in the list keeps the time of the command its agent left running whole, its command cut short before it <!-- 20261210002119-L386.md -->
- fix: Keeps a pausing chat's live line counting its turn from when its agent went to work on it, where an idle report before the turn's end started it over. <!-- 20261210005955-S404.md -->
- feat: A Markdown page reads as it is drawn, edits a block where you click it or its whole Markdown, and saves your changes as its next version <!-- 20261210150358-A268.md -->
- fix: Shows every message Grok writes itself as a notice, never as a message in your name, a background task's end and a watched command's output worded as Claude's are. <!-- 20261211141810-S429.md -->

## 0.259.0
<!-- at f0b97f90 -->

- feat: Serverpod's model files open in Serverpod's language server, so a Ctrl+click on a model's name goes to its file and its uses list <!-- 20261211150459-L395.md -->

## 0.258.0
<!-- at c7607146 -->

- feat: Names each lane's next unit in Today and Next, its block narrowing beside how many more, where only the count showed before. <!-- 20261208220058-A246.md -->
- feat: Shows the land queue on the coordinator's lane in Today and Next: the land being checked, ringed, then how many more. <!-- 20261208220058-A246.md -->
- feat: Opens the queues alone from Next › over the Next column, as Next on the selector does: To land first, with when its check started or how long each has waited, then each member's, a row a unit with its title whole, and a click on a row opens its card. <!-- 20261208220058-A246.md -->
- feat: Signs the Mac app with the Developer ID and has Apple notarize it, so a downloaded copy opens on any Mac with Apple silicon. <!-- 20261209161727-S413.md -->
- perf: Keeps the chat list's moves smooth beside a full side panel: going from Projects to Chats, a new chat pushing the others down, or the chat's Decisions opening over a review, no longer builds the panel's lists, a review's code, a page's notes or a decision again. <!-- 20261209192933-A280.md -->
- fix: Keeps a chat's header and its side panel's head and bars as they stood while they fade out, rather than turning the header to two rows midway or the panel's bar to the new chat's height. <!-- 20261209192933-A280.md -->
- fix: Keeps a decision's ‹ saying where it goes back to while its panel fades out as a new chat opens, rather than turning to Back, and has a warm chat's panel name its own chat. <!-- 20261209192933-A280.md -->
- feat: Serverpod's model files, .spy.yaml, .spy.yml and .spy, show Serverpod's mark wherever a file's mark shows <!-- 20261211134849-L394.md -->

## 0.257.5
<!-- at 66c7b44b -->

- fix: Pastes from Windows' clipboard history, Win+V, into every box, and keeps Win from reading as held for Ctrl+S and every shortcut after it <!-- 20261209203430-A261.md -->

## 0.257.4
<!-- at 526ea336 -->

- fix: Selects a drag beside a code block or a table in a message by its row first: pressed below the block and to its left, it starts where it was pressed rather than at the block's start, and let go there, it holds the whole block rather than none of it. <!-- 20261209212406-A266.md -->

## 0.257.3
<!-- at 80ed56be -->

- fix: Checks spelling in English in pages and sites on Windows, whatever language Windows displays, so the English you write is no longer underlined; their own menus, and the language they ask sites for, are English too. <!-- 20261209202557-S415.md -->

## 0.257.2
<!-- at 7019671b -->

- fix: Claude's combined bar in Providers carries one pace mark, for all its subscriptions together, and its tip says when the bar runs out or how much room it has, naming no subscription <!-- 20261209211537-L385.md -->

## 0.257.1
<!-- at 71585d41 -->

- fix: A web page shows no box with a link's address at its foot as the pointer rests on the link, on Windows <!-- 20261209210134-L384.md -->

## 0.257.0
<!-- at 1202a536 -->

- feat: A definition's peek scrolls through its file, by the wheel, a trackpad or a drag, reading its lines as they come into sight, and a long list of usages or implementations scrolls inside it <!-- 20261209204831-L382.md -->

## 0.256.0
<!-- at 8cfdb552 -->

- feat: Keeps a team's Where things stand to Today and Next and its foot, with no list, Done, Flags or count of what's new, and its strip to the headline and when it was written. <!-- 20261209174802-A245.md -->
- feat: Marks on Today's day when you last closed the panel, on either device, the dashed line gliding back there as the panel opens. <!-- 20261209174802-A245.md -->
- feat: Folds a done item away from the list of a chat with no team once you've read it, keeping it while its history is open, in place of Done and Clear all. <!-- 20261209174802-A245.md -->
- feat: Removes the Flags fold from a project's Notes. <!-- 20261209174802-A245.md -->
- feat: Lands a unit by pull request with `ruddr unit land <unit> --pr`, or every land of one unit with a project's `prs: true`: its CI on GitHub stands for its check, a red run sends the unit back with the failed jobs' log, and at its turn it merges squashed, rebased and run again when the branch moved. <!-- 20261210202810-S425.md -->
- feat: Lands your staged files by pull request with `ruddr unit commit --pr`, and closes the pull request of one that fails. <!-- 20261210202810-S425.md -->

## 0.255.1
<!-- at c9747102 -->

- fix: A review's file whose code is on its way shows its agent's face in the middle of what the code's view shows of it, and keeps it there as you scroll <!-- 20261209193042-L381.md -->

## 0.255.0
<!-- at 5b9488ce -->

- feat: Rolls a path too long for its bar under the wheel, in a review's code and in Files, standing at its end with a fade on the side that's cut. <!-- 20261209052239-A279.md -->
- feat: Colours a hover's signature and examples as its file's code is coloured, and a message's code block by the language its fence names. <!-- 20261209052239-A279.md -->
- fix: Gives Code's switch in a chat's Code door room under it, as much as over it, before the column starts. <!-- 20261209052239-A279.md -->

## 0.254.0
<!-- at 05601684 -->

- feat: An agent's row on a project's Overview opens its chat's menu on a right-click, and on a long press on the phone, to pause, archive or delete it <!-- 20261209190801-L379.md -->

## 0.253.1
<!-- at 79deaedb -->

- fix: Grok's search lines read what they looked for, their pattern, not the folder they searched <!-- 20261211001303-L388.md -->

## 0.253.0
<!-- at 53903488 -->

- feat: Takes a queued message back into the box on the phone with a long press on it, with its images, as ↑ does on the desktop. <!-- 20261209183625-A260.md -->

## 0.252.1
<!-- at 53bbd67b -->

- fix: Shows what a Codex web search looked for on its line in a chat, where the line named only its tool. <!-- 20261210202700-S424.md -->

## 0.252.0
<!-- at b5fc3592 -->

- fix: Effort's first and last words stand whole at the slider's ends on an agent's card, xhigh and max no longer cut at its edge <!-- 20261209184200-L380.md -->
- feat: Opens Apple Pay in ruddr.sh's checkout itself, in Safari, once Paddle has verified the site, in place of Paddle's popup. <!-- 20261210205512-C27.md -->

## 0.251.0
<!-- at 9fea659e -->

- feat: Opens Apple Pay in ruddr.sh's checkout itself, in Safari, once Paddle has verified the site, in place of Paddle's popup. <!-- 20261210205512-C27.md -->

## 0.250.0
<!-- at 9e7ab90f -->

- feat: On the phone, Roles and teams… in a new chat's Role opens Roles and teams as a screen of its own, with Find, a role or a team opening on its own screen and a role's instructions full screen to edit; Back returns to the new chat as it was. <!-- 20261207203508-A248.md -->
- fix: In Roles and teams, a role whose file couldn't be read says so and reads it again on a click, instructions whose save failed go again at the next save, and a role moved before its file came still shows it. <!-- 20261207203508-A248.md -->
- fix: A new chat sent while a change to its role is still being written starts on the role as changed. <!-- 20261207203508-A248.md -->

## 0.249.0
<!-- at 8004848d -->

- feat: Starts new chats, and moves a chat a limit stops, on the subscription with room whose week resets first, so less of a week is lost at its reset. <!-- 20261210114615-S420.md -->

## 0.248.0
<!-- at 789acbd9 -->

- feat: Grok's card shows Composer, Grok 4.6 and Grok 4.7 as its tabs, its other models under ⋯, and a card's tabs narrow their sides so each name reads whole, Claude's Sonnet too <!-- 20261209182046-L383.md -->

## 0.247.0
<!-- at 6e199a66 -->

- feat: Shows Grok's subscriptions in Providers as Claude's are, each with its own month and when it was read, and on a Grok chat's card the subscription it runs on, where a click moves it to another. <!-- 20261208060303-S383.md -->
- feat: Adds your plan's page on ruddr.sh, which Manage your plan opens signed in: the plan with its state, next charge and card; Change plan with what the move charges before you confirm it; Update card in Paddle's own frame; invoices with their PDFs; and Cancel, which says first what you'd lose, with Keep my plan first and undone until the period ends. <!-- 20261210105216-C23.md -->

## 0.246.0
<!-- at f75a89f1 -->

- feat: Shows VS Code's own file icons, Seti's, by each file's language, wherever a file is listed: Files' tree and the review's, the path bar and its menus, Go to, a thread's row and a commit's files. <!-- 20261209062704-A276.md -->

## 0.245.0
<!-- at 022c89e3 -->

- fix: Draws the command a poll waits on, and one left running after a turn, as code on the live line, as a call's command is. <!-- 20261209044029-L377.md -->
- fix: Reads Grok's usage again now that its account counts a week, so Providers and the status bar show Grok's week like any agent's, and a refused pick says it has no week left. <!-- 20261209180959-S414.md -->
- feat: Adds the checkout on ruddr.sh: a sign-in started from the paywall goes on to the card once the account is in, with the plan beside Paddle's own frame, the 7 days and the first charge as Paddle gives them, and Change plan in place; Renew opens it signed in with no trial; and an account that already holds a plan comes straight back. <!-- 20261210080200-C24.md -->

## 0.244.0
<!-- at a4d99a8e -->

- feat: Shows how many commits a force push replaced, and which, on its line in a pull request's Conversation. <!-- 20261209032309-L364.md -->
- feat: Shows on a team's row in Work how many of its units are in flight and how many landed today. <!-- 20261209032309-L364.md -->
- feat: Shows on a landed line's blame card its member's face, its unit's title and "by you" where you landed it, and in Files opens the commit in its team's review History when that review holds it. <!-- 20261209032309-L364.md -->
- feat: Adds ruddr.sh/admin, where the admin sees every account with its plan, how it holds it and until when, grants Desk or Anywhere to any email with no card, and removes a grant after a confirm; it asks for an email and its code first, in place, and anyone else gets the site's Not Found. <!-- 20261210062014-C22.md -->

## 0.243.11
<!-- at 27c70d92 -->

- fix: Makes Reopen open on the project's view the window showed, its page, what its Code shows and its panel with what it holds, a review given the window included, rather than on the chat, and on the decision a narrow window showed on its own screen, with its history or a version over it as they stood. <!-- 20261207235548-A255.md -->

## 0.243.10
<!-- at dabf2c0a -->

- fix: Shows a peek that finds no definition, usages or implementations under Ruddr's still face, as a failed one shows, with nothing to try again. <!-- 20261209041524-L373.md -->

## 0.243.9
<!-- at e7e589b3 -->

- fix: Sets the email field and Send me a code of ruddr.sh's sign-in page in one row again on a computer, as they stood before the landing's field widened. <!-- 20261210033734-C25.md -->

## 0.243.8
<!-- at 2a419896 -->

- fix: Colours the lines a review's fold opens as its changes' lines are, names and labels no longer plain. <!-- 20261209052916-S410.md -->

## 0.243.7
<!-- at 05bc1695 -->

- fix: Opens a localhost link on the phone at the desktop's page, through Ruddr's server, rather than at the phone's own localhost, where nothing answers. <!-- 20261208204835-A254.md -->

## 0.243.6
<!-- at f1f44bbb -->

- fix: Keeps Codex's five hours and week in Providers and the status bar when its account's read tells only its resets, as they show after a restart. <!-- 20261209065955-S403.md -->

## 0.243.5
<!-- at 03cf873a -->

- fix: Closes a chat's card as its Role's Roles and teams… opens Roles and teams, so the card no longer stays over the view. <!-- 20261208230757-L374.md -->

## 0.243.4
<!-- at 05e0de5a -->

- fix: Turns back an agent's first claude.ai doc once, as its first artifact is, so a page goes on its chat unless you asked for claude.ai by name. <!-- 20261209042341-L376.md -->

## 0.243.3
<!-- at eb4c2d4b -->

- fix: Takes a chat out of Focus's Working and the phone's working count as soon as you pause it, a coordinator's members with it, while its turn goes on to its end. <!-- 20261208062231-S379.md -->
- fix: Keeps a message you send while a chat ends its turn before pausing under that turn's line, which goes on showing how long the turn has run. <!-- 20261208062231-S379.md -->

## 0.243.2
<!-- at 9b8c9b8e -->

- perf: Moves Today and Next's day as it scrolls or zooms without building it again on each frame or measuring its words again, builds again only what a team's change touches, and leaves it as it is as chats change and its agents' faces move, so a week of units no longer slows the app. <!-- 20261207180036-A244.md -->

## 0.243.1
<!-- at a581a856 -->

- fix: Starts a drag's selection at the words under the pointer in a page's note threads, a decision's thread, a code block scrolled sideways and every other list that scrolls, rather than at words below or beside them once it's scrolled. <!-- 20261208190042-A265.md -->

## 0.243.0
<!-- at 6001deea -->

- feat: Lets a coordinator move a unit's review to another reviewer with `ruddr unit move <unit> --review <member>`, while it waits for its reviewer or is back with its member, and gives the new reviewer the findings and answers it missed with its first `unit next`. <!-- 20261208162218-S395.md -->

## 0.242.0
<!-- at 5c272a76 -->

- feat: On the phone, a new chat's Role lists your team templates and Empty, and one picked opens New team as a sheet, each member a row whose tap raises its card. <!-- 20261207193739-A247.md -->
- fix: New team's From says how many agents Empty starts once a member is added to it. <!-- 20261207193739-A247.md -->

## 0.241.5
<!-- at c5a78264 -->

- fix: Starts Grok and Antigravity without the tools a role's `tools-off:` names, as Grok's `--disallowed-tools` and as Antigravity's own deny rules. <!-- 20261208071817-S386.md -->
- fix: Starts Grok without its grok.com connectors when its role says `connectors: off`. <!-- 20261208071817-S386.md -->

## 0.241.4
<!-- at 5aa8c679 -->

- fix: Names each chat a phone notification's words give by its number as the list names it, a team's member by its name in the team, as the desktop's notification does. <!-- 20261208032505-S376.md -->

## 0.241.3
<!-- at 519017de -->

- fix: Shows a chat's Threads door, counting the threads that wait on you, from the chat's first frame, on a fresh connection too. <!-- 20261208042201-S377.md -->

## 0.241.2
<!-- at fc58f965 -->

- fix: Stops an Antigravity launch whose rules can't be written, saying why, rather than running its agent without its role and Ruddr's skills, and a retry writes them again. <!-- 20261208072911-S385.md -->

## 0.241.1
<!-- at 0a34f5d0 -->

- fix: Opens a chat where you left it, at its newest line or up its thread, even when its latest turns hold only replies Ruddr leaves out. <!-- 20261208070422-A263.md -->

## 0.241.0
<!-- at 98b56f8a -->

- fix: Shows a unit's own steps alone in its sheet on the phone, with its item under them, whose tap opens the item's whole history in the sheet. <!-- 20261207231011-A225.md -->
- feat: Takes Android's Back one step back in a phone sheet that went a step deeper, as its ‹ does, such as a unit's item or Machine's project, and closes the sheet only from where it began. <!-- 20261207231011-A225.md -->
- fix: Opens a view a step deeper in a sheet or a panel at its top, as an item's history, a project in Machine or Add a Claude subscription, rather than as far down as the view before it stood. <!-- 20261207231011-A225.md -->

## 0.240.1
<!-- at 5e0c8200 -->

- fix: Keeps Codex's, Grok's and Antigravity's last usage reading across a server restart, Codex's resets with it, as Claude's, so Providers shows it with when it was read rather than no reading. <!-- 20261208052633-S381.md -->

## 0.240.0
<!-- at 75d58932 -->

- feat: Brings each sheet over the window down from its top, and back up as it closes, instead of growing it from what opened it. <!-- 20261207200958-A241.md -->
- feat: Raises Pause all's waits and the note dialog from the status bar and sinks them back into it, as Providers and This PC do. <!-- 20261207200958-A241.md -->

## 0.239.1
<!-- at 8d0bd8fd -->

- fix: Opens a decision from a tap anywhere on its line in a chat on the phone. <!-- 20261207212405-A250.md -->
- fix: Opens a page or a review from its agent's line in a chat on the phone, as the desktop does. <!-- 20261207212405-A250.md -->
- fix: Shows every icon's tip on a long press on the phone, a chat's doors, its team, its agent's avatar, the thread's round buttons, a new chat's ↻ and each Copy among them. <!-- 20261207212405-A250.md -->
- fix: Says a release mark's words on a tap in Today and Next on the phone. <!-- 20261207212405-A250.md -->
- fix: Answers a tap or a hold just beside the thread's round buttons on the phone while the scroll's thumb shows, as on the buttons themselves. <!-- 20261208001003-A256.md -->

## 0.239.0
<!-- at 5f56073a -->

- feat: Lists your Grok sessions and Antigravity conversations started outside Ruddr in Bring in, under their repository and by their own titles, else their first message, each one still open elsewhere coming in once you close it there and its agent here has it open. <!-- 20261208084445-S388.md -->
- feat: Counts what Grok and Antigravity keep for a project's folders in its disk, a session Grok archived too. <!-- 20261208084445-S388.md -->
- fix: Brings in a session started before its project's rename from the renamed folder, and counts a renamed project's Codex, Grok and Antigravity sessions in its disk under its new name, though they still name its old folder. <!-- 20261208084445-S388.md -->

## 0.238.2
<!-- at 2492e386 -->

- fix: Keeps the file, the commit or the lens a review showed when Reopen opens the new window. <!-- 20261207213035-A251.md -->
- fix: Says when a name has no definition, usages or implementations, in a review's code and in Files, where Ctrl+click or F12 on it showed nothing. <!-- 20261207213035-A251.md -->
- fix: Shows Ruddr's line of a usage limit in the chat of an agent that takes no subscription, as Codex, with when it resets, as a subscription's limit has. <!-- 20261208144304-S380.md -->

## 0.238.1
<!-- at 9158d6fa -->

- fix: The status bar's right end, New note to Pause all, always stands whole, and the agents that don't fit beside it fold into Providers' button, which counts them <!-- 20261207224327-L365.md -->
- fix: Moves a removed subscription's chats onto the one you add again under its name, so those its refused login stopped go on once the new login works, and its check settles with them. <!-- 20261208091327-S391.md -->

## 0.238.0
<!-- at 1f8231d3 -->

- feat: Refuses a done, a pass or a land whose `Leaves:` line names no unit of the team still to land, saying what it leaves; `Leaves: none` leaves nothing. <!-- 20261207234311-S373.md -->
- feat: Refuses a done, a pass or a land whose patch changes or drops a test pinned to a decision, as `(state-r3/p1 A)`, unless its done's `Changes:` line names the decision that changed its rule, saying which test; the land reads the test as the patch lands, a pin landed since its pass too. <!-- 20261207234311-S373.md -->
- feat: Tells the coordinator, once, as the last unit building a page's settled decisions lands, that the page's drawings wait for their audit. <!-- 20261207234311-S373.md -->

## 0.237.2
<!-- at 69c9e7cb -->

- fix: Lets a note on a page or a decision mention its own chat, which @ lists first, a team's coordinator as `coordinator`. <!-- 20261208054925-L372.md -->

## 0.237.1
<!-- at 1133d79e -->

- fix: Resumes at once the chats Codex's usage limit held once Reset now resets its windows, a minute apart, instead of leaving them until the reset Codex named. <!-- 20261208124755-S394.md -->

## 0.237.0
<!-- at 92e39d43 -->

- feat: Keeps each settled rule as a row until it is built: the navigator writes a doc's rules with `ruddr rows add`, a brief names the rows its unit builds in its `Builds:` line, its land marks them landed and tells the navigator which to check at which commit, and the coordinator hears once of a row still open a day after its decision settled, and of a gap. A Codex navigator runs its `ruddr rows` calls with no approval. <!-- 20261207210056-S372.md -->

## 0.236.1
<!-- at 3d9ab32b -->

- fix: A Ruddr page's head starts with ‹ back to Pages again, and a site's back arrow in its place is the same ‹ <!-- 20261208033337-L370.md -->

## 0.236.0
<!-- at 67c6eae6 -->

- feat: Lists Antigravity's commands in the box's / list, as its skills are, and removes the conversation agy opens to list them, so none is left in its history. <!-- 20261208090319-S389.md -->

## 0.235.0
<!-- at 01c9dcc7 -->

- feat: Reads Codex's and Antigravity's logins at start and once a day, as Claude's and Grok's are, so a login that's out opens "Log Codex in" or "Log Antigravity in" before any agent meets it. <!-- 20261208082442-S384.md -->
- fix: Brings a Codex or Antigravity agent whose login stopped it, while that login still works, back by itself on a new process, with no check. <!-- 20261208082442-S384.md -->
- fix: Opens an agent's login check when it waits at its own sign-in, as Antigravity started logged out does, where nothing said so, and brings it back once its login works. <!-- 20261208082442-S384.md -->

## 0.234.2
<!-- at 84f9801e -->

- fix: Lists the files Grok and Antigravity write in their chat's work, as Claude's and Codex's are, so their chat's review and Files hold the folders they wrote in, their chats from before too. <!-- 20261208083721-S387.md -->

## 0.234.1
<!-- at d7265e56 -->

- fix: The wheel over a page's threads scrolls the page as the wheel over the page does, as far and on the same curve <!-- 20261208050756-L371.md -->

## 0.234.0
<!-- at 0da2ac8a -->

- feat: Has a team's agents write their headline alone, with `ruddr state set now`, as the quiet skill and the coordinator's role now say: Ruddr writes a team's items from its units, and `ruddr state item`, `next`, `done`, `drop` and `set` of another block tell its agent so and write nothing. <!-- 20261207192207-S367.md -->
- feat: BREAKING. Retires flags: `ruddr state flag` writes nothing and says why, and `ruddr unit land` takes no `--flag`. <!-- 20261207192207-S367.md -->
- feat: Clears, once, every flag from the State panel and the notes the agents left as flags from Notes, keeping your own notes. <!-- 20261207192207-S367.md -->
- feat: Clears, once, the blocks a team's agent wrote by hand, keeping its headline, its facts and its units' items. <!-- 20261207192207-S367.md -->
- feat: Takes a done item out of a chat with no team once you've read it. <!-- 20261207192207-S367.md -->
- feat: Relaunches each running Claude at its next rest, on its own session, so a coordinator takes its role's round 3 lines. <!-- 20261207192207-S367.md -->

## 0.233.1
<!-- at 8f265763 -->

- fix: Tells an agent once, never twice, that one of Ruddr's skills changed, when its session compacts as Ruddr looks at its skills. <!-- 20261208092843-S392.md -->

## 0.233.0
<!-- at bd97cde4 -->

- feat: On the desktop, a chat's doors are their icons at every width, named in their tips, each count a badge on its icon's corner as on the phone, so nothing moves as a count comes or goes <!-- 20261208021221-L369.md -->

## 0.232.4
<!-- at 8fc3dae9 -->

- fix: Opens what a hover shows, a chat row's card, a review's blame, a name's definition, Reopen's list and the rest, only once the pointer rests on it for half a second, so a passing mouse opens nothing. <!-- 20261208010012-A259.md -->

## 0.232.3
<!-- at 77fed772 -->

- fix: A usage limit's line in the thread leads with its agent's own mark, Claude's as the status bar draws it, in place of an asterisk <!-- 20261208014149-L368.md -->

## 0.232.2
<!-- at cadc2f23 -->

- fix: Starts a Codex member fresh before its next unit even when it left a command running, so the unit reaches it in its fresh session without a nudge. <!-- 20261207173232-S368.md -->
- perf: Makes a review's worktree once, as it's handed, while its reviewer's fresh start waits for a Claude task to end, rather than every second. <!-- 20261207173232-S368.md -->

## 0.232.1
<!-- at 8c50e580 -->

- fix: Selecting to a line's end in the message box paints its text only, never on to the box's edge <!-- 20261208012628-L367.md -->

## 0.232.0
<!-- at 5401ab7b -->

- feat: Ctrl+` in the agent's terminal goes back to the chat when the terminal doesn't hold your keys, and gives them back first when it does <!-- 20261208003049-L366.md -->

## 0.231.1
<!-- at 9acf10c7 -->

- fix: Every tip is drawn on the ink as the pages draw it, with a control's corner, its plain words as its keys' are, on the desktop and on the phone <!-- 20261207221827-L358.md -->

## 0.231.0
<!-- at 11a88a8e -->

- feat: Opens a link in an agent's terminal with Ctrl+click, or a tap on the phone, an address broken over lines read whole. <!-- 20261207202726-A252.md -->
- feat: Copies what you select in an agent's terminal with Ctrl+C, an address broken over lines as one line, and sends Ctrl+C to the agent only with nothing selected. <!-- 20261207202726-A252.md -->

## 0.230.4
<!-- at a5ebe023 -->

- fix: An agent you opened in Machine stays open as the list moves it between the four and N more, and a project's Overview shows Archived's count beside it and brings its rows into view as they open <!-- 20261207220107-L362.md -->

## 0.230.3
<!-- at a7d422ea -->

- fix: A page's note outline follows what a scroll brings under the pointer, a picked option's ring is the accent's, an answer waiting for Send notes asks for a note or another pick, and a panel's head at its least folds + and its sites into ⋯, its ✕ whole <!-- 20261207204709-L361.md -->

## 0.230.2
<!-- at d9687cf1 -->

- fix: Shows the images of your note or write on a page on its line in the chat, as under your messages. <!-- 20261207181027-A249.md -->
- fix: Keeps the side panel's head as tall as a chat's head in two rows beside it, so their borders meet on one line. <!-- 20261207181027-A249.md -->
- fix: Opens a chat you left scrolled up where you left it, even when more than a page came while it was closed. <!-- 20261207181027-A249.md -->

## 0.230.1
<!-- at baa0c385 -->

- fix: A file opening in a review, a review's changes, a diff in History and New team's rows show the same working face as a chat while they're on their way, where they'll come, not a small line at the top, and what comes rises in as the face goes. <!-- 20261207165055-A242.md -->
- fix: Wherever a view waits with its face in its middle, what it read rises in under the face as the face rises away, not fading in its place. <!-- 20261207165055-A242.md -->
- fix: A definition or a tip in the code that couldn't be read says why under the still face, not on a small line. <!-- 20261207165055-A242.md -->

## 0.230.0
<!-- at 9d41a984 -->

- feat: Reads each Claude and Grok login's status at start and once a day, each subscription's with its own token or login file, so a login that's out opens "Log Claude in" before any agent meets it, and one that runs out within three days opens "Log Claude in before Jan 5" under Not blocking. <!-- 20261207212254-S371.md -->
- fix: Gives a Claude subscription on its own token a login check of its own, "Log Claude in on Second", in the chat on it, where it shared Main's, and a turn on Main settled it. <!-- 20261207212254-S371.md -->
- fix: Brings an agent whose login stopped it, while that login still works, back by itself on its session, model and effort, with no check, where it waited at its login prompt until you logged in. <!-- 20261207212254-S371.md -->

## 0.229.5
<!-- at ba986bf2 -->

- fix: A review's list stands wider beside its code, Go to on the page's ground, and a PR's Conversation marks a force push with a dashed ring, its review's pencil editing the drafted summary. <!-- 20261207190346-L360.md -->

## 0.229.4
<!-- at 5dd86315 -->

- fix: Keeps the blank lines of a message you send Claude with an image, where Claude dropped every one as it attached the image. <!-- 20261207231014-S369.md -->
- fix: Names where a file Codex moved went, as "Moved a.txt to b.txt", where its line named only the file it left. <!-- 20261207231014-S369.md -->

## 0.229.3
<!-- at 0e23ccee -->

- fix: Zooms Today and Next's day on the phone as two fingers pinch it, rather than moving it with one and selecting its words with the other. <!-- 20261207185022-A253.md -->

## 0.229.2
<!-- at 92a9778d -->

- fix: Keeps a paused team paused across a server restart when a unit came for a member as the team paused: the unit waits until you resume that member. <!-- 20261207192323-S370.md -->

## 0.229.1
<!-- at 9f307b09 -->

- fix: A review's open threads ring their lines in the gutter and stand raised in their shadow, before you enter them. <!-- 20261207175540-L359.md -->

## 0.229.0
<!-- at fda3c2f5 -->

- fix: Gives an item's history a line only when something changed: its own words written again, or a unit's step that leaves its unit where it stood, add none and leave the item read, and the repeats items hold already read as none. <!-- 20261204122007-S331.md -->
- feat: Shows each file's language mark before its name in Code's tree, the path bar and Go to: Dart's diamond and YAML's square. <!-- 20261207160524-A243.md -->

## 0.228.0
<!-- at 359d16af -->

- feat: Says when each of Claude's combined bars in Providers next resets, and names each subscription's reset as the pointer rests on those words, in place of "in all" and "Second back …". <!-- 20261207140356-A238.md -->
- feat: Says how much faster a window could go and still last to its reset as the pointer rests on its pace mark, as "with room for 2.4× this pace". <!-- 20261207140356-A238.md -->
- fix: Stops showing a pace mark, and saying "at this pace", for a window with nothing left or of a subscription that's out, on the desktop and the phone. <!-- 20261207140356-A238.md -->
- feat: Shows each window in the phone's Providers on one line, saying when it resets as "1d 12h", and a tap on its row shows what resting on it shows on the desktop. <!-- 20261207140356-A238.md -->
- feat: Draws a subscription's plan chip in Providers without a border, its ground showing as the pointer rests on it. <!-- 20261207140356-A238.md -->
- feat: Sends a page's waiting notes with ⌘+Enter from inside the page too, on a Mac, read from the key itself. <!-- 20261207142923-L356.md -->
- feat: Raises Providers and This PC from behind the status bar at their full size, and sinks them back into it as they close, instead of growing them from its corner. <!-- 20261207143316-A240.md -->
- fix: Presses a message's Enter again only once hc has pressed its own, so a slow send no longer gives Claude two Enters, the second of which could pick a picker's first option. <!-- 20261207151743-S365.md -->
- fix: Spans the screen with a new chat's card on the phone, as every sheet does, where it stopped short of the right edge. <!-- 20261207152457-L357.md -->

## 0.227.1
<!-- at 588dbd3d -->

- fix: Keeps units built one over another together in a land: when one doesn't apply, it goes back to its member and the others stay passed, out of the queue, and when their check fails, each goes back, so none is checked or lands apart. <!-- 20261207095218-S361.md -->

## 0.227.0
<!-- at e3319cde -->

- feat: Lets an agent tidy your chats and projects when you ask it, with `ruddr chat ls`, `rename`, `archive` and `delete`, and `ruddr project new`, `rename`, `colour` and `note`, each change shown in its chat as done on your ask. <!-- 20261206163927-S358.md -->
- feat: Shows each change an agent makes to your chats and projects on your ask as a line in its chat, such as "Renamed this chat to “Payments” · on your ask". <!-- 20261207000907-A237.md -->

## 0.226.0
<!-- at 32bb8d72 -->

- feat: Lets a new chat start in No project, in a folder of its own, its chat grey and naming no project, listed in Chats alone. <!-- 20261207041857-A232.md -->

## 0.225.0
<!-- at 8ebb1c28 -->

- feat: Says where a chat's agent answered your notes on its reviews, pages and decisions: its row names the newest reply until you read it, and a bar over its box holds a chip for each, which opens that reply. <!-- 20261207005333-A236.md -->
- feat: Ctrl+Enter sends a page's waiting notes from inside the page too, on Windows <!-- 20261207055747-L355.md -->

## 0.224.1
<!-- at e00a0b3e -->

- perf: Opens each chat after a restart without waiting for its transcripts to be read again from their start, as the server reads each one on from where it last stopped. <!-- 20261206191430-S354.md -->

## 0.224.0
<!-- at 84293102 -->

- feat: Lets an agent whose folder is in no git repository start, open and publish its pages there, with `ruddr page new` and `ruddr page open`, its folder standing for the repository. <!-- 20261206190429-S355.md -->

## 0.223.0
<!-- at 60ae7e4e -->

- feat: A member's lane and reviewer come from its role's file, which team.yaml only overrides; `ruddr team check` reads both after an edit and prints each member's, and `ruddr agent ls` names each member's role file <!-- 20261206191533-L349.md -->

## 0.222.0
<!-- at ddbecf84 -->

- feat: Turns Send notes gold while your notes wait to go, and a thread whose words wait to go says Not sent and waits on your Send, not on you, unless a reply, or a comment on GitHub, came after them. <!-- 20261206144323-A205.md -->
- feat: Sends the waiting notes of the page or review on screen with Ctrl+Enter, which Send notes' tip names, unless a box or the page's own view has the keys. <!-- 20261206144323-A205.md -->

## 0.221.0
<!-- at 21165399 -->

- fix: Stops showing a command running in a Codex chat once its script ended, so a team's member is handed its next unit after a restart. <!-- 20261206215933-S360.md -->
- feat: Wakes a unit's coordinator when its member rests without being handed it, as it does for a stalled unit in hand. <!-- 20261206215933-S360.md -->
- fix: Keeps a Codex call in its chat, ended, while its script runs on past its first output, until that script ends or a command it started ends after it. <!-- 20261206215933-S360.md -->

## 0.220.0
<!-- at 98d2c40c -->

- feat: Makes its page's one thing at one click on +, with no menu: a new chat in Chats, in the open chat's project, and a new project in Projects. <!-- 20261206202508-A233.md -->
- feat: Gives Bring in its own button beside Chats' +, on the desktop and the phone. <!-- 20261206202508-A233.md -->
- feat: Removes the other ways in that + made, each now its page's +: the Overview's +, New chat in a project's menu, New project at the foot of the projects, and the phone's New note, a note there starting from a project's Notes. <!-- 20261206202508-A233.md -->

## 0.219.0
<!-- at 6ee74954 -->

- perf: Shows a coordinator's history in about the time the other chats take, its pages, decisions and state read beside each other, and its items no slower for how often they moved since you last marked them all read. <!-- 20261206151737-S352.md -->
- feat: Adds `ruddr team report`, which gives your team's units of the last day, or since a date with `--since`, each with its rounds, its findings by kind and each round's tokens by member. <!-- 20261206190650-S357.md -->

## 0.218.0
<!-- at 173b86de -->

- feat: Keeps a review's threads open until you resolve them, each showing your note, N more and the newest reply, and a resolved one on its line. <!-- 20261206172923-A235.md -->
- feat: A coordinator starts a member on a model and effort of its own with `ruddr agent start <role> --model M --effort E`, from its first turn; one its agent lacks is refused before anything starts <!-- 20261206203254-L351.md -->

## 0.217.0
<!-- at f6508a92 -->

- feat: Resumes an Antigravity or Grok chat by itself after a lost connection, a full service or a spent limit, as Claude's and Codex's chats resume. <!-- 20261206200704-S359.md -->

## 0.216.0
<!-- at 032a9d71 -->

- feat: Starts a team from a new chat's Role, which lists your team templates under the roles, each with how many agents it starts, then Empty, and opens New team on the one you pick, in the chat's project. <!-- 20261206160228-A234.md -->
- feat: A coordinator sees a member's last lines, as its terminal shows them, with `ruddr agent peek <name>`: under a line with its state, its unit and its shells running, and without hc's own commands <!-- 20261206195159-L350.md -->

## 0.215.3
<!-- at c72584de -->

- fix: Puts Sold by Paddle back at the end of the one line of small print under ruddr.sh's plans, which now says your agents run on your own plans with their providers. <!-- 20261206155817-C17.md -->
- fix: Counts Gemini and Grok among the agents Ruddr runs, in the line ruddr.sh shows once you say which agents you use. <!-- 20261206155817-C17.md -->

## 0.215.2
<!-- at 4cecb1a1 -->

- fix: A site that can't open shows Ruddr's page alone on Windows, never Edge's error page before it <!-- 20261206172914-L352.md -->

## 0.215.1
<!-- at 3ed81910 -->

- fix: Keeps a review's ask waiting on you until you look at the review, so a chat's preview, or the review's card in its chat, no longer clears it. <!-- 20261202045318-A199.md -->
- fix: A skill of Ruddr's that changes reaches each agent running an older copy of it at its next rest, while its background tasks run too, and again after a compaction puts the older copy back, until it loads the new one. <!-- 20261206163433-L348.md -->

## 0.215.0
<!-- at 5f48f6fa -->

- feat: Draws a Grok chat's context against the window its session runs with, as its model's context setting names it, such as 272k; a model with none shows its count alone. <!-- 20261206065300-S348.md -->

## 0.214.2
<!-- at 1a8cd748 -->

- perf: Shows each chat's history after a start as soon as its own state is read, no longer behind a write of the state or another chat's state, which held most chats about 10 s. <!-- 20261206095707-S349.md -->

## 0.214.1
<!-- at bbcca7b3 -->

- fix: A note's link in the chat opens its thread as its row in a review's Threads does, the list folding away to show its card, in an open review and a closed one. <!-- 20261206084652-L347.md -->
- fix: Moves each unit on its coordinator's Today and Next as it steps, where they kept showing it as it was until the app connected again. <!-- 20261206094815-S350.md -->

## 0.214.0
<!-- at 6646c505 -->

- feat: Lists each of Grok's own models with the efforts it takes, read from `grok models` and its model cache, and names its default from its `config.toml`. <!-- 20261206043640-S318.md -->
- feat: Shows Grok's month of usage, from `grok usage --json`, on Providers and the status bar. <!-- 20261206043640-S318.md -->
- feat: Lists Grok's skills and built-in commands in a Grok chat's box, a file going to it as `@path`. <!-- 20261206043640-S318.md -->
- feat: Opens "Log Grok in" when Grok stops on its sign-in, and relaunches each Grok chat it stopped once `grok whoami` says it's logged in again. <!-- 20261206043640-S318.md -->

## 0.213.0
<!-- at 61572d76 -->

- feat: Sets up its server at its first start on Linux and Windows, with the `install.sh` it carries, the status bar saying "Setting up the server…" while it runs. <!-- 20261204180920-S282.md -->
- feat: Updates a server older than the one the Linux or Windows app carries, once a start, the status bar saying "Updating the server…" until it runs the new one. <!-- 20261204180920-S282.md -->

## 0.212.0
<!-- at 15f18da7 -->

- feat: Opens a closed review on its threads alone, your review's summary among them, each with the drafts it held, the chosen thread's card standing where its code stood with its lines as its note kept them, its head saying merged or closed, and reads nothing of its code. <!-- 20261204184007-A218.md -->
- feat: Adds Reopen to a closed review, in Post review's place, which opens it again and reads its code anew. <!-- 20261204184007-A218.md -->
- feat: Links a closed PR's Conversation to the PR on GitHub, and offers no Post review or new draft on it, a Post sheet left open saying why the server refuses. <!-- 20261204184007-A218.md -->
- perf: Shows each chat's history as soon as its own model is built after a start, no longer behind another chat's slow one. <!-- 20261206064740-S347.md -->
- perf: Reads only the transcripts a Codex chat's page reaches for the commands its agent left running, no longer all of the chat's on every page, which took a chat of many sessions tens of seconds per page. <!-- 20261206064740-S347.md -->

## 0.211.0
<!-- at d80897ba -->

- fix: Gives an Antigravity chat Ruddr's skills and its role as the rules of a plugin of its own, so nothing is typed before your first message or after a compaction, and Antigravity's first turn answers your request. <!-- 20261205030346-S337.md -->
- feat: Gives a running Antigravity chat a new role at once, at its next turn, with no relaunch. <!-- 20261205030346-S337.md -->

## 0.210.0
<!-- at 9d656dc4 -->

- fix: Draws a chat's live line from the step the server decides, so it names a poll's command, a call at its output or through a thinking at once and as the server says it, rather than reading it again from the thread. <!-- 20261205075847-A227.md -->
- feat: Draws the live line of a turn run in a side thread in that thread's card, under its latest reply even while the card folds the rest, as the chat draws its own, while the chat's line says Working. <!-- 20261205075847-A227.md -->
- fix: Holds what arrives in a chat's thread card or its whole panel while you read up, as the chat does: it waits below, unread and marked by To the latest's dot, and opens in once you're back at the foot, so nothing moves under you. <!-- 20261205075847-A227.md -->

## 0.209.3
<!-- at a5e9ec28 -->

- fix: Ends a lost connection's line at its turn's own end, and as it ended, back or interrupted, when the server reads that end late, as after a restart, no longer at the moment the server read it or for a reason unknown. <!-- 20261206005016-S346.md -->
- fix: Ends a lost connection's line at the time of the failure that took it over, a usage limit, the login or one Ruddr doesn't resume, no longer when the server read it. <!-- 20261206005016-S346.md -->
- fix: Keeps trying a lost connection whose try failed again during a server restart, once the server reads that failure, where it closed the line as back. <!-- 20261206005016-S346.md -->

## 0.209.2
<!-- at 943628af -->

- fix: Resumes a paused member when a unit comes to wait on it, as a message to it does, and gives it the unit once it's back. <!-- 20261205171726-S344.md -->
- fix: Names a paused member `paused` in `ruddr agent ls`, where it read `starting`. <!-- 20261205171726-S344.md -->

## 0.209.1
<!-- at 1408fb42 -->

- fix: Draws a decision's Send in ink while it sends a note alone, keeping gold for an answer and a check's Done. <!-- 20261205110701-L344.md -->
- fix: Ends a lost connection's line where its try got through when the server restarted during that try, no longer where the server read it. <!-- 20261205121755-S343.md -->
- fix: Keeps a closed review under Work's Reviewed when you wrote in a thread its agent opened, or edited the draft for GitHub that stands there, as for a note of yours, whether its PR closed it or `ruddr review close` did. <!-- 20261205185538-S345.md -->

## 0.209.0
<!-- at 629a525f -->

- feat: Runs Grok as an agent, started trusted in its folder with its role as its rules, and resumed on the model and effort it ran with. <!-- 20261204030031-S317.md -->
- feat: Shows a Grok chat's words, notes and calls live, as Grok writes each step, with its turns, compactions and title. <!-- 20261204030031-S317.md -->
- feat: Answers Grok's own Allow? dialog from its card, a reject with your words included, and types a pick as one `/model` line. <!-- 20261204030031-S317.md -->

## 0.208.2
<!-- at d0195f7e -->

- fix: A note you resolve without opening its answer waits on you no more, nor again after Ruddr restarts <!-- 20261205021659-L338.md -->

## 0.208.1
<!-- at 1bad2977 -->

- fix: Names the same step on a Codex chat's live line whether it's read live, after a restart or from any page: a poll names the command it waits on, after a note too, a thinking between two steps leaves the call it ran, and a script's source never shows, its file or its tool's argument naming the step once it lands. <!-- 20261204203650-S336.md -->
- fix: Says Working on a chat's live line back from an Allow? or a question, until its agent's next step, unless the call it allowed still runs, and still after a server restart. <!-- 20261204203650-S336.md -->
- fix: Names on a chat's row the command a Codex poll waits on, as its live line does, never the newest command left running instead, and names no command a script builds in a variable until it ends, while it still counts as running. <!-- 20261204203650-S336.md -->

## 0.208.0
<!-- at 09fc2037 -->

- feat: Names a page once in its bar, its title then its version, with the chat that holds it and its file in the title's tip, a file of the project keeping its path after its title and a narrow panel cutting the title rather than the version. <!-- 20261205022309-A229.md -->
- feat: Names no chat, and no file in `.ruddr/pages/`, under a page's title on the phone, where a file of the project shows its path before the version, and no chat in a review's bar. <!-- 20261205022309-A229.md -->
- feat: Folds a page's tools to their icons, then into ⋯ in the order Note, Send notes, Seen, the notes' switch and Threads, in a panel too narrow for them beside the page's version. <!-- 20261205022309-A229.md -->

## 0.207.0
<!-- at 3fe8e6cd -->

- feat: Opens a review that waits on you at the first reply that waits, its file at its lines and its thread open, from Not blocking, from Work's Waiting on you and from its card in the chat. <!-- 20261205061149-A230.md -->

## 0.206.0
<!-- at 7d52b527 -->

- fix: Types your message into Claude without its text-direction marks, such as a left-to-right mark pasted with a file name, which made Claude ignore its Enter; shows it sent once Claude takes it, a Windows line break or an invisible character in it included; and says Not sent of one Claude's box still holds 10 s on, whose Send again presses Enter for it, while a new message of yours comes back to its box with why, as it would join it. <!-- 20261204204557-S335.md -->
- fix: Brings a message you sent to a paused agent back to your composer when the server refuses it once the agent is up, as Claude's box still holds one of yours that wasn't sent, and says Not sent, with Send again, of one left in that box. <!-- 20261204231932-A228.md -->
- feat: Says why under a chat's message box, "Not sent: " and the server's reason, when a message you send there comes back refused, until you send again. <!-- 20261204231932-A228.md -->
- fix: Widens the email field of ruddr.sh's early-access form to the whole width of the hero's column where it stands beside the app, with Get early access under it on the right, so a long address shows whole. <!-- 20261205023203-C14.md -->
- fix: Says under ruddr.sh's plans that the 7-day trial becomes available once Ruddr is released, with no heading promising seven days free, and Sold by Paddle on a line of its own. <!-- 20261205033821-C15.md -->
- feat: Keeps each click on ruddr.sh's question after joining, Which agents do you use?, with no Send, and says whether Ruddr runs what you chose. <!-- 20261205040606-C16.md -->
- fix: Lets go of a message you sent with images once Claude took it, though Claude dropped its blank lines, so it no longer shows as on its way, and clears one already stuck so at the server's next start. <!-- 20261205052718-S340.md -->

## 0.205.0
<!-- at 029af532 -->

- feat: Marks a closed review's row under Work's Reviewed as merged or closed, on the desktop and the phone, with a dot, counted in Code's count and the chat's Code door, while its agent's answer to your note waits unread. <!-- 20261204173545-A202.md -->
- feat: Keeps where a Work row stands, merged or closed and why it waits on you, whole after its title or its agent, which are cut short first. <!-- 20261204173545-A202.md -->
- feat: Shows a review's close in its chat, as `#191 merged: its review closed` or, closed by its agent, `Review measure tokens closed`, a click opening the review. <!-- 20261204173545-A202.md -->

## 0.204.0
<!-- at da64f0fb -->

- fix: The quiet skill tells agents that `·` is a whole message alone, so none ends its words with a stray dot <!-- 20261205030339-L340.md -->
- feat: The ruddr skill tells agents to open the review of a pull request they open in the same turn, with `ruddr review open`, and to open one when you ask to see a change <!-- 20261205032351-L341.md -->

## 0.203.0
<!-- at b0908365 -->

- feat: Lets an agent open a note of its own on its review's lines, or on the review itself, with `ruddr note open`: a thread the owner answers as one of their notes, which the agent answers with `ruddr note reply`. <!-- 20261204151520-S333.md -->
- feat: Shows the note an agent opens on its review, with `ruddr note open`, on the lines it's on or with the review's threads, with the face of the chat whose agent wrote it and unread until you see it, and lets you answer and resolve it from its card as one of yours, on the desktop and the phone. <!-- 20261205122759-A231.md -->

## 0.202.1
<!-- at aaf029e2 -->

- fix: Keeps a chat's thread where it is as you select its words, however far up you've scrolled, and starts the selection at the word you pressed. <!-- 20261204154040-A226.md -->
- fix: Lets a drag select the words it passes over in a wide table, scrolled sideways or not, its last row included, the table's sideways bar taking only a press on its thumb. <!-- 20261204154040-A226.md -->

## 0.202.0
<!-- at d1a2cbeb -->

- feat: Restarts the server once from the Mac app's own build when you open an app newer than the server it carries, the status bar saying "Updating the server…" until it runs that build. <!-- 20261202233442-S309.md -->

## 0.201.0
<!-- at 0d56db6a -->

- feat: A thread's messages come in under its agent's face as a chat's history does: in the middle of a thread given the whole panel while none has come, and at the top of its card or its whole view while earlier ones come, in place of their line <!-- 20261204122049-L324.md -->
- feat: An Antigravity chat takes the title Antigravity gives its conversation, and each /rename's, until you name it <!-- 20261205011642-L337.md -->

## 0.200.0
<!-- at ff7289c3 -->

- feat: Finds any of an agent's models from ⋯ at the end of its card's models, the tabs turning into a search with its models under it, Latest then Others. <!-- 20261204002220-A191.md -->
- feat: Gives the card's effort a stop for each level the chosen model takes, none for a model that takes none, and a model picked that doesn't take the effort takes the highest it takes below it, else its lowest. <!-- 20261204002220-A191.md -->

## 0.199.0
<!-- at 88431829 -->

- feat: Draws Threads' filter, Code's switch, a review's keys and the timeline's zoom as the rail's All and Focus, in a track at its size, with Threads' and the Code door's on a row of their own under the panel's title. <!-- 20261204053513-A222.md -->
- fix: Counts what WSL's disk holds on C: by the space its image takes there rather than its file's length, so the Machine panel and the disk report follow a trim, and Windows' own share is no longer short by the difference. <!-- 20261204144520-S332.md -->

## 0.198.1
<!-- at 678f3c31 -->

- fix: Quotes an outdated GitHub thread's lines in a pull request's review as they were when its first comment was written, as an outdated note's are, in its file's pile and under its row in Threads. <!-- 20261204031244-A223.md -->

## 0.198.0
<!-- at 1b2fb04f -->

- feat: BREAKING. Removes the Cursor agent: no chat, role or `ruddr agent start` runs on Cursor any more, and Providers no longer reads its usage. <!-- 20261203182026-S316.md -->
- chore: At the next install, takes Ruddr's entries out of your `~/.cursor/hooks.json`, leaving yours as they were, and Cursor's reader and hooks out of the service's folder, or the Mac app's data folder. <!-- 20261203182026-S316.md -->
- feat: Rounds every button, tab, field and row by 3/14 of its height, and every box by its kind, 10 in the page, 12 for what floats and 16 at the top of the phone's sheets, so all of them read alike, the ink buttons' round ends gone. <!-- 20261204043708-A221.md -->

## 0.197.1
<!-- at 076506d7 -->

- fix: Going to a thread whose lines cross two changes pulses both as the code lands on them, not only the first's <!-- 20261204055206-L333.md -->

## 0.197.0
<!-- at 3a854cf9 -->

- feat: Opens a review's file picked under Waiting on you at its first thread with an answer you haven't read, in the file's order, resolved or not; on the phone, at its lines with the thread's sheet over them. <!-- 20261204030647-A215.md -->

## 0.196.2
<!-- at 6015f072 -->

- fix: Your answer on a decision reaches its agent ending with the command that settles it, so an answer acted on no longer stays answered <!-- 20261204052948-L332.md -->

## 0.196.1
<!-- at 001038fe -->

- fix: Names each step on a chat's line as its agent takes it: a Codex or Antigravity chat's newest note until its next call, then that call, or its change to its state or message to its team as its run draws it, which stays once it ends until the next step, and while Codex polls a command it left running, the command it polls, never the poll. <!-- 20261203221543-S321.md -->
- fix: Keeps a command Codex left running in the run as one line until it reports back, its report naming the chat's line only when Codex took no other step since it started or last polled it. <!-- 20261203221543-S321.md -->

## 0.196.0
<!-- at 4199c7c2 -->

- feat: A page's state is shot alone at the size and theme of the app's capture, with `ruddr page shot`, so a drawing is redrawn until it matches the app <!-- 20261202123758-L305.md -->
- docs: The design kit draws the rest of the app's surfaces as the app does, its cards, heads, menus, panels, notes and phone among them, each matched to the app's capture of it <!-- 20261202133258-L306.md -->

## 0.195.3
<!-- at 32869158 -->

- fix: On the phone, scrolling the agent's terminal no longer brings the keyboard up <!-- 20261204041330-L331.md -->

## 0.195.2
<!-- at eddfc41a -->

- perf: Runs about a third fewer git commands in each land, unit review and patch check, so a land takes less of the machine. <!-- 20261203110616-S312.md -->

## 0.195.1
<!-- at 23ca8b2f -->

- fix: Keeps each subscription's last windows, Main's too, across a server restart, so Providers and the combined Claude bar show what they showed before it until a newer reading. <!-- 20261203155819-S315.md -->
- fix: Delete's words read white on the light theme's red, where black words read poorly <!-- 20261203205300-L329.md -->

## 0.195.0
<!-- at 5b8a5939 -->

- feat: Shows a page's agent's face over its view while the page loads, once the load has taken half a second, keeping the face its reading already showed, and fades the page in as it goes. <!-- 20261202155946-L308.md -->
- fix: Antigravity's edits and writes of a file lead their lines with the file's name, as its reads do <!-- 20261204030005-L327.md -->

## 0.194.0
<!-- at 4e77d498 -->

- fix: Lets Start fresh go on an agent resumed or relaunched before its first turn, as Codex is until you write to it, keeping the session it resumed for Undo, which works before the fresh agent's first turn too. <!-- 20261203144754-S314.md -->
- feat: Picks a model that takes no effort, as Claude's Haiku 4.5, with none: its pick types its model alone, and the chat's line and `ruddr agent pick` name its model alone. <!-- 20261204021513-S324.md -->

## 0.193.0
<!-- at 9fda6907 -->

- feat: Keeps a row for each new chat you leave with words in its box, Draft: before them, by when you last wrote in it, which opens it again with its words, until you empty its box or discard it from its menu. <!-- 20261201182446-A206.md -->
- feat: Keeps the chats you wrote in within the last three hours under Focus's Working and new, after those working or with news, the one you wrote in last first. <!-- 20261203151716-A217.md -->

## 0.192.0
<!-- at 6b222250 -->

- feat: Holds a reviewer's findings to their kinds: from round 2, `ruddr unit findings` refuses a blocker that says neither `meets:` nor `regression:`, and findings with no blocker; nits and flags alone are refused at any round. <!-- 20261203001836-S310.md -->
- feat: Lets `ruddr unit pass` take a note of its nits and flags, which comes to the coordinator under the pass's line. <!-- 20261203001836-S310.md -->
- feat: Parks a unit at its coordinator when its reviewer gives findings from its fourth round on, to land with its flags or split. <!-- 20261203001836-S310.md -->

## 0.191.2
<!-- at b5dd0f6c -->

- fix: Keeps the whole border of a chat's chip on a message's first line wherever the thread rests, where a scroll position once cut its top. <!-- 20261203162918-L325.md -->

## 0.191.1
<!-- at 4cf00735 -->

- fix: Counts a Claude subscription out of its week as none in the week's figure in all, even when its usage hasn't been read since a restart, so Providers and the status bar show only what chats can still use. <!-- 20261203140018-A220.md -->

## 0.191.0
<!-- at 80da9712 -->

- feat: Closes a PR's review once its PR merges or closes, with a line in its chat, keeping it under Work's Reviewed while it holds your notes and taking it off otherwise, never while your notes wait for its agent's answer. <!-- 20261201142757-S291.md -->
- feat: Lets an agent close a branch's review once its work is done, its own work's or one opened with `--branch`, with `ruddr review close`, under the same rule, as `ruddr review open` now tells it when it opens one. <!-- 20261201142757-S291.md -->
- feat: Keeps a closed review's threads, each with the lines it was written on as an outdated thread shows them, and not its code, so it closes and opens from Reviewed after its checkout or branch is gone, and Post sends nothing from it, its PR a link away on GitHub; opening it again reads its code again. <!-- 20261201142757-S291.md -->

## 0.190.0
<!-- at fc9b3022 -->

- feat: Carries the server inside the Mac app, registered as a login item you can switch off in Login Items, which fills its own data folder from the app and puts `ruddr` in `~/.local/bin`. <!-- 20261202215734-S308.md -->

## 0.189.3
<!-- at 22fa3864 -->

- fix: Draws a chat's history and its cards as you open it while the app comes back after an install, a member's history above its new turn too, never leaving it on "Reading the history…". <!-- 20261203144639-A219.md -->

## 0.189.2
<!-- at f18a3b7f -->

- fix: Keeps the window as it was while the server restarts on its own word, saying it can't reach the server only once a minute passes without it. <!-- 20261202183603-A212.md -->
- fix: Keeps a message you sent on its way while its answer is lost to a restart, so it's typed once, and says it wasn't sent only when the caught-up server holds no record of it; a note sent to an agent is that chat's message, on its way there the same. <!-- 20261202183603-A212.md -->
- fix: Keeps each figure of the status bar and Providers a server's new reading hasn't read yet, each subscription's windows too. <!-- 20261202183603-A212.md -->

## 0.189.1
<!-- at 9dbbb548 -->

- fix: Keeps a Codex session open elsewhere, as in Codex Desktop, waiting to come in until you close it there, where another process ending as Ruddr looked could bring it in at once. <!-- 20261203201559-S320.md -->

## 0.189.0
<!-- at edcdde8b -->

- feat: A chat's history comes in under its agent's face, which rises ahead of it and leaves at the top: as the chat opens, as older messages come at its top, in place of their line, and above its live line <!-- 20261203151607-L323.md -->

## 0.188.1
<!-- at b75dbf8d -->

- fix: Lands a commit or unit that touches no part next, after the check under way, ahead even of lands moved or called with `--first`. <!-- 20261203012805-S311.md -->
- fix: A page's ✕ is one small, discreet button on its tab and in its head, its ground fading in under the pointer on both <!-- 20261203143122-L322.md -->

## 0.188.0
<!-- at 0fadf478 -->

- feat: Takes what you send in your voice only with the token your app was given at pairing, the same on every OS, in place of reading the caller's process: your desktop app pairs at its first connection after the update and your phone by a code the server pushes to it, with nothing to type. <!-- 20261130213508-S269.md -->
- feat: Adds `ruddr pairing reset`, for your own terminal, which clears every pairing when another took it before your app, and your apps pair again by themselves. <!-- 20261130213508-S269.md -->
- fix: The reviewer role Ruddr ships names no model or effort, so a reviewer started from it takes your Codex defaults, and an install updates it unless you edited it <!-- 20261130221033-L275.md -->
- feat: A land refuses a unit that another not landed is built over, naming it, unless --alone says it stands alone, and ruddr unit move --out takes a land that waits back out of the queue, its units passed still <!-- 20261130222609-L276.md -->
- fix: A file, commit, unit or lens you open in a review lands on its first change without flashing it, as the review's own open does; going to a change still flashes it <!-- 20261201001841-L284.md -->
- fix: Tells each running Claude, at its next idle moment, when one of Ruddr's skills it loaded has changed since, so it loads the new text again instead of keeping the old one through its compactions and relaunches. <!-- 20261201123459-S289.md -->
- feat: Keeps the page beside the sites it opened, in the side panel's one-row head: its title at the left, the sites as tabs after it, and the globe + after the last. <!-- 20261201154217-A203.md -->
- feat: Lets the page's title close the page alone, by the × that shows while the pointer rests on it, the sites staying open. <!-- 20261201154217-A203.md -->
- feat: Opens a new site right after the one on screen, its field widening over the tabs as they fold to their icons. <!-- 20261201154217-A203.md -->
- feat: Walks only the site's own history with the head's ←, and goes up to the chat's Pages by its Pages door or Escape, as the page's back arrow is gone. <!-- 20261201154217-A203.md -->
- feat: Keeps a chat's row on its own line, its latest message or the stop or Allow? holding its turn, whatever decisions, checks or reviews wait there, which its counts and card still show. <!-- 20261201173529-A200.md -->
- feat: Removes the count beside Chats' Focus lens. <!-- 20261201173529-A200.md -->
- feat: Opens a link you middle-click in a site in a new tab behind the one on screen, and closes a tab you middle-click. <!-- 20261201174930-A209.md -->
- fix: Opens a link that asks for a new window in a new tab in front, rather than in place of the page you were on. <!-- 20261201174930-A209.md -->
- feat: Opens a link you Shift+click in a site in a Glance over the panel, the page under it dimmed, which ✕, Escape or a click outside close, and Open as a tab keeps as a tab. <!-- 20261201174930-A209.md -->
- feat: A chat's row shows up to nine working members' faces; past nine, eight and a moving ball in the project's colour holding +N for the rest <!-- 20261201175259-L290.md -->
- feat: Moves the phone's Home between All, Focus and Projects as you swipe across its list, the lens and the head's titles following your finger. <!-- 20261201191318-A208.md -->
- feat: Opens What's new on the phone from Machine's sheet, beside Ruddr's version, and removes Home's ⋮, which held it alone. <!-- 20261201191318-A208.md -->
- fix: Keeps the bar along the code's foot, in Files and a review, on how far the code scrolls sideways, rather than following it as it scrolls down. <!-- 20261201191934-L294.md -->
- fix: Draws an agent's terminal with only the underlines it asks for, rather than underlining every line once the agent sets its keyboard's mode, and a curly or dotted underline as an underline rather than a coloured ground. <!-- 20261201193949-L295.md -->
- feat: Shows a chat's agent's face in the middle of its thread while its history comes with nothing yet to show, and fades the history in as the face goes; a read that fails says why under the still face, and those words read it again. <!-- 20261201225034-A182.md -->
- fix: In code, only the guide of the cursor's block takes its brackets' colour, joined to its opening bracket by a line under its opening line; every other guide is one muted gray <!-- 20261202015905-L301.md -->
- feat: Wakes an agent at a set time with `ruddr wake at <time>`, such as when its usage limit resets. <!-- 20261202015946-S297.md -->
- fix: Wakes a member's coordinator for a stall only once the member waits on nothing it recorded: its own background runs count as work, a wake it asked holds the stall until its line comes, and the stall's line says what it last waited on. <!-- 20261202015946-S297.md -->
- fix: Keeps every line of a long run in place in a chat's history after a published page moves to another chat, so expanding the history no longer misses an earlier call. <!-- 20261202043423-S242.md -->
- perf: Keeps a chat's side panel as it stood while Projects shows, its review and the keys where you left them, so going back to Chats builds none of it again and drops 1 frame in about 800 on Windows, where it dropped 16. <!-- 20261202053508-A210.md -->
- perf: Paints a list's rows once as they glide to their places, and the status bar not at all, so each frame of the glide between Chats and Projects paints about half as much. <!-- 20261202053508-A210.md -->
- perf: Keeps a review's code at the screen's rate as you scroll it while its agent writes and the review's updates come: on Windows a 70-file review builds and draws every frame within 16 ms, where 4 in about 11,800 took longer. <!-- 20261202090530-A211.md -->
- fix: Prints a unit's questions and their answers whole in `ruddr unit show`, indented under their steps, where it gave only their first line. <!-- 20261202154203-L307.md -->
- feat: Shows a pull request's GitHub threads inline in its review, each with Resolve, which resolves it in Ruddr alone, Ask about it on its comments, and Draft comment, whose draft you can edit or discard until Post review sends it; outdated ones pile at their file's foot. <!-- 20261202155051-A197.md -->
- fix: Holds an agent's new commit while any card of a review is open, a thread's or a new note's box, wherever it stands, through Expand, Collapse, another chat, the panel's tabs and Conversation, and lets it in once none is. <!-- 20261202160222-A213.md -->
- fix: Folds a review's open card on a click in the code outside it or on leaving its file, so the code goes where you pick. <!-- 20261202160222-A213.md -->
- feat: Writes `ruddr page new`'s page into `.ruddr/pages/` at the repository's top, and keeps `.ruddr/` out of git status when `ruddr page open` opens a file there. <!-- 20261202172330-S305.md -->
- feat: Tells agents in the `ruddr` skill and in `ruddr page open --help` that a page's file goes in `.ruddr/pages/` at the repository's root, unless the project keeps its own: a Claude chat already running takes it at its next idle moment, and a Cursor chat in one relaunch. <!-- 20261202172330-S305.md -->
- fix: Grows a thread's card whole as an answer comes in, so the answer reads in full, where it kept the card's old height and scrolled the answer inside it. <!-- 20261202181516-L310.md -->
- fix: Keeps the card your pointer rests on, or the one you clicked, where it stands as another card grows with an answer. <!-- 20261202181516-L310.md -->
- feat: After a boot, the server on a Mac or on Linux starts hc's core and resumes your agents once the machine has been up 3 minutes, or at once when you open the app. <!-- 20261202203752-S278.md -->
- fix: Types a message the server took but hadn't typed when it restarted, once it's back, and types none twice. <!-- 20261202205503-S307.md -->
- feat: Tells the app what became of each message it sent, by its id: typed, on its way, refused with why, or never received. <!-- 20261202205503-S307.md -->
- fix: Each agent's models and their efforts come from the agent itself, read as the server starts and when the agent's version moves, so Codex offers max on every model that takes it <!-- 20261202220634-L274.md -->
- feat: The server lists every model each agent offers, each with its own efforts, keeping the last list for a start with the agent unreachable <!-- 20261202220634-L274.md -->
- fix: A pick that relaunches a chat shows its new model and effort at once, even while the resumed conversation's earlier steps name the old ones, and after a server restart <!-- 20261202220634-L274.md -->
- fix: Shows a call running nowhere once its result, its turn's end or a new transcript ends it, on its chat's row, its pages and its threads alike. <!-- 20261202230934-S279.md -->
- fix: Leads the line of each file Antigravity reads with that file's name, its whole path in the tip, as Claude's and Codex's file calls do. <!-- 20261202235952-S290.md -->
- feat: Each version in CHANGELOG.md names the commit it was installed from <!-- 20261203011557-L309.md -->
- fix: The Codex and Cursor hook installers answer `--help` with what they change and where, and refuse an argument they don't know, writing nothing <!-- 20261203013712-L312.md -->
- fix: Antigravity starts in any folder you start it in through Ruddr, trusted for its session alone, without stopping at its trust question <!-- 20261203015243-L314.md -->
- fix: Going to a thread from its row in Threads or its link in Conversation, a note's or GitHub's, pulses its lines as the code lands on them <!-- 20261203022211-L315.md -->
- fix: Antigravity's usage reads through `agy usage`, without starting a conversation, and a read that fails, logged out or otherwise, says why in its program's own words <!-- 20261203030631-L317.md -->
- feat: Says "not reported" in Providers and on the status bar for an agent whose usage read failed, with why in its tip, and keeps the windows read since. <!-- 20261203041633-A198.md -->
- feat: Leaves an agent whose command isn't on this machine out of Providers and the status bar. <!-- 20261203041633-A198.md -->
- fix: A land with --alone takes a base on its own while the unit over it isn't landed, and a move with --out takes a queued land back, as both said they would <!-- 20261203053046-L318.md -->
- fix: The agent's terminal draws its rules as whole lines, as thin as the font's own, on xterm2, xterm's maintained fork, in place of our copy of xterm 4.0.0 <!-- 20261203063015-L297.md -->
- fix: An action a chat's menu asks that the server refuses, as Start fresh or its Undo, says why in a toast, in the server's words, where it once did nothing <!-- 20261203130544-L320.md -->
- fix: Lands each patch exactly as it passed review, merged by git's own merge whatever merge driver you set, so a driver such as `mergiraf` no longer drops or moves a line in a land, and a conflict goes back as a patch that doesn't apply. <!-- 20261204033618-S325.md -->
- fix: Each install takes a version of its own again, collecting what landed since the last under the commit it builds <!-- 20261204081105-L334.md -->

## 0.187.0
<!-- at 241a575c -->

- fix: Providers combines Claude's subscriptions by their plans, shows the 5 hours only where they bind, and the status bar shows the week in all. <!-- 20261128080023-A167.md -->
- fix: Reads the limits of a subscription no chat runs on as Providers opens or the server starts, with no message sent. <!-- 20261128082649-S223.md -->
- fix: Keeps each line of a member's chat once and in its place when a larger device connects while it's open. <!-- 20261128155755-A174.md -->
- fix: A member that hands in one unit while it holds another is told to go on with the one it holds, rather than to wait for a line that never comes <!-- 20261128215807-L254.md -->
- fix: The message box grows to half the chat while you type, and a page's thread box to half the margin. <!-- 20261128233038-A176.md -->
- fix: Opens a team member's chat quickly with what fills its view, reading only what it draws. <!-- 20261129032324-A171.md -->
- fix: A page that can't open shows its agent's still face and says why, with a click that tries again, never the web view's own error page <!-- 20261129032823-L256.md -->
- fix: A message's image fades in as it comes, a page's Threads shows its agent's face until it knows its threads instead of saying there are none, and a definition or a name's tip in the code opens with still bars where its lines will come. <!-- 20261129040014-L258.md -->
- fix: Updates a review's Waiting on you as soon as your agent commits, instead of after the read of a note at the previous commit ends. <!-- 20261129061214-S229.md -->
- fix: Stops telling a coordinator its member stopped when a lost connection or capacity ends the member's turn: it hears of it only when Ruddr gives up after 6 hours. <!-- 20261129113953-S244.md -->
- fix: Shows a lost connection or capacity as one line where the turn stopped, counting Ruddr's tries in place and closing once back, with the agent's own words on its tip, in place of each try's error, stop and resume. <!-- 20261129131226-L265.md -->
- feat: Lists the chat agent's skills after `$` and its commands after `/` at the message's start, each with what it does and where it comes from, and the project's files or a folder of the machine after `#`, each pick a chip in your words that your bubble draws back. <!-- 20261129143623-A175.md -->
- feat: Says a command the agent's terminal keeps, such as `/config`, is for its terminal when typed whole, with Send sending nothing, and opens the agent's card for `/model` and `/effort`. <!-- 20261129143623-A175.md -->
- feat: Lists the skills of the agent of the chat that answers in a note's box, a page's note and a thread's reply, redrawn as another chat is picked, with files and `@` there too. <!-- 20261129143623-A175.md -->
- feat: Shows what waits on you on each chat's own row, a gold count for what needs you and a ring for what goes on without you, resting on it listing them, a page's questions under the page, in place of Needs you and Not blocking above the chats. <!-- 20261129152053-A183.md -->
- feat: Adds Focus under Chats' head, beside All, listing what needs you, then what's not blocking, then the chats working or with news, its count gold while something needs you. <!-- 20261129152053-A183.md -->
- fix: A page from `ruddr page new`, and the design template, address a state as #<section>-<state>, the one form every page names <!-- 20261129201255-L266.md -->
- fix: Names each step on the line of what the agent does once, in the agent's own words or, with none, the command or file it runs, never a tool's name, and counts from when the agent went to work rather than from each step. <!-- 20261130010717-A185.md -->
- feat: Shows a Codex chat's newest progress note in its turn as its words for what it does now, on its live line and its Overview row, as a Claude chat shows what Claude reports, until the turn ends. <!-- 20261130011019-S255.md -->
- fix: Shows the command a Cursor chat runs on its live line and its Overview row while it runs, as a Claude or Codex chat shows its own. <!-- 20261130011019-S255.md -->
- fix: Archives an ended member's chat, out of its team, once `ruddr agent start` or a bring-in gives its name to a new member, so a team's strip shows one row for each name, and does the same once, as the server starts, for a team that already holds a name twice. <!-- 20261130012000-S256.md -->
- fix: Keeps the wheel and a touchpad's two-finger scroll over Today and Next on its day, so the state's panel no longer scrolls under it, at either end of the day too. <!-- 20261130040205-A186.md -->
- fix: Shows a mark's words on the coordinator's lane only where they fit whole, so near marks no longer write over each other, the latest one's words showing. <!-- 20261130040205-A186.md -->
- fix: Cuts a lane's name in Today and Next in its middle when it doesn't fit, so names that differ only at their end read apart. <!-- 20261130040205-A186.md -->
- feat: Shows a release mark's words in a tip as you rest on it in Today and Next, also when a later mark's words took their place. <!-- 20261130040205-A186.md -->
- fix: Shows a control's tip as you rest on it in a short or narrow window on the desktop, as in a wide one. <!-- 20261130040205-A186.md -->
- feat: After a restart, the chats that were mid-turn say when they go on by themselves. <!-- 20261130042929-A180.md -->
- fix: Leaves Open screen off a stopped agent's card once its terminal is gone, as after its program exits or a restart pauses it. <!-- 20261130042929-A180.md -->
- feat: A page's bar names it by the page's own title once it loads, and a Markdown page's bar shows its path and version, on the desktop and the phone <!-- 20261130053727-L259.md -->
- fix: A thread you leave folds toward your pointer again, those past it following, so no gap opens beside a page or in a chat's Threads <!-- 20261130061203-L268.md -->
- feat: Adds `ruddr note draft`, with which an agent drafts the owner's reply for GitHub in a thread of a PR's review, kept there until their Post review. <!-- 20261130061509-S258.md -->
- feat: Launches agents and lands through your own login shell, bash, zsh or fish, each in its own form, where every launch went through `/bin/bash` before. <!-- 20261130065054-S267.md -->
- feat: Gives each agent the server's address and the full paths of `ruddr` and `hc`, in `RUDDR_SERVER`, `RUDDR_CLI` and `RUDDR_HC`, so its hooks and its own `ruddr` calls work where your profile leaves `~/.local/bin` off PATH. <!-- 20261130065054-S267.md -->
- feat: Names the agents' CLI missing in Machine when it isn't at `~/.local/bin/ruddr`, and takes another from `cli:` in `settings.yaml` or from `RUDDR_CLI`. <!-- 20261130065054-S267.md -->
- feat: Keeps the server on the port it served on last, and relaunches an agent at its next idle moment when the server's address or the paths its launch was given have changed. <!-- 20261130065054-S267.md -->
- fix: On the phone, a chat's Threads holds Resolved as a filter at its head, Open, Resolved and All, as on the desktop, no longer a Settled group <!-- 20261130072659-L269.md -->
- fix: Every icon button shows its tip, as you rest on it or, on the phone, press it long, the phone's Back and ⋮ included <!-- 20261130075221-L270.md -->
- fix: Shows a new session's background task on its chat's row, after a `/clear`, a resume or a fresh start, without waiting for the last session's transcript to be read. <!-- 20261130085108-S274.md -->
- feat: Runs Claude's and Codex's hooks with neither `jq` nor GNU's `date`, as on a Mac, as they hand what they read to the server, which reads it and stamps the time. <!-- 20261130090132-S268.md -->
- fix: Gives two Allow? asks made in the same second their own cards where `date` writes no nanoseconds, as on a Mac. <!-- 20261130090132-S268.md -->
- feat: Opens the same card from the agent's avatar for a running chat and a new one, each row named at its start: Agent, Role, Model and Effort, and Subscription with two or more. <!-- 20261130092749-A140.md -->
- feat: Sets the effort on a slider with a stop for each level, and the role from a dropdown that reads Add a role while there is none. <!-- 20261130092749-A140.md -->
- feat: Moves a new chat's role and agent into its card, and puts ↻ for another face on its avatar's corner. <!-- 20261130092749-A140.md -->
- feat: Lets a role run on Antigravity, with `agent: antigravity` in its file: its Allow? comes to your card, its role and Ruddr's skills go as its first message and again after each compaction, and its usage reads by model group. <!-- 20261130093611-S259.md -->
- fix: A Cursor member whose role starts fresh on a skills change takes its role again in the same session after a compaction, rather than starting fresh with its skills unchanged. <!-- 20261130093611-S259.md -->
- fix: Mentions reach every agent in every project, other teams' members and chats not titled yet included, and a bare @name of any of them draws as its chip unless two share it <!-- 20261130103456-L271.md -->
- fix: A tool call that names a file leads its line with the file's name, Artifact's and Codex's patches included, as the server marks the file <!-- 20261130105842-L272.md -->
- feat: Runs Cursor's launch and hooks with neither `jq` nor GNU's `date`, as on a Mac, as they read and stamp their times to the millisecond on the Node Cursor's CLI carries. <!-- 20261130121834-S276.md -->
- feat: Reads Windows' figures for the machine bar through a plain script beside the server, `machine.ps1`, run by its path, never an encoded command. <!-- 20261130131123-S270.md -->
- feat: Draws a page note's replies, a reviewer's findings and a decision's thread as the chat draws its messages, each with its Copy. <!-- 20261130131944-A187.md -->
- feat: Shows the chat's To the latest on every thread outside the chat, a card's, a page's, a decision's, with its dot once a reply comes while you read above. <!-- 20261130131944-A187.md -->
- feat: Marks each reply you hadn't read in a chat's thread with its dot, as a page note's card marks them. <!-- 20261130131944-A187.md -->
- feat: Shows Copy with Edit and Delete when you tap your note waiting for Send notes on the phone, and hides them when you tap elsewhere. <!-- 20261130131944-A187.md -->
- fix: Lists a change made for the Mac or Linux app alone only in that app's What's new, not on Windows or the phone. <!-- 20261130171913-S272.md -->
- fix: Shows a page's new version once its view has painted on the phone and the Mac too, never a blank view between versions, and fades it in over the old one when it came while you were away. <!-- 20261130175953-L260.md -->
- fix: Shows a review's list in a column beside its code whenever the panel is wide enough for both, docked or given the window, and folds it as the panel narrows. <!-- 20261130184247-L278.md -->
- fix: Shows only the diff of the file you click in a review's History commit, in place of the one shown, rather than adding it under the others. <!-- 20261130185834-L279.md -->
- fix: Lists decisions newest first in every Decisions list, passes your answer on to the newest still on you, and names the newest that needs you on a chat's row. <!-- 20261130193605-L280.md -->
- feat: Checks lands with a pool of checkers, each listed under a project's `checkers:` in `team.yaml` with its cores, test jobs and parts, and commits each land as its check passes, checking a part again when a land committed meanwhile touched it or a part it `reads:`, and the project's own check after any commit. <!-- 20261130203841-S280.md -->
- fix: A review's file rows no longer show their path's tip, which covered the rows under them <!-- 20261130204202-L281.md -->
- perf: Builds only the changes in view in Changes, so it scrolls smoothly however many versions it lists. <!-- 20261130205002-A194.md -->
- fix: Copies a row of a list selected alone, such as a decision or a file of a review, as its words alone, with no line break after them. <!-- 20261130205002-A194.md -->
- feat: Names each build in Changes and What's new by its version, and one whose changes aren't in a version yet as Since the last version. <!-- 20261130212203-L282.md -->
- fix: On the phone too, a page outlines what changed since you last looked, until you press Seen in its bar <!-- 20261130213550-L262.md -->
- feat: Starts WSL by itself 3 minutes after you sign in to Windows, from Ruddr's entry in Startup apps, where you can switch it off, so the server comes back after a restart with nothing to click. <!-- 20261201012602-A195.md -->
- feat: Any local branch or worktree, in any repository, opens as a review from any chat with `ruddr review open --branch`, `--repo` and `--base`, with nothing pushed <!-- 20261201021514-S283.md -->
- feat: Checks lands on another machine over SSH, a checker in `team.yaml` naming its `host:` and `folder:` there, which takes a land only while that machine is reachable, its load under the checker's `load:` and its free memory above what its checks last peaked at and a quarter, brings each check's log back here, and sends a land back to the front of the queue when the machine leaves mid-check. <!-- 20261201042139-S281.md -->
- feat: Lets a checker run its checks under `guard:` words of its own in place of its project's. <!-- 20261201042139-S281.md -->
- feat: Shows every agent's windows in Providers alike, Cursor's pools among them, each named by its name and its length, as Fable · week. <!-- 20261201043033-A192.md -->
- feat: Lets each window's eye in Providers put its figure on the status bar or take it off, each agent's week leading the figures it keeps, and Providers' own button standing on the bar once none is kept. <!-- 20261201043033-A192.md -->
- feat: Shows a pull request's Conversation first in its review's list, as GitHub keeps it, its people with their faces from GitHub and your review at its foot. <!-- 20261201045739-A190.md -->
- feat: Adds Post review to a pull request's review, on both devices, whose sheet lists what goes to GitHub, in order and as whom, and sends it only on your click. <!-- 20261201045739-A190.md -->
- fix: Opens a review's thread from its row in Threads on its lines where they stand now, after a later commit moved them. <!-- 20261201054755-A196.md -->
- feat: Piles a review's outdated threads at their file's foot, each quoting its lines as they were and its row in Threads marked outdated, and opens one whose file left the review under its row. <!-- 20261201054755-A196.md -->
- feat: Holds a review's thread you're in still while an agent's new commit, in any of its folders, waits, its bar saying a commit waits, docked and on the phone too, and lets the commit in once you fold the thread, click anywhere outside it or leave its file, the code staying where you are. <!-- 20261201054755-A196.md -->
- feat: Says in the status bar's figures and in Machine why Windows' figures stopped, with ↻ Start again to start them again. <!-- 20261201063520-A193.md -->
- feat: Counts a review whose answers or ask wait on you in its chat's ring, as what's not blocking, listed in the chat's card with what waits, and opened in the chat's Code door from there. <!-- 20261201103722-A188.md -->
- fix: A page's bar names it by its document's own title, never by its address, on the desktop and the phone <!-- 20261201123851-L286.md -->
- fix: Keeps a turn whoever's it was when Ruddr resumes it after a limit, so the agent's answer to your message comes as its bubble, with news. <!-- 20261201125607-A201.md -->
- fix: On the phone, Home's foot stands each of its figures and its line the same room from the next <!-- 20261201125806-L287.md -->
- fix: A new thread's card in the Threads panel holds a long message in its own scroll, its title and its box in sight, as a thread's card does <!-- 20261201140501-L288.md -->
- fix: The band over a page that slept floats over it, so nothing moves under the pointer, and goes by itself 4 s after the page wakes, held while the pointer rests on it <!-- 20261201143841-L289.md -->
- fix: A land moved first starts at the next free checker, and a land waits only for the checks ahead of it, never behind lands queued after it. <!-- 20261201212624-L299.md -->
- fix: Lets a member rest once what was held for it went in, each message proven by its own line, the server's `<ruddr-watch>` notes included, so a coordinator's compaction with a focus, a switch at a limit with a watch in Claude's queue, or a server restart just after they went in, no longer keeps it working for good. <!-- 20261201225645-S296.md -->
- fix: Holds what comes for a member behind its coordinator's compaction only once its `/compact` is in, for 10 minutes at most, so what comes while it works goes in, and the compaction follows at its next rest. <!-- 20261201225645-S296.md -->
- fix: Lets an agent rest after the server's start when a message it was sent never shows in its transcript, which rests after it, so that message no longer keeps it working across restarts. <!-- 20261201225645-S296.md -->
- fix: A land waiting its turn leaves the queue at once, unchecked, when its unit is held, dropped or given back with findings, which a waiting land now takes <!-- 20261202000555-L300.md -->
- feat: Applies a unit's patch three-way, in `ruddr unit done`, its review, its Work row and its land, so a patch whose lines only moved under it lands, one whose lines repeat elsewhere never lands in the wrong place, and only a real conflict sends it back. <!-- 20261202002758-S298.md -->
- feat: Names the files a unit's patch conflicts in when it doesn't apply, in place of git's words. <!-- 20261202002758-S298.md -->
- feat: Says, when a land's check fails, which of its patches applied three-way. <!-- 20261202002758-S298.md -->
- fix: Keeps the status bar from saying hc's core isn't running while the server restarts, as the server reports what its own start found until it reaches hc again. <!-- 20261202045442-S301.md -->
- fix: Keeps each chat's line, its times and its context in the chat list through a server restart, as the server serves what each row last read and reads only what the transcripts gained since. <!-- 20261202045442-S301.md -->
- fix: Keeps the machine's figures in the status bar while the server restarts, as the server sends the machine only once it has read it. <!-- 20261202045442-S301.md -->
- fix: Runs a land's git and a review's with the PATH your login shell gives, so a merge driver of yours, such as `mergiraf` in `~/.cargo/bin`, merges its three-way applies as it does your rebase. <!-- 20261202082337-S303.md -->

## 0.186.0
<!-- at 876df57d -->

- feat: A new chat's avatar gives you another face when you click it, before the chat starts. <!-- 20261128220533-A177.md -->
- feat: Fills the chat with the agent's terminal, fits a short session to its content, and scrolls back to what came before you opened it, giving the wheel, or a swipe on the phone, to a program that asks for it. <!-- 20261129041514-A173.md -->
- feat: Sizes the agent's terminal to the view you open it in, the narrowest one when two are open, a muted line saying when it's narrower than Ruddr needs to catch every question. <!-- 20261129041514-A173.md -->
- feat: Sends what you type in the agent's terminal in order, `?` and AltGr's characters included, keeping the terminal at the narrowest open view's size as you type. <!-- 20261129041514-A173.md -->

## 0.185.1
<!-- at 18b18607 -->

- fix: Coming back to a chat, its page shows at its own size from the first frame, no longer smaller for a moment <!-- 20261130025627-L267.md -->

## 0.185.0
<!-- at c9d03044 -->

- feat: After a restart, agents that were mid-turn go on by themselves, one a minute, and the rest wait for you. <!-- 20261128184255-S233.md -->
- fix: Stops asking a subscription's plan again once it's set: you change it on its row. <!-- 20261129122829-S245.md -->
- feat: When WSL is off, the app's foot offers Start the WSL, and says each step until your agents are back. <!-- 20261129180944-A179.md -->
- feat: Says at the foot when hc's core isn't running, on the desktop and the phone, and starts it when you click the desktop's words. <!-- 20261129180944-A179.md -->
- feat: Refuses a page's question pinned to a state its page doesn't declare, by `ruddr decision open --at` or `ruddr page publish --decision`, and names the states the page has. <!-- 20261129202406-S254.md -->

## 0.184.1
<!-- at cd73f611 -->

- fix: Lines that are under way end in …, as Working… does. <!-- 20261128160359-L252.md -->
- fix: Makes decisions' and pages' sheets drag and scroll smoothly on the phone, with the keyboard opening and closing smoothly under them and no gap as it goes down. <!-- 20261128172919-A178.md -->
- fix: A question pinned to a page's state opens that page, whether its state was named with its # or not <!-- 20261129030029-L255.md -->
- fix: Resumes an agent whose turn a lost connection ended once you answer its Allow?, even when you answer just as its next try comes. <!-- 20261129165454-S249.md -->

## 0.184.0
<!-- at 6542d1b5 -->

- fix: Allow on Claude's "trust this folder" now trusts the folder. It used to choose No, exit, and Claude quit. <!-- 20261128080547-S226.md -->
- fix: Ruddr's server starts hc's core when none runs, as WSL starts or from your click, so your agents come back without opening another app. <!-- 20261128163420-S232.md -->
- fix: Keeps a code whose sign-in the cloud refused in the sign-in page's boxes, taking nothing until Send another, so typing over it after a sign-in whose answer was lost checks nothing. <!-- 20261128171022-C12.md -->
- fix: Offers Try again on the sign-in page when the cloud doesn't answer the read of the account another tab signed in to, which reads it again. <!-- 20261128171022-C12.md -->
- fix: Offers Try again on the sign-in page when the cloud doesn't answer Send me a code or Send another, which asks for the code again. <!-- 20261128171022-C12.md -->
- fix: Delivers your notes on Ruddr's own questions, and your answers to its plan questions, to the chat's coordinator, so they no longer stay Queued. <!-- 20261128185709-S236.md -->
- fix: Holds what Ruddr types for an agent its login or a limit stopped until it resumes, so your notes follow its "Continue where you stopped." at its next rest. <!-- 20261128185709-S236.md -->
- fix: Lets an agent's fresh start, relaunch or move onto a newer version go once its background command has ended, even when it ended while Ruddr's server was down or as its session switched, so its next unit reaches it. <!-- 20261128215223-S239.md -->
- feat: Names, in a unit's stall line, each shell its member left running in the background, so a stall that waits on a shell reads apart from one that waits on nothing. <!-- 20261128215223-S239.md -->
- fix: Wakes a coordinator when a land's check fails and splits, with its failing lines, its log and its halves, and keeps that log until both halves end. <!-- 20261128215741-S240.md -->
- fix: Names the failing line of a land's check under the guard, such as a format, changelog, `pub get` or analyze failure, in the findings that give a unit back and in a split's wake. <!-- 20261128215741-S240.md -->
- fix: Keeps what Chats and Projects each leave out built and still while out of sight, so going between them drops fewer frames while an agent's long turn runs. <!-- 20261129045426-A181.md -->
- feat: Checks each land alone, with only the units its own call names, so one unit's failing check no longer splits and delays the lands that waited with it. <!-- 20261129111800-S243.md -->
- feat: Lands a change that touches no part, such as docs, design pages or roles, next, after the check under way, as `ruddr unit land --first` does for a fix you need now. <!-- 20261129111800-S243.md -->
- feat: Lets `ruddr unit move` move a land that waits in the queue, first or after another unit's land. <!-- 20261129111800-S243.md -->

## 0.183.0
<!-- at 2a419cbc -->

- fix: A review shows its list at once, and each file's code as you open it, however many files it holds. <!-- 20261127233759-S224.md -->
- feat: An agent's card shows its subscription, to move it or pin it there. <!-- 20261128040053-A166.md -->
- feat: The chat's own box docks under the agent's terminal. A click in the terminal gives it your keys, and Ctrl+` gives them back. <!-- 20261128114747-A172.md -->
- fix: A run's line names the chats it mentions, as a message does. <!-- 20261128134852-L248.md -->
- fix: New project folds away with the projects and shows when you unfold them. <!-- 20261128142606-L249.md -->
- fix: The Overview's New chat is a + with its tip, as every view's new thing is. <!-- 20261128142606-L249.md -->
- fix: Archived opens in the list on the desktop too, as it does on the phone. <!-- 20261128144252-L250.md -->
- fix: Lists of chats, pages and the rest show no scrollbar. Threads, pages, code and the terminal keep theirs. <!-- 20261128145932-L251.md -->
- fix: A thin line shows where rows scroll under a bar, and goes once nothing is under it. <!-- 20261128145932-L251.md -->
- fix: A review shows its list at once, and the open file's code as soon as it's read <!-- 20261128150423-A169.md -->
- feat: Lists each chat's skills and commands as its own agent gives them in that folder and role, less those its terminal keeps, and asks again at each new session. <!-- 20261128161606-S230.md -->
- feat: Sends a picked skill, command or file to each agent in its own form, a file as its path, and refuses from the box a command the agent's terminal keeps. <!-- 20261128161606-S230.md -->
- feat: Lists a folder on the machine for a path that starts with `~/` or `/`. <!-- 20261128161606-S230.md -->
- fix: A member's row shows the model or effort it's switching to, and says so as it switches. <!-- 20261128181626-L253.md -->
- fix: Stops asking a subscription's plan when its 5-hour window comes or goes, which an idle subscription's readings show on any plan. <!-- 20261128183029-S235.md -->

## 0.182.0
<!-- at a0fb8462 -->

- feat: Units land through one queue in Ruddr's server. The ones waiting land together in one check, and a failing check finds its unit. <!-- 20261128061944-S227.md -->
- fix: The machine panel's loading face shows its whole head. <!-- 20261128132708-L247.md -->

## 0.181.2
<!-- at f5cb903b -->

- fix: Clicking again in a web page's text box places the cursor or selects, and the box keeps its focus. <!-- 20261128131753-L246.md -->

## 0.181.1
<!-- at 3f05208e -->

- fix: A markdown page marks only the blocks that changed since you last looked, not the whole page. <!-- 20261128123539-L245.md -->

## 0.181.0
<!-- at e75cf781 -->

- feat: Brings Codex's asks to run a shell command to Allow? in Ruddr, as Claude's, instead of Codex's own screen, wherever Codex's reviewer is you rather than its auto-review. <!-- 20261128015135-S189.md -->

## 0.180.8
<!-- at b9533f15 -->

- fix: A chat now opens with the history above its last turn, filling the view, without a scroll to bring it in. <!-- 20261128023626-A170.md -->

## 0.180.7
<!-- at 57aecce1 -->

- fix: A member waiting on a command it left running moves and reads running in the team, never working with a still avatar. <!-- 20261128055853-L241.md -->

## 0.180.6
<!-- at 17d2fa51 -->

- fix: After a restart, an agent's due resume still comes, on the model and effort its session ran. <!-- 20261127071923-S216.md -->

## 0.180.5
<!-- at 6e1d23d7 -->

- fix: A chat Ruddr resumed after a limit no longer shows news as if it answered you. <!-- 20261128062326-L244.md -->

## 0.180.4
<!-- at 74408368 -->

- fix: Long files open and scroll in the review and in Files without a pause. <!-- 20261127172927-A164.md -->

## 0.180.3
<!-- at 25d6b22c -->

- fix: An agent started fresh comes back on its fresh session after a restart, a pause or a switch of subscription. <!-- 20261127232244-S218.md -->

## 0.180.2
<!-- at 731b7acc -->

- fix: A Codex agent that took your or its coordinator's message rests once its turn ends, and gets its next unit. <!-- 20261128012813-S225.md -->

## 0.180.1
<!-- at be0ca802 -->

- fix: A limit's wait reads the same in the team, Chats and Interrupted, and the coordinator shows in Interrupted. <!-- 20261127204218-A165.md -->

## 0.180.0
<!-- at 634ad9f4 -->

- fix: Keeps Providers on each subscription's newest usage figures, so an idle chat's older figure no longer comes back. <!-- 20261127230411-S222.md -->
- feat: Asks a subscription's plan in Needs you when it isn't set, or when its usage shows its allowance changed. <!-- 20261127230411-S222.md -->

## 0.179.0
<!-- at fe70f9e6 -->

- feat: New project offers to make a folder that isn't there, and makes it once you confirm. <!-- 20261128015407-L243.md -->

## 0.178.2
<!-- at 5d5a8f9c -->

- fix: Cursor agents read as at rest once their turn stops, whatever your own Cursor hooks file holds. <!-- 20261127234331-L242.md -->

## 0.178.1
<!-- at b6f4ef41 -->

- fix: A chat whose agent left a command running after its turn shows that command, never Thinking. <!-- 20261127060732-A162.md -->

## 0.178.0
<!-- at 1446794a -->

- feat: Lets you pin a chat to its subscription, or move it to another, from its agent's card. <!-- 20261127202238-S221.md -->
- feat: Lets a coordinator move a member to another subscription with `ruddr agent pick <name> --subscription <subscription>`. <!-- 20261127202238-S221.md -->

## 0.177.1
<!-- at 3c745086 -->

- fix: Claude's own commands and scheduled tasks no longer show as your queued messages, nor keep an agent from resting. <!-- 20261127183813-S220.md -->

## 0.177.0
<!-- at 1d3de53c -->

- feat: Lets a role run on Cursor's agent, with `agent: cursor` in its file, so `ruddr agent start` starts its member on Cursor. <!-- 20261127200043-S187.md -->

## 0.176.10
<!-- at 2a90e91d -->

- fix: A chat's work on a branch made from another remote, such as a fork's upstream, shows its own commits, not the ones your main never had <!-- 20261127202522-L240.md -->

## 0.176.9
<!-- at c946d3c9 -->

- fix: Holds of a usage limit that several chats met stay right across a restart and a Resume <!-- 20261127200237-L239.md -->

## 0.176.8
<!-- at bdbffd02 -->

- fix: A usage limit's 5 hours wait where the chat runs, its week moves the chat to a subscription with room, and a restart keeps what ran out. <!-- 20261127160517-S219.md -->

## 0.176.7
<!-- at 0ac11c58 -->

- fix: An agent launching, or updating while it rests, no longer reads as at work until its own turn starts, so its chat offers no Stop <!-- 20261127171642-L237.md -->

## 0.176.6
<!-- at 352e203d -->

- fix: A long JSON file's code comes back quickly in the review and in Files <!-- 20261127090936-S217.md -->

## 0.176.5
<!-- at e98ca068 -->

- fix: Bring in lists your agents at once, and keeps the list current. <!-- 20261127074838-S174.md -->

## 0.176.4
<!-- at 296b399f -->

- fix: Decisions and the other long lists open at once, drawing only the rows they show <!-- 20261127075145-L236.md -->

## 0.176.3
<!-- at 523b0c48 -->

- fix: A long change opens in the review, and folds away or back as you mark it or show its diff, without stopping the app. <!-- 20261127025040-A163.md -->
- fix: Go to reaches a long change's lines once they're open, the cursor on what it found, never an empty peek. <!-- 20261127025040-A163.md -->

## 0.176.2
<!-- at 0036016e -->

- fix: A chat's stop is read from its agent's machine, never guessed from the terminal <!-- 20261127011828-S213.md -->

## 0.176.1
<!-- at 6e28e020 -->

- perf: Reads a review's changes faster as they land. <!-- 20261127015311-S205.md -->

## 0.176.0
<!-- at d0263f78 -->

- feat: Puts what needs you first in Chats, and gives each row the time its chat last had something for you. <!-- 20261126100537-A160.md -->

## 0.175.2
<!-- at a9a08685 -->

- fix: Moves and dots a chat's row with each call that comes from it, and never for a compaction or an agent's steps. <!-- 20261126190055-S211.md -->

## 0.175.1
<!-- at 44a2df99 -->

- fix: A Claude agent's words before a call fold into its run, as Codex's do; its replies stay messages <!-- 20261126224830-L233.md -->

## 0.175.0
<!-- at e428da5e -->

- feat: Lets agents start their pages from Ruddr's kit with `ruddr page new`, in the app's look, light and dark, even opened from disk. <!-- 20261126185439-S208.md -->

## 0.174.1
<!-- at 8d6226fe -->

- fix: The server returns the memory glibc holds free <!-- 20261126214107-S214.md -->

## 0.174.0
<!-- at 11266a3a -->

- feat: The Pause all panel shows agents on an older Claude Code or Codex, and updates them all at once <!-- 20261126210742-A128.md -->

## 0.173.0
<!-- at 38659dbc -->

- feat: Agents move to a new Claude Code or Codex on their own, as their turn ends <!-- 20261126035255-S147.md -->

## 0.172.4
<!-- at 67b9085f -->

- perf: Opens and scrolls Notes at once, however many notes and flags it holds. <!-- 20261126143001-A161.md -->

## 0.172.3
<!-- at 608cb708 -->

- fix: The server gives back the large buffers it frees, and its hourly memory line says what the allocator holds. <!-- 20261126114717-S196.md -->

## 0.172.2
<!-- at ac89f720 -->

- fix: Team members read by their names everywhere, never by the first message that started them. <!-- 20261126164811-L232.md -->

## 0.172.1
<!-- at 27d7919e -->

- fix: A member whose turn has ended gets its next unit, even across a restart <!-- 20261126050410-S207.md -->

## 0.172.0
<!-- at 4f88b5dc -->

- feat: Go to finds any file of a review's code by its name, and # its words, a pull request's included <!-- 20261126094727-S209.md -->

## 0.171.1
<!-- at 315ea994 -->

- fix: Files lists a project's folder even when it isn't a git repository. <!-- 20261126153608-S212.md -->

## 0.171.0
<!-- at 5984921d -->

- feat: Note writes a note on the whole review, for what belongs to no line, on the desktop and the phone. <!-- 20261126122243-A159.md -->

## 0.170.0
<!-- at a1a5a70a -->

- feat: Coordinators flag only an edge you could meet, and take a flag out once its fix lands. <!-- 20261126131251-L231.md -->

## 0.169.0
<!-- at b701a12e -->

- feat: Claude's usage-limit question is answered for you, so every agent it stops waits for the reset and then goes on <!-- 20261126023132-S182.md -->

## 0.168.0
<!-- at ca79bc4e -->

- feat: Adds a Code door to each chat, with Ctrl+4, counting the chat's work that waits on you, which opens its work, its reviews and its worktree's files beside the chat, Expand giving a review the window in the project's Code, so a review never opens as a page. <!-- 20261126064527-A156.md -->

## 0.167.0
<!-- at 17ba4672 -->

- feat: Opens Go to with Ctrl K in a review, finding a symbol of the repository, a file or a thread by part of its name, or with `#` first the lines of every file that hold your words, and lets j, k, Space, c and ? move through the changes, mark one, note the cursor's lines and list every key. <!-- 20261126042950-A155.md -->

## 0.166.0
<!-- at a75abf3a -->

- feat: Agents put their pages on their chat, not on claude.ai, unless you ask for claude.ai <!-- 20261126022818-L227.md -->

## 0.165.0
<!-- at 31e2cc4f -->

- feat: Once a unit lands, its implementer and reviewer are asked to remove what they made for it <!-- 20261126033215-L228.md -->

## 0.164.0
<!-- at c6a16a26 -->

- feat: Shows the review's commits as History, one line newest first, with a dot on each commit until its changes are reviewed, a flag where your last review stood and a ring where a force push replaced commits, and opens a commit in place with its message, its files and each file's own diff <!-- 20261126014803-A154.md -->

## 0.163.1
<!-- at 2ae97f48 -->

- fix: Compacts every agent one way, at rest even while its background shells run or after an interrupt, with each compaction line naming who asked for it, and says so when a compaction isn't seen within 10 minutes. <!-- 20261125122945-S190.md -->

## 0.163.0
<!-- at b06ab5c3 -->

- feat: Shows at the end of the cursor's line, in the review's code and in Files, who wrote it, when and its commit's subject, naming the member and unit for a line the team landed, and opens the commit's card on a rest on it. <!-- 20261126001122-A153.md -->

## 0.162.1
<!-- at 27d40c99 -->

- fix: A subscription added before this version shows its week, read once as the server starts <!-- 20261125230854-L226.md -->

## 0.162.0
<!-- at e9589e2f -->

- feat: Names the code's path and the symbols around its cursor over the review's code and Files', keeps the scopes around its top line over it, lets a cursor read it with the keys, Shift selecting and Ctrl C copying, boxes the cursor's symbol where it stands, and draws its brackets in their depths' colours. <!-- 20261125205123-A152.md -->

## 0.161.0
<!-- at 84cdd2f0 -->

- feat: Claude's combined bar shows when the subscription new chats start on runs out at this pace <!-- 20261125220446-L225.md -->

## 0.160.0
<!-- at d2671b96 -->

- feat: A Claude subscription shows its week from the moment it's added <!-- 20261125195819-L222.md -->

## 0.159.0
<!-- at 4052f26b -->

- feat: Agents leave out of their last message what you already see <!-- 20261125210700-L224.md -->

## 0.158.0
<!-- at c1e99340 -->

- feat: Counts the same change in several places of a review as one, and marking one place marks them all. <!-- 20261125131018-S201.md -->

## 0.157.1
<!-- at cc49959f -->

- fix: Leaving a chat no longer flashes its dot <!-- 20261125205931-L223.md -->

## 0.157.0
<!-- at 4f5ce16f -->

- feat: Moves a Claude chat whose subscription's usage runs out onto another subscription that has room, resuming its session where it stopped. <!-- 20261125170947-S204.md -->

## 0.156.0
<!-- at 38bcf36e -->

- feat: Shows a review's threads inline under their lines, folded to one line until a click opens one there as the code below glides down, and lists them by where they stand in the review's Threads. <!-- 20261125174412-A151.md -->

## 0.155.2
<!-- at 04611b5b -->

- fix: A note on a page stays where you write it, even on a question's element <!-- 20261125190347-L221.md -->

## 0.155.1
<!-- at b3a5f8d7 -->

- fix: Codex's progress notes no longer break a run into pieces, and its calls read by their tool's name <!-- 20261125182514-L220.md -->

## 0.155.0
<!-- at 34d45875 -->

- feat: Adds a second Claude subscription in Providers, which takes over when one runs out, with Claude shown as one row of what is left in all. <!-- 20261125130304-A157.md -->

## 0.154.0
<!-- at 12664725 -->

- feat: Keeps a checked change's final code, faded on a soft gray band under a green check, its removed lines folded away until show diff brings its diff back. <!-- 20261125131824-A150.md -->

## 0.153.1
<!-- at d4f0a64c -->

- fix: Draws an agent's state from one machine everywhere, so every screen and `ruddr` command reads the same state. <!-- 20261125072228-S170.md -->

## 0.153.0
<!-- at 8b97bedc -->

- feat: Shows the review's files as a tree, its folders joined and lined as the first design's, each file's dot or green check and changes left, its lines added and removed on hover, and Files' tree with the same lines. <!-- 20261125095712-A149.md -->

## 0.152.0
<!-- at 5bdc0664 -->

- feat: Folds a change too long to show whole in a review, past 20,000 lines or 1 MB, saying how many lines it holds, and opens its lines on a click. <!-- 20261125064852-S202.md -->

## 0.151.1
<!-- at 3ee0b4bc -->

- fix: Resumes a lost connection as it should, whichever report of it comes first, Claude's or hc's <!-- 20261125085834-L219.md -->

## 0.151.0
<!-- at 0cf9f7cd -->

- feat: Beside a page, a click anywhere opens or folds a thread, the wheel scrolls the page, and Resolved is a filter. <!-- 20261125020232-A146.md -->

## 0.150.1
<!-- at 8fa8678a -->

- fix: Names a Codex chat by the name Codex gives its thread, live as Codex renames it, and lists a Codex session in Bring in by that name, your own name still showing over it. <!-- 20261125030126-S197.md -->
- fix: Lets a chat you bring in without typing a name follow its agent's title as the agent changes it, rather than keep the title it came in with. <!-- 20261125030126-S197.md -->
- fix: Lists a Claude session in Bring in by the title Claude gave it last, rather than by its first. <!-- 20261125030126-S197.md -->

## 0.150.0
<!-- at 5c0a69b7 -->

- feat: Draws what you do on your own time in ink with round ends, as Send, and keeps gold for what waits on you <!-- 20261125033510-A148.md -->

## 0.149.5
<!-- at 149ca91e -->

- fix: Lets a decision's boxes take images, pasted or attached, as the chat does: a note and an answer's words, on the desktop and the phone, and a question on a block of a chat's state. <!-- 20261125004347-S192.md -->

## 0.149.4
<!-- at 0fc4ce9a -->

- fix: Keeps a pause, a Resume and a Reopen going to their end across a restart or a lost hc connection, and ends a coordinator's compaction of a member once the member's transcript shows it compacted, letting what waits behind it go after ten minutes without that proof. <!-- 20261124135830-S168.md -->

## 0.149.3
<!-- at d6137ee4 -->

- fix: Loads a page's new version in the side panel beside the one you see, which it replaces where you are once drawn, with no jump to the page's top. <!-- 20261124215005-A145.md -->
- fix: Shows a live page as it last stood when you come back to its chat, until its view draws again, as an agent's page does. <!-- 20261124215005-A145.md -->
- fix: Shows a live page's title from the page once it has loaded, even when its view never told it. <!-- 20261124215005-A145.md -->

## 0.149.2
<!-- at 785f0f48 -->

- fix: Lets a page's notes take images, pasted or attached, as the chat does: in a reply, a new note and the edit of one that waits. <!-- 20261124214024-S191.md -->

## 0.149.1
<!-- at 9bb8b0b8 -->

- fix: An answer that comes late no longer lands where you've moved on. <!-- 20261124193045-A144.md -->

## 0.149.0
<!-- at d26f209c -->

- feat: Machine's rows open to what's inside them <!-- 20261124192742-L210.md -->

## 0.148.1
<!-- at 0997f4f5 -->

- fix: A decision's options show the answer you gave that waits for Send notes. <!-- 20261124154750-L218.md -->

## 0.148.0
<!-- at ecfed649 -->

- feat: Shows each option's drawing on its page as you pick it in the page's question. <!-- 20261124125222-A142.md -->

## 0.147.0
<!-- at bc2d45ee -->

- feat: The review highlights the words a changed line changes, a definition shows its usages and implementations and follows the names in it, Open in VS Code opens the file in front of you from the review, and going to a change flashes its lines. <!-- 20261124084827-A136.md -->

## 0.146.0
<!-- at ec16829f -->

- feat: Shows your progress at the top of a review's list, each commit on two lines with its sha, type and date, History and All changes under Commits, and the lines each file adds and removes. <!-- 20261124070551-A135.md -->

## 0.145.0
<!-- at 6d0d8901 -->

- feat: Publishes a page and its question together with `ruddr page publish --decision`, so the page waits on you from the start. <!-- 20261124042254-S181.md -->

## 0.144.0
<!-- at ba93323f -->

- feat: Folds your answers and notes into the agent's run, so they no longer show as cards in its chat, while what it opens keeps its card. <!-- 20261124044916-A139.md -->

## 0.143.0
<!-- at 12385c21 -->

- feat: Providers, a panel of its own: each window with its pace, and Codex's Reset now <!-- 20261124032911-A125.md -->

## 0.142.2
<!-- at 5a9d6e91 -->

- fix: Ruddr no longer keeps old review copies and worktrees on disk. <!-- 20261124015709-S177.md -->

## 0.142.1
<!-- at 5a2afa42 -->

- fix: Stops showing a member's fresh start as a line across its coordinator's chat, which shows its `ruddr agent fresh` call in its run instead. <!-- 20261124032618-S178.md -->

## 0.142.0
<!-- at d3fdb06a -->

- feat: Shows a gray dot on an interrupted agent's avatar, in the list and its team's strip, until it goes on by itself. <!-- 20261124032517-L217.md -->

## 0.141.1
<!-- at b3b4ddb6 -->

- fix: Wraps a definition's long lines in its card as the code's own lines wrap, and scrolls them sideways while Wrap is off. <!-- 20261124031359-L216.md -->

## 0.141.0
<!-- at d75d7fc8 -->

- fix: Scrolls the review smoothly through long files, opens a fold at once from its file, and shows a long file's text before its colours. <!-- 20261123223934-A134.md -->
- feat: Wraps the code's long lines in the review and in Files, on the desktop and the phone, with Wrap in the code's head and Alt+Z to show each line in one row and scroll it sideways. <!-- 20261123223934-A134.md -->

## 0.140.0
<!-- at 23b5f9a0 -->

- feat: Backs up Ruddr's data every hour, outside WSL's disk. <!-- 20261124011501-S176.md -->

## 0.139.0
<!-- at 2861486d -->

- fix: BREAKING. Stops agents compacting themselves: `ruddr agent compact` with no name is refused, and a coordinator compacts a member by name, with `ruddr agent compact <name>`. <!-- 20261124002354-S175.md -->

## 0.138.5
<!-- at d861a54a -->

- fix: Opens a project's Pages count and the fold of its other pages whole, archived chats' pages included. <!-- 20261123232743-S173.md -->

## 0.138.4
<!-- at f31336ce -->

- fix: Opens and closes folds and definitions smoothly in the review and Files, shows a name's tip or its definition, never both, and closes either on a click outside. <!-- 20261123195925-A133.md -->

## 0.138.3
<!-- at 85ac6ef6 -->

- perf: Shows a review's tips on its code and finds its definitions sooner. <!-- 20261123213503-S172.md -->

## 0.138.2
<!-- at 7127832e -->

- fix: Opens a chat's Pages list in its final order, with no regrouping, and each of its pages whole. <!-- 20261123175248-A138.md -->

## 0.138.1
<!-- at a53238b2 -->

- fix: Opens a project's Pages at once and keeps their artifacts current as each chat's change, where every new line in any of its chats read them all again and kept them waiting up to two minutes. <!-- 20261123175506-S171.md -->

## 0.138.0
<!-- at 0dc17c60 -->

- feat: A chat's role is picked on its agent's card, with its model and effort <!-- 20261123153453-L215.md -->

## 0.137.0
<!-- at 79f350e6 -->

- feat: Lets an agent compact itself, or a coordinator its member, with `ruddr agent compact`, keeping the focus it names, and holds its mail until that compaction is done. <!-- 20261122070956-S165.md -->
- feat: Shows a face in every view while what it reads is on its way, and says in the window's foot when the server can't be reached. <!-- 20261122081840-A132.md -->

## 0.136.0
<!-- at 5a8f1dd0 -->

- fix: Keeps a unit's land going across the server's restart, its check waited for and its commit made once, or fails it and says so. <!-- 20261122031202-S164.md -->
- feat: Coordinators switch their members' model and effort with `ruddr agent pick` <!-- 20261123151701-L213.md -->

## 0.135.4
<!-- at 1b407a34 -->

- fix: Answers the review's tips, definitions and folds at once: its language servers stay warm, shared with Files, read only the files you see, and copy out a review's base only once you ask there. <!-- 20261122050451-S161.md -->
- fix: Resume all lets go of every held chat as you pull it, and the latest pause or resume of a chat wins, so one you paused after Resume all stays paused through a restart. <!-- 20261122050451-S161.md -->

## 0.135.3
<!-- at 96850d94 -->

- fix: Interrupted lists only the agents still waiting for their next try, each by its name <!-- 20261123141423-L212.md -->

## 0.135.2
<!-- at 3da17ae4 -->

- fix: Every chat opens as it stands, from one model kept current, with nothing changing after it draws <!-- 20261121215503-A131.md -->

## 0.135.1
<!-- at 7f377a68 -->

- fix: Code's Work shows its rows at once: those the server keeps come first, even after a restart, and each that changed follows as it's read. <!-- 20261122030214-S159.md -->
- fix: Machine's list scrolls under its totals, and the bracket's label stands clear of it <!-- 20261122031353-L211.md -->

## 0.135.0
<!-- at 547e57bb -->

- feat: Draws the sign-in pages of ruddr.sh in the landing's own header, type, field and footer, with Welcome to Ruddr, the machine in a pill, the code in six boxes that check it at its sixth digit, and Enjoy the silence once signed in. <!-- 20261121190545-C11.md -->
- fix: Machine's close button stands at the panel's corner <!-- 20261122002122-L208.md -->
- fix: Files shows its tree, and the language server's colours, on your server <!-- 20261122004017-L206.md -->
- fix: Scrolling with the wheel glides at one speed <!-- 20261122004923-L207.md -->

## 0.134.0
<!-- at 835ce4a6 -->

- feat: Sets generated code apart in a review, such as Serverpod's client or what a `.review.yaml` names: folded under Generated at the list's foot, left out of every count, and opened on a click, its colours by its grammar alone. <!-- 20261122004328-S160.md -->

## 0.133.0
<!-- at 4e1e1440 -->

- feat: A parked unit's release carries its ruling to the member, ahead of the findings it overrules <!-- 20261121231758-L205.md -->

## 0.132.0
<!-- at aba8ddd0 -->

- feat: Lets an agent ask Ruddr to wake it once a unit's land ends or another agent rests, with `ruddr wake`, so no agent holds a call to wait. <!-- 20261121193844-S157.md -->

## 0.131.2
<!-- at 3ddb2d80 -->

- fix: The code in Files and the review reads at the first design's size: JetBrains Mono at 12.5 px on 20.6 px lines, at real size <!-- 20261121222932-L204.md -->

## 0.131.1
<!-- at f0047e6b -->

- fix: The projects list stays folded or open as you left it on each device, and the team strip shows each member's context <!-- 20261121212914-L203.md -->

## 0.131.0
<!-- at 8eae4a2f -->

- feat: The chat list filters to the projects you tick, or groups by project <!-- 20261121211620-L202.md -->

## 0.130.4
<!-- at d941b5d3 -->

- fix: Your answers, notes and messages reach the server at once, even while it's busy <!-- 20261121130344-S155.md -->

## 0.130.3
<!-- at ef39d6a0 -->

- fix: Another figure on the status bar swaps Machine to its tile, gliding to its size, and members read by their names <!-- 20261121195349-L200.md -->

## 0.130.2
<!-- at ae8e08fe -->

- fix: A project's rename says what it waits for, such as a unit's land <!-- 20261121192814-L199.md -->

## 0.130.1
<!-- at fc7b23de -->

- fix: A member's words that quote the watch tag no longer show as your message <!-- 20261121194220-L201.md -->

## 0.130.0
<!-- at a7a4d200 -->

- feat: Files and review colour every file as an editor does, and a Ctrl+click goes at once <!-- 20261121002324-A129.md -->
- fix: Files answers a Ctrl+click, a hover and a file at once <!-- 20261121034916-S148.md -->
- feat: Machine shows where your CPU, memory and disk go, by agent and by project <!-- 20261121103210-A126.md -->

## 0.129.1
<!-- at 208d2968 -->

- fix: Done and Answer take your press at once <!-- 20261121110640-L197.md -->

## 0.129.0
<!-- at 90be3d5a -->

- feat: Your agents' flags fold under your notes, one list per project, and any note can become an issue <!-- 20261121101200-A130.md -->

## 0.128.0
<!-- at 0b266896 -->

- feat: Ruddr's install finds what your machine lacks and offers to install it <!-- 20261121092701-S139.md -->

## 0.127.0
<!-- at 04d52ac2 -->

- feat: A stopped agent's chat says why and when it tries again <!-- 20261121093751-A127.md -->

## 0.126.0
<!-- at 99f6ea87 -->

- feat: An agent's live terminal, in colour and as it happens: Terminal in a chat's menu <!-- 20261121081055-A124.md -->

## 0.125.0
<!-- at 611a4411 -->

- feat: Agents resume on their own after a lost connection, a provider at capacity or a usage limit, and after you log back in <!-- 20261121002204-S146.md -->

## 0.124.0
<!-- at 310acebe -->

- feat: Files and review read any language whose server is installed, and the settings file adds any other <!-- 20261121051426-S149.md -->

## 0.123.2
<!-- at 70249d69 -->

- fix: Every chat's latest turn waits ready on the server, so any chat opens at once, even after a restart <!-- 20261121023029-S151.md -->

## 0.123.1
<!-- at 11801bb7 -->

- fix: A working agent's cache shows warm, and its countdown to a compaction starts only once it rests <!-- 20261121023432-S152.md -->

## 0.123.0
<!-- at c535cca3 -->

- feat: Ruddr installs on Linux and WSL with one script, from a bundle that needs no Dart or checkout. <!-- 20261120155412-S138.md -->

## 0.122.0
<!-- at e752d7aa -->

- feat: On a page whose notes go together, your answers wait with them for Send notes, and a note that waits can be edited <!-- 20261120200126-A120.md -->
- fix: The Mac app shows Ruddr's icon <!-- 20261120214251-L190.md -->

## 0.121.9
<!-- at 68e89b80 -->

- fix: A page on the desktop shows at 100%, as your browser does <!-- 20261120212602-L189.md -->

## 0.121.8
<!-- at cb32e324 -->

- fix: The app finds its server on any of Ruddr's ports <!-- 20261120153722-A121.md -->

## 0.121.7
<!-- at fc9438b3 -->

- fix: Every chat opens at once, from memory, and its side panel doesn't flash <!-- 20261121010805-L194.md -->

## 0.121.6
<!-- at 36cec35c -->

- fix: A page in the side panel shows where you left it when you come back to its chat <!-- 20261120223521-L192.md -->

## 0.121.5
<!-- at 626d65ed -->

- fix: A chat opens where you left it, without scrolling to what's new <!-- 20261120200909-L191.md -->

## 0.121.4
<!-- at 37483240 -->

- fix: On the desktop, a narrow chat's head takes two rows so its name reads <!-- 20261120184208-L188.md -->

## 0.121.3
<!-- at 262c00ac -->

- fix: A chat's row shows its newest line, not an older thread's news <!-- 20261120182928-L187.md -->

## 0.121.2
<!-- at 438ff97f -->

- fix: A list of chats by number, as "chats 16 and 25", shows each as its chat <!-- 20261120181833-L185.md -->

## 0.121.1
<!-- at a6a2290a -->

- fix: A chat opens faster: its newest page waits ready on the server <!-- 20261120175307-S140.md -->

## 0.121.0
<!-- at 27235cc6 -->

- feat: A team's work is one review, a row per unit <!-- 20261120120658-A117.md -->

## 0.120.0
<!-- at 8e20743d -->

- feat: Files reads a repository's files in Code <!-- 20261120174917-A118.md -->

## 0.119.0
<!-- at 8a54fe76 -->

- feat: The server finds its folder, its port, its tools and your shell by itself <!-- 20261120145509-S137.md -->

## 0.118.0
<!-- at ee2d4c0c -->

- feat: The app builds and runs on macOS <!-- 20261120164905-A123.md -->

## 0.117.2
<!-- at 07f2236a -->

- fix: An active chat opens at once <!-- 20261120173324-L186.md -->

## 0.117.1
<!-- at 5c103239 -->

- fix: On the phone, a sheet pulls up from anywhere on its list, not only its handle <!-- 20261120152449-L183.md -->

## 0.117.0
<!-- at ea873e7c -->

- feat: Files reads a repository's worktrees, with the language server <!-- 20261120083949-S132.md -->

## 0.116.0
<!-- at 79089ed2 -->

- feat: A chat's review holds every folder it wrote in <!-- 20261120084720-A116.md -->

## 0.115.0
<!-- at 367c28de -->

- feat: A message's "chat 26" shows as that chat, as your mentions do <!-- 20261120122910-L181.md -->

## 0.114.0
<!-- at f1f2f30d -->

- feat: Rename a project from its name or its menu <!-- 20261120034838-A111.md -->

## 0.113.1
<!-- at c2dcfac2 -->

- fix: Answering the last decision takes you back where you opened it <!-- 20261120103643-L180.md -->

## 0.113.0
<!-- at 0048b981 -->

- feat: Code, a project's view, lists the work to review <!-- 20261120081032-A115.md -->

## 0.112.1
<!-- at 0163e6bc -->

- fix: A role's path can be selected and copied <!-- 20261120080525-L179.md -->

## 0.112.0
<!-- at f3fc8a3b -->

- feat: Role… in a chat's menu <!-- 20261120051013-A119.md -->
- feat: A team's work is one review, a row per unit, with the reviewer's findings on their lines <!-- 20261120061634-S131.md -->

## 0.111.0
<!-- at 14d46b37 -->

- feat: Name a chat as you make it <!-- 20261120070528-L178.md -->

## 0.110.1
<!-- at 91584815 -->

- fix: The margin scrolls as smoothly beside a page's images as beside its words <!-- 20261120055044-L177.md -->

## 0.110.0
<!-- at 3cc806c6 -->

- feat: On the phone, every menu, list and door as on the desktop <!-- 20261120021205-A114.md -->

## 0.109.0
<!-- at 74ccab2b -->

- feat: A team can run its units on its own branch <!-- 20261120042756-S134.md -->

## 0.108.0
<!-- at 29165d6c -->

- feat: A chat's review holds every folder it wrote in, and what it hasn't committed <!-- 20261120033103-S130.md -->

## 0.107.3
<!-- at a796c78a -->

- fix: A sub-agent's hand-back never shows as your message, even for a moment <!-- 20261120042554-L176.md -->
- fix: A message you send while the agent works never shows sent and queued at once <!-- 20261120042554-L176.md -->

## 0.107.2
<!-- at e750e8ec -->

- fix: A decision opened from the chat or a notification goes back to the chat, and one opened from a list to that list <!-- 20261120021801-L175.md -->

## 0.107.1
<!-- at b4c2ae63 -->

- fix: On the phone, the keyboard closes once your answer to a decision is given <!-- 20261120004947-L174.md -->

## 0.107.0
<!-- at dd90226e -->

- feat: Every list has + and Find, and each thing one menu, on a right-click too <!-- 20261119212411-A113.md -->

## 0.106.0
<!-- at f6b7e474 -->

- feat: A chat can take a role after it's made <!-- 20261119211911-S133.md -->

## 0.105.1
<!-- at ccf110b3 -->

- fix: Pasting an image on the phone no longer makes the keyboard suggest a character <!-- 20261120001405-L173.md -->

## 0.105.0
<!-- at 50708199 -->

- feat: A project renames with its folder, its agents resuming there as they ran. <!-- 20261119195958-S129.md -->

## 0.104.2
<!-- at 6bd765ac -->

- fix: A thread waiting on you with a long last message stays inside its card <!-- 20261119230540-L171.md -->
- fix: A thread opened whole shows its newest message first <!-- 20261119230540-L171.md -->

## 0.104.1
<!-- at bf6e2bf7 -->

- fix: A count keeps its own width beside a long time <!-- 20261119220832-L172.md -->

## 0.104.0
<!-- at abb6a9c7 -->

- feat: Keys for a new chat, Find, Rename and the three doors, and every icon tells what it does <!-- 20261119192707-A112.md -->

## 0.103.0
<!-- at 21a6e12c -->

- feat: A click on an open thread's head folds it <!-- 20261119211158-L170.md -->
- feat: A thread you leave folds toward your pointer, and the threads past it follow, so none jumps or is left far away <!-- 20261119211158-L170.md -->

## 0.102.2
<!-- at 7c1317d1 -->

- fix: The coordinator role names the owner plainly, explains its words, and fits a project with no look to draw <!-- 20261119204012-L169.md -->

## 0.102.1
<!-- at bb4756c9 -->

- fix: Opens a thread's card, or a page note's, around your pointer as you rest on it, and moves nothing under it until you leave the panel. <!-- 20261119174528-A110.md -->

## 0.102.0
<!-- at e0cf4e35 -->

- feat: The coordinator role says how to speak to you, how to put work before you on drawn pages, and how to run its team <!-- 20261119193903-L168.md -->
- feat: The picker lists Codex's gpt-6.2-astra and gpt-6.2-sol, and the reviewer role Ruddr ships runs gpt-6.2-astra <!-- 20261119193903-L168.md -->

## 0.101.0
<!-- at 91716a14 -->

- feat: In an expanded panel, a Back or Esc that would leave what it shows first brings it back to its width, still showing it <!-- 20261119172010-L167.md -->

## 0.100.0
<!-- at 76e4c4a0 -->

- feat: Lets a role say when its agents start fresh: never, on a skills change, or between units. <!-- 20261119145549-S125.md -->

## 0.99.0
<!-- at 0b3e0770 -->

- feat: A unit's card shows its whole title, with its kind after where it stands, and opens over its bar near the window's foot <!-- 20261119161712-L166.md -->

## 0.98.0
<!-- at 82346429 -->

- feat: Ctrl+T opens a new page from anywhere in a chat, and the head of a chat's Pages has + for one <!-- 20261119145030-A109.md -->

## 0.97.0
<!-- at f064951e -->

- feat: A thread whose title is its first message shows the title alone, and a click on its title renames it <!-- 20261119144045-L165.md -->

## 0.96.1
<!-- at 91795e04 -->

- perf: New project's repositories come at once. <!-- 20261119141412-S126.md -->

## 0.96.0
<!-- at 5c3fdea5 -->

- feat: A project's Decisions has no topic chips, and Find finds a topic by its name. <!-- 20261119125354-L164.md -->

## 0.95.0
<!-- at 48d4cb1e -->

- feat: Lets a Codex role leave out skills, apps and features, as a Claude one can. <!-- 20261119125304-S124.md -->

## 0.94.1
<!-- at 7057c0ed -->

- fix: New project takes your folder; the server read every folder as missing. <!-- 20261119135033-S127.md -->

## 0.94.0
<!-- at f12907e9 -->

- feat: Says New project is looking for your repositories while they come, one of its faces working beside the words, and says so when the server couldn't look for them. <!-- 20261119130709-A108.md -->

## 0.93.2
<!-- at 0b92edb0 -->

- fix: Reads Orca's worktrees for Bring in when Orca's CLI is on your login shell's PATH alone, as in WSL, where the server found none. <!-- 20261119114049-S123.md -->
- fix: Says Orca in Bring in, with the worktree's name, for a session kept in one of Orca's worktrees, whether or not it runs. <!-- 20261119114049-S123.md -->

## 0.93.1
<!-- at 00da9436 -->

- fix: A thread waits on you only until you've read its reply, so Threads counts what's new. <!-- 20261119120428-L163.md -->

## 0.93.0
<!-- at 602b19c3 -->

- feat: Shows a chat's scrollbar as its thumb alone, with the day and time you'd land on beside it as you drag it, and lets the phone's thumb take a touch near it. <!-- 20261119115259-A107.md -->

## 0.92.0
<!-- at 53007954 -->

- feat: Threads shows once a chat has one, and New thread in a chat's menu starts the first. <!-- 20261119112620-L162.md -->

## 0.91.0
<!-- at f721834f -->

- feat: Prints `ruddr` help by form: `ruddr --help` a line per command, `ruddr <group> --help` that group's commands in full, and `ruddr <group> <command> --help` that command's alone. <!-- 20261118033836-S122.md -->
- feat: Answers a wrong `ruddr` command line with the help of the command it names, and an unknown group or command with the top list after saying so. <!-- 20261118033836-S122.md -->
- perf: Shrinks the ruddr skill every agent loads to a core of what help can't say and each unit's calls, sending anything else to `ruddr --help`. <!-- 20261118033836-S122.md -->

## 0.90.0
<!-- at c052e95c -->

- feat: Lets a role's file say what its Claude agents leave out, with `skills-off:`, `tools-off:` and `connectors: off` in its frontmatter, and relaunches who runs in it when they change. <!-- 20261117231449-S121.md -->

## 0.89.2
<!-- at 8a37fc05 -->

- fix: A Codex member's sends to its coordinator, a sibling or another chat run without a request. <!-- 20261118012603-L161.md -->

## 0.89.1
<!-- at cf22b490 -->

- fix: On the phone, Back from a decision's option goes to its question first. <!-- 20261118003758-L160.md -->

## 0.89.0
<!-- at 564bb0df -->

- feat: Threads stands in every chat's header, so a thread can start from nothing. <!-- 20261117231612-L159.md -->

## 0.88.2
<!-- at 4ca44007 -->

- fix: The list's dot on a chat goes once you see it, even while something there still waits, which Needs you holds. <!-- 20261117220325-L158.md -->

## 0.88.1
<!-- at eb86e46e -->

- fix: Types the first task of a member started with `ruddr agent start` as its coordinator's message, so the member's answer to it no longer keeps a dot on the coordinator's row. <!-- 20261117184226-S120.md -->
- fix: Clears, once, the dots that members' earlier answers to their first tasks kept on their coordinators' rows. <!-- 20261117184226-S120.md -->

## 0.88.0
<!-- at 0f816270 -->

- feat: Opens a day far up a chat at once, from a click on it on the line of days or letting go of the line there, reading only the pages around it; scrolling down from there reads on to the latest, and what arrives meanwhile waits below for the button to the latest. <!-- 20261116213704-A106.md -->

## 0.87.0
<!-- at 9722abc2 -->

- feat: Shows one quiet scrollbar everywhere, only while you scroll or point at what scrolls: a slim thumb that widens as you reach for it, where a click on its track pages there; on the phone, a thinner one that never takes a touch. <!-- 20261116181441-A105.md -->
- feat: Measures a chat's whole history in its thread's scrollbar from the first frame, so a page coming in above changes nothing you see. <!-- 20261116181441-A105.md -->
- feat: Lines up a chat's days at the thread's edge as you scroll, the newest roomiest; a click on a day goes to its first message, and dragging the stretch on screen scrolls with the day and time beside it; on the phone, a fling brings a handle with the same line. <!-- 20261116181441-A105.md -->

## 0.86.0
<!-- at d8e9ba80 -->

- feat: Stages what you're writing with a right-click on Send, a long press on the phone, or Ctrl+S, so you can send something else first; a tab over the box holds what's staged, on every device, and a click on it, or Ctrl+S in an empty box, brings the newest back. <!-- 20261116160739-A104.md -->
- feat: Lists what's staged as you rest on its tab, or long-press it on the phone, each message brought back or discarded from its row. <!-- 20261116160739-A104.md -->

## 0.85.0
<!-- at 0d30ef8c -->

- feat: Adds Find to a chat's and a project's Pages, which shows the pages, artifacts, live pages and links whose title, file, address or why line hold what you type, in their groups, and how many. <!-- 20261116111253-L155.md -->
- feat: Widens Find in the phone's app bar over the title while it holds words or has the keyboard, in Decisions, Notes and Pages. <!-- 20261116111253-L155.md -->

## 0.84.0
<!-- at 4395c025 -->

- feat: Highlights a review's code as its language reads it and names the function or class each change is in; Ctrl+click or F12 on a name opens its definition under its line, and resting on one shows what its language says of it. <!-- 20261116145113-A102.md -->

## 0.83.0
<!-- at ddebe3a2 -->

- feat: Opens a review on the phone as a page of its chat: its files and commits in their groups, its code wrapped under each line's indent with a box per change to tap, a long press noting a line, and its threads and Send notes in the page's sheet. <!-- 20261116113610-A103.md -->

## 0.82.0
<!-- at fd2a2b2b -->

- feat: Sends a note to one of its project's chats as your message from its Send to an agent, with its images, and removes it from Notes with an Undo. <!-- 20261116105930-L153.md -->
- feat: Adds Find to Notes, which shows the notes whose title or text hold what you type, and how many, and adds × to Decisions' Find to clear it. <!-- 20261116105930-L153.md -->

## 0.81.0
<!-- at 60620774 -->

- feat: Opens a chat's branch, or the review its agent opens, as a review in its Pages: its files and commits to review, its code to mark change by change, a commit or the commits since your review as a lens, and notes on lines as the page's threads. <!-- 20261116091017-A101.md -->

## 0.80.5
<!-- at c292eea0 -->

- fix: Go back from a page picked from a project's Pages on the phone to those Pages once, not through its chat's Pages first, which looked the same <!-- 20261116104525-L154.md -->

## 0.80.4
<!-- at e22fb90a -->

- fix: Pass an answer in a chat, or on a decision a notification opened, on only to the decisions the chat opened after it, staying on the last with older ones left on you; a project's view and a page still pass on to older ones too <!-- 20261116093758-L151.md -->

## 0.80.3
<!-- at a2fd79e8 -->

- fix: Show a unit parked on your call as a wait on you in Today and Next, hatched on its builder's lane from the park to its release, drop or land, with the builder's next work drawn over it and a bar through the park whole <!-- 20261116085537-L150.md -->

## 0.80.2
<!-- at bb5d9fa3 -->

- fix: Give a chat's state the whole screen when it goes full screen on a phone turned sideways, its row with Mark all read at the top, the chat's head, strip and composer gone and the phone's bars hidden until it comes back <!-- 20261116082621-L148.md -->

## 0.80.1
<!-- at 9bad541a -->

- fix: Keep a removed line's note on the commit that removed it once a review's base moves past the note's commit, waiting on you with its unread reply, and saying its lines changed only where the base changed them <!-- 20261116081251-L147.md -->

## 0.80.0
<!-- at 7ba04229 -->

- feat: Reads a review's code with its language's server, Dart's first, for each file's highlighting at both ends, each change's enclosing symbol, and a position's definition and hover. <!-- 20261116053708-S116.md -->
- feat: Stops a review's language servers as its chat pauses or the review is dropped, with at most three running at once. <!-- 20261116053708-S116.md -->

## 0.79.0
<!-- at 1ac56959 -->

- feat: Reads a review of a chat's branch or a PR in Ruddr's own server, its files, changes and commits, with your marks kept by each change's content and the commits since your last look. <!-- 20261116023537-S115.md -->
- feat: Lets an agent open a review on its chat with `ruddr review open`, and gives it your notes on the review's lines with those lines' text. <!-- 20261116023537-S115.md -->
- feat: Adds a line to the chat, naming its commit, each time a review's branch or PR gets a new head. <!-- 20261116023537-S115.md -->

## 0.78.1
<!-- at be955433 -->

- fix: Read a chat's older messages as you go up after the connection comes back, when more than a page came while it was down and a page's card left the chat and came back <!-- 20261116062049-L146.md -->

## 0.78.0
<!-- at 747ed817 -->

- feat: Shows the history's line at the top of a chat's thread while its older messages are read back, through every page as they come in, and at the top of a thread's messages in its card and panel <!-- 20261116055317-L145.md -->

## 0.77.0
<!-- at 36a712ae -->

- feat: Lets you select and copy what you read outside the chat's thread too: your messages in its threads, a page's notes, a decision, the chat's state, What's new and Changes, and the machine panel, with Search beside Copy, while their rows and buttons keep their press <!-- 20261116043048-L144.md -->

## 0.76.0
<!-- at 7dbb8b50 -->

- feat: Gets WebView2 ready as the app starts on Windows, so a run's first page opens as fast as the next; names the chat that holds a page in its bar and its agent in a new note's field; and says in both chats when another chat's agent takes a page, its card leaving the chat it left <!-- 20261116030531-A100.md -->

## 0.75.1
<!-- at d37803dc -->

- fix: Shows a page's file under its title in Pages' gallery and pictures, saves a note without its blank lines at either end, ends a project's chats in Projects with Archived, and keeps New project's faces to one row <!-- 20261116034706-L143.md -->

## 0.75.0
<!-- at d1aff85a -->

- feat: Lists in a chat's Pages only the links of the messages its agent ends a turn with, reading every chat's record again once <!-- 20261116032716-L142.md -->

## 0.74.0
<!-- at 06582a8e -->

- feat: Shows a chat's preview on hover only while Ctrl is held, keeping the last one on screen while the next one loads <!-- 20261116025923-L141.md -->

## 0.73.0
<!-- at b35fbfaa -->

- feat: Gives a chat whose agent made artifacts and no page its Pages, pictures each artifact in Pages' pictures and gallery, and lists the project's other chats' artifacts under each chat's name, in a chat's Pages and the project's <!-- 20261116012831-A99.md -->

## 0.72.0
<!-- at d34c7ec8 -->

- feat: Shows a chat's Today and Next on the phone, each lane headed by its member's face and a tap opening a unit's sheet, lets Next show the queues alone on both devices with no legend, and puts the state full screen on a phone turned sideways <!-- 20261116001705-A98.md -->

## 0.71.0
<!-- at 6d8d8bcc -->

- feat: Says so in both chats when another chat's agent opens a page and it moves there, each line naming the other chat. <!-- 20261116004311-S114.md -->

## 0.70.0
<!-- at 8641757f -->

- feat: Tells which chats' agents made artifacts, pictures each artifact's file light and dark, and lists a project's artifacts across its chats, each under its chat. <!-- 20261116001356-S113.md -->

## 0.69.0
<!-- at 29c198ba -->

- feat: Lets you make a project of a folder from + or the foot of the projects, named and in the colour its agents' avatars take, and change a project's colour from the dot in its Overview <!-- 20261115145912-A94.md -->

## 0.68.0
<!-- at 7b9854ff -->

- feat: Lets you save a running team as a template from its coordinator's menu, the project's own or yours everywhere, for New team to start from. <!-- 20261115085028-A97.md -->
- feat: Puts a chat's doors and team on its title's line on the phone wherever the screen is wide enough, as when it is turned sideways <!-- 20261115203723-L140.md -->

## 0.67.1
<!-- at f24cd54e -->

- fix: Takes a call's notification down on the phone once it stops waiting on you, and leaves every other one as Ruddr comes to the front <!-- 20261115160957-L139.md -->

## 0.67.0
<!-- at 05578191 -->

- feat: Lets you start a team from a template, the project's own or yours everywhere, or empty, and keep roles and team templates in Roles and teams, each edited where it stands. <!-- 20261115072220-A90.md -->
- feat: Shows a dot for each unit queued for a member in the team's strip, the one under way filled and one waiting on you in the accent, with its card on a rest and its item in the state on a click <!-- 20261115124252-A92.md -->
- fix: Shows and saves a role's instructions only in the project they were read for, never in another project's role of the same name <!-- 20261115143831-L138.md -->
- feat: Tells each phone a call was pushed to once it no longer waits for you, wherever you answered, read or saw what it's about, so its notification can go. <!-- 20261115153758-S112.md -->

## 0.66.1
<!-- at fa3f568f -->

- fix: Resumes an ended chat on the session it ran last when you send it a message or name it with an @, as a paused one does, and says so when it has no session to resume. <!-- 20261115115347-S111.md -->

## 0.66.0
<!-- at a5c721e7 -->

- fix: Draws no line around the chat's message box as you write in it, as no other message box does <!-- 20261115102427-L134.md -->
- feat: Keeps a page's settled and withdrawn questions among its threads, under Resolved with what settled them, on the desktop's margin and the phone's sheet <!-- 20261115110743-L135.md -->
- feat: Lists the units a member's +N stands for in Next as you rest on it, each opening as its block does <!-- 20261115120821-L136.md -->
- fix: Counts every agent Pause all's hold on the phone stops, members and resting ones too, and those working, as 8 agents (3 working) <!-- 20261115121358-L137.md -->

## 0.65.1
<!-- at 99632b21 -->

- fix: Names, after a decision's new captures, each screen one option has and another lacks, which the capture bar would draw Missing <!-- 20261115074002-L131.md -->

## 0.65.0
<!-- at 4f7191a8 -->

- fix: Glides every list, panel and menu a notch at a time on the mouse wheel, as the chat's thread does <!-- 20261115075803-L132.md -->
- feat: Brings a deleted note back with the toast's Undo, its delete reaching the server once the toast goes or the app closes <!-- 20261115083413-L133.md -->
- fix: Keeps no note empty: one you empty goes as you leave it, with its Undo, and none is saved empty <!-- 20261115083413-L133.md -->

## 0.64.0
<!-- at 86f7202f -->

- feat: Lets a coordinator give a passed unit back to its member with `ruddr unit findings`, as after a land that failed, whose line now says so. <!-- 20261115083628-S110.md -->

## 0.63.0
<!-- at 4603cd2d -->

- feat: Puts the phone's keyboard away once Send sends, the thread following its foot down. <!-- 20261115045959-L129.md -->
- feat: Moves Pause all from Home's foot on the phone to the machine's sheet, which shows This PC and Remaining at the phone's size with their bars, Hold to pause all at its foot saying how many chats it pauses, and Hold to resume all there while they're paused. <!-- 20261115045959-L129.md -->
- feat: Lets a phone sheet whose list is longer than it be pulled up by its grab, or by its list from its top, a page's threads to the page under its app bar, and pulled down to rest again, its list fading at its foot meanwhile. <!-- 20261115050953-A96.md -->
- feat: Starts a new chat with No role on both devices, until you pick one. <!-- 20261115063220-L130.md -->

## 0.62.0
<!-- at e4fadc69 -->

- feat: Gives a chat's head on the phone a second row for its doors, its team's faces at its start and Pages, Threads and Decisions at its end, their words turning into icons when the team is long. <!-- 20261115032256-A95.md -->
- feat: Moves a chat's Pause on the phone into its ⋮ menu, where it is no easy target beside the name. <!-- 20261115032256-A95.md -->
- feat: Shows the phone's sheets at its own sizes, rows 48 px high with words at 15 px and icons at 20 px, 20 px in from their sides, their ground running under the phone's bar. <!-- 20261115033504-L128.md -->
- feat: Titles a chat's ⋮ sheet on the phone with its name and its project, a line parting Delete… from the rest. <!-- 20261115033504-L128.md -->
- feat: Shows the agent's avatar and role atop the phone's model picker, its tabs 40 px tall. <!-- 20261115033504-L128.md -->
- feat: Shows a page's question in the phone's sheet on its own ground, inset in the sheet's grey, its head above it. <!-- 20261115033504-L128.md -->
- feat: Puts a new chat's chips on the phone in a row of their own under its name, at the phone's size. <!-- 20261115033504-L128.md -->
- feat: Ends a page's threads sheet's title row with the notes' switch on the phone, Threads at its start. <!-- 20261115033504-L128.md -->
- feat: Starts a new team's chats with the faces New team's sheet showed them with, and its coordinator's chat with the name the sheet gave it. <!-- 20261115054803-S108.md -->

## 0.61.0
<!-- at 83359084 -->

- feat: Lets a Codex member run its `ruddr unit` calls, `next`, `show`, `done`, `ask`, `findings` and `pass`, with no approval, by the rule the server writes beside yours as it starts. <!-- 20261115025004-S107.md -->
- feat: Lets `ruddr unit done`, `ask` and `findings` read their text from `--file`, so a Codex member gives its findings with no approval. <!-- 20261115025004-S107.md -->

## 0.60.0
<!-- at 9e9abcfb -->

- feat: Shows your running Claude and Codex agents by repository on a first start and from + → Bring in…, each brought in with the name and face you give it, alone, as another's member or all at once. <!-- 20261115014517-A89b.md -->
- feat: Says in Bring in and in the chat list how each agent is coming in: stopping where it ran, after its turn, or once you close it there. <!-- 20261115014517-A89b.md -->
- feat: Opens New chat and Bring in… from +, as a menu on the desktop and a sheet on the phone. <!-- 20261115014517-A89b.md -->

## 0.59.0
<!-- at 4d81f0c6 -->

- feat: Draws a page thread's light line to what it's on while you rest on its card in the margin. <!-- 20261115020507-L127.md -->
- feat: Shows a page thread's card you rest on without its message box, which opens once you click into the thread. <!-- 20261115020507-L127.md -->
- fix: Keeps the card you move to from a page thread's card below it under the pointer, pushing the cards below it down. <!-- 20261115020507-L127.md -->
- fix: Lays a page's threads out above the margin's Resolved row, so that it covers none of them. <!-- 20261115020507-L127.md -->

## 0.58.0
<!-- at 6bde3246 -->

- feat: Opens a chat's menu from its row's right-click, its header's ⋯ or the phone's ⋮, to rename it, start it fresh with Undo, pause it, archive it or delete it <!-- 20261114234521-A89a.md -->
- feat: Keeps archived chats at the list's foot and in their project's Overview, each with Reopen <!-- 20261114234521-A89a.md -->
- feat: Lists what waits on you in a chat newest first in the card beside its row of Needs you. <!-- 20261115005111-L126.md -->
- feat: Opens a decision from its question on its card in a chat, and from its code on its lines there. <!-- 20261115005111-L126.md -->
- fix: Drops the "on the question" mark from your notes in a decision's own thread, keeping it on a note on an option or a capture. <!-- 20261115005111-L126.md -->

## 0.57.1
<!-- at d72078c3 -->

- perf: Holds a working avatar still while another screen covers it, as on the phone under a chat or a page. <!-- 20261114232456-L125.md -->

## 0.57.0
<!-- at e1e76284 -->

- feat: Draws a team's day as Today and Next on the desktop: a lane an agent, each unit a bar while it was built, reviewed or fixed, a wait on you hatched, a dashed line where you last read it, and each member's queue as blocks right of now; the wheel scrolls back, Ctrl with it zooms, 1 h, 4 h and Today set it, a rest on a bar or a block shows its unit, and a click opens its item. <!-- 20261114223511-A91b.md -->

## 0.56.0
<!-- at c8dac7bf -->

- feat: Adds Pause all and Resume all at the status bar's end and the phone's foot, each pulled by a one-second hold: Pause all first lists what blocks it, else shows each agent's step until all have stopped, and each chat it paused can come back alone with Resume this chat. <!-- 20261114184040-A86.md -->
- feat: Shows where things stand as one list: features under way over two lines, then fixes, then what's up next, each with a marker saying what it is and where it stands; Done and Flags fold to their counts, and the routine sits as pills at the foot. <!-- 20261114211213-A91a.md -->
- feat: Keeps what changed new until you read it, by its ✓, a rest of about a second on its row, a click, or Mark all read; opening the state reads nothing, and what you read on one device is read on the other. <!-- 20261114211213-A91a.md -->
- feat: Opens an item's history in place as a thin timeline, the latest step first, one item at a time. <!-- 20261114211213-A91a.md -->

## 0.55.0
<!-- at e84c47c6 -->

- fix: Shows the chip of an artifact Claude links in its chat, at each publish of it. <!-- 20261114145046-S105.md -->
- feat: Opens the agents you can mention as you type @ in any box, this chat's team first, then every chat in every project; Up and Down move, Enter or Tab picks, and a pick is a chip that Backspace takes out whole. <!-- 20261114162622-A85.md -->
- feat: Writes each mention out as `@name (chat N)` for the agent your message goes to, and nowhere else. <!-- 20261114162622-A85.md -->
- feat: Draws every message's mentions as chips, yours and an agent's, a click opening that agent's chat. <!-- 20261114162622-A85.md -->

## 0.54.0
<!-- at 381322a5 -->

- fix: Keeps a live page's title as it opens and as it wakes, from sleep or a renderer's end, whichever its site tells first, its title or its address <!-- 20261114170739-L124.md -->
- feat: Adds Pages to a project's views, after Decisions, on the desktop's Projects and the phone's: every page of its chats in Waiting on you, Answered and Settled, each naming its chat, its row counting those waiting on you <!-- 20261114174249-L121.md -->
- feat: Starts a chat's agent fresh in the same chat, a new session from its role's instructions, which Undo takes back to the earlier session, and lets a coordinator start a member fresh with `ruddr agent fresh`. <!-- 20261114175422-S101.md -->
- feat: Archives a chat, a coordinator's members with it, pausing each, and reopens it, resuming each. <!-- 20261114175422-S101.md -->
- feat: Deletes a chat, any chat, and a coordinator's members with it, leaving its pages, decisions and sessions. <!-- 20261114175422-S101.md -->
- feat: Reads roles and team templates from the project's repository as well as yours, the project's in place of yours of the same name, and starts a team from a template or saves one from a running team. <!-- 20261114175422-S101.md -->
- feat: Gives a resumed or relaunched agent its role's instructions as the role's file has them now, as a new chat gets them. <!-- 20261114175422-S101.md -->
- feat: List a chat's artifacts and every link that went by in its Pages, each group folding past five, a link's × or swipe removing it, and its links under a new page's field <!-- 20261114183415-L118.md -->

## 0.53.0
<!-- at 864600c2 -->

- feat: Opens every link on the phone as a live page on its own screen, claude.ai's too, its app bar holding its title and site, the count of the chat's open pages, which lists them in a sheet a swipe closes a page from, and ⋯ with the desktop's controls and Open in Chrome. <!-- 20261114132651-A93.md -->
- feat: Keeps 2 live pages awake on the phone, 1 of them pinned, stops their timers while the app is in the background, and brings each chat's open pages back across a restart. <!-- 20261114132651-A93.md -->
- feat: Takes Android's Back on a live page back through the site first, then up to the chat's pages, where the app bar's ← goes up at once. <!-- 20261114132651-A93.md -->
- fix: Keeps the app running on the phone when Android ends the renderer of its web pages: each live page falls asleep in its place, and a page of Ruddr opens again where it stood. <!-- 20261114132651-A93.md -->
- feat: Keeps the phone's frame on a phone turned sideways and in any window under 600 px wide or 480 px tall: one screen at a time, no rail, the whole width the screen's <!-- 20261114151748-L122.md -->
- feat: Makes a state item from the units added under it, a fix with --fix, standing where its units stand. <!-- 20261114160905-S102.md -->
- fix: Keeps an item open while one of its units is dropped and another is still to come. <!-- 20261114160905-S102.md -->
- feat: Teaches agents the state calls item, next, done, fact and flag, the running ones included. <!-- 20261114160905-S102.md -->

## 0.52.0
<!-- at bb3f2587 -->

- feat: Lists a chat's artifacts and every link that went by in it, once each with when it last did, local ones marked, and keeps a link you remove from its Pages off them until it goes by again. <!-- 20261114121755-S103.md -->
- fix: Shows a paused chat as paused after a restart, never as exited, and removes the finished terminals hc kept for the chats a restart pauses. <!-- 20261114141310-S104.md -->

## 0.51.0
<!-- at edf77b36 -->

- feat: Pauses every running agent at once with the server's Pause all, refused while one is blocked on you, and brings back what it stopped with Resume all or its Cancel, each with its session <!-- 20261114093955-S95.md -->
- feat: Lists your running agents by repository, worktrees and clones under their main folder, each with where it runs and how it stands, and brings one in at once, or as another's member, waiting where it runs until it can come in, across a restart too <!-- 20261114105845-S100.md -->

## 0.50.0
<!-- at 627f55f6 -->

- feat: Keeps a chat's threads, each your message in one reaching its agent tagged with it and the turn it starts answering there, the chat showing the thread's line alone. <!-- 20261114072928-S94.md -->
- feat: Lets an agent open, answer and resolve a thread of its chat with `ruddr thread open`, `reply` and `resolve`. <!-- 20261114072928-S94.md -->
- feat: Gives a chat threads of its own: Reply in thread on a message, or the Threads panel's box, starts one; each stands as one line in the chat under what started it, and behind the chat's Threads door its cards wait on you, answered or settled, opening whole as you rest on them, with Resolve and the whole panel, on the desktop and on the phone; a reply in one dots its chat in the list. <!-- 20261114103006-A84.md -->
- feat: Opens a new page from Ctrl+T, + or the title's list, taking words to search or an address, and searches words you select from the chat's menu, with your search engine <!-- 20261114115917-L119.md -->

## 0.49.0
<!-- at 697186cd -->

- feat: Keeps images in a project's notes, pasted or picked by the clip in Notes and the note dialog, shown under a note's words as a message's <!-- 20261114111454-L114.md -->

## 0.48.0
<!-- at ec13dcba -->

- feat: Shows a chat's pages as a list, with each page's picture on its row, or as a gallery, one button in Pages' head turning them and Pages opening in the style you left it, on the desktop and on the phone apart; each picture in your theme. <!-- 20261114073338-A82.md -->
- feat: Show a decision its agent withdrew as Withdrawn, with its reason and time, out of Needs you and Not blocking, and take a page it dropped off the pages, its line in the chat naming the questions it took along, until page open brings it back <!-- 20261114094554-A72.md -->

## 0.47.0
<!-- at 11ffd9fb -->

- feat: Adds a note from anywhere in Ruddr: the note button on the status bar, or Ctrl+Shift+N, opens a small dialog at the bottom right that files into the project you're in, and Keep or Ctrl+Enter folds it into a notification whose Open shows the note in that project's Notes. <!-- 20261114061024-A88.md -->
- feat: Styles a note's Markdown in Notes as you write it, as in every message box. <!-- 20261114061024-A88.md -->
- feat: Keep a chat's web pages as you left them while you're away, as tabs in the panel's head with Back, Reload and ⋯, up to six awake and the rest asleep until you show them, across a Reopen and a restart <!-- 20261114083356-L105.md -->
- feat: Lands a team's passed units with `ruddr unit land`, checked under the project's guard in a scratch worktree, then committed, pushed and handed to its after-land script as the team's settings say, a failure waking the coordinator. <!-- 20261114084429-S80.md -->

## 0.46.0
<!-- at c2933a1f -->

- fix: Show a page's note as you rest on its card in the margin exactly as when you click it, its replies with their faces and its Reply box, only the click ringing it <!-- 20261114062820-L116.md -->
- feat: Resolve a page's thread yourself with the check on its card's head, on the desktop and the phone, the card folding into Resolved until you write in it again <!-- 20261114065235-L117.md -->

## 0.45.0
<!-- at 9ecbb147 -->

- feat: Lets an agent open and publish a Markdown file as a page with `ruddr page open` and `ruddr page publish`, drawn as the chat draws Markdown, its first heading its title. <!-- 20261113201754-S93.md -->
- feat: Pictures each version of a page as it is opened or published, light and dark, and keeps the style of your lists of pages, one for the desktop and one for the phone, for the app to show. <!-- 20261113201754-S93.md -->
- feat: Loads a chat and its page as your pointer rests on its row, and shows it as a preview in place of yours once it stands still: leaving the row or a key brings yours back, and a click keeps it, opening at once. <!-- 20261114033546-A65.md -->
- fix: Keep every card in the page margin whole, in two piles at its ends that count the cards they hold out of sight, the card you write in always in sight, a card you rest on moving the others aside, and the wheel over the margin as fast as over the page <!-- 20261114042250-L113.md -->
- fix: Leave a page or a decision at once with the back arrow in its bar, from its margin, a thread, a note you write or its history, while Escape still goes back one step at a time <!-- 20261114051134-L115.md -->

## 0.44.0
<!-- at 86aa4205 -->

- feat: List paused chats below the idle ones, a chat moving down as you pause it and back as it resumes <!-- 20261114033359-L112.md -->

## 0.43.0
<!-- at d3d40b8e -->

- feat: Runs a coordinator's team through Ruddr with ruddr unit: each unit's brief is a file and its place, status and rounds the server's, a member resting is handed its next, a done goes to its reviewer in a review worktree with its patch applied, findings go straight back, and only a pass, a light unit's done, a question, a block, a third round, a repeat's park or a stall wakes the coordinator, a minute's wakes as one. <!-- 20261113172347-S79.md -->
- feat: Lists each member's unit in hand, its queue and its context in ruddr agent ls. <!-- 20261113172347-S79.md -->
- feat: Reads the team's workflow, its lanes, members' reviewers, compaction and stall, from team.yaml beside the roles, again as it changes, keeping the last good one when it can't be read. <!-- 20261113172347-S79.md -->
- feat: Lets `ruddr unit release` take a parked unit back to its member with its findings, or pass it with `--flag`, its repeat kept as a flag. <!-- 20261113172347-S79.md -->
- feat: Teaches every agent the ruddr unit calls, the coordinator's, a member's and a reviewer's, in the ruddr skill, which the Claude chats already running take in one relaunch. <!-- 20261113172347-S79.md -->
- fix: Pauses the chats whose agents a WSL restart, Windows shutting down or logging out, or a lost hc holder stopped, so each resumes on its session with its model and effort, instead of ending them. <!-- 20261114032558-S99.md -->

## 0.42.1
<!-- at a2b941ea -->

- fix: Draw no line above the message box while where things stand passes under it <!-- 20261114032033-L110.md -->

## 0.42.0
<!-- at 9937c6c0 -->

- feat: Teaches the agents that an answer ending in a choice is its decision, their turn ending with `·` alone <!-- 20261114000939-L108.md -->
- fix: Keep a page's line to a question's element inside the page's view, and the page's scrollbar by the line between them while a question shows whole in its margin <!-- 20261114031210-L109.md -->

## 0.41.0
<!-- at 012e096a -->

- feat: Gives a decision in the side panel a back arrow to its chat's decisions, however it opened, from its card, Needs you or the list. <!-- 20261113112457-A79.md -->
- feat: Takes the side panel up one level on Escape, as its back arrows do, from a question or a focused thread in a page's margin to its cards, from the cards to the page, from a page or a web page to the chat's pages and from a decision to the chat's decisions, and closes it at a list. <!-- 20261113112457-A79.md -->
- feat: Gives each press of Escape to one thing alone, the last opened of a menu, the chat's state, a page's sheet on the phone and the side panel, after what has the focus, such as a field you are typing an address in or the agent's screen. <!-- 20261113112457-A79.md -->
- feat: Closes a note you are writing on a page on Escape only while you write in it; once you click away or something covers it, Escape goes up a level and the note keeps its words. <!-- 20261113112457-A79.md -->
- feat: Takes the phone's Back up the same levels, from a thread in a page's sheet to its list, from a page to the chat's pages and from a decision to the chat's decisions, with the chat put under one that Needs you or a call opens, over a page too. <!-- 20261113112457-A79.md -->
- feat: Says where a back arrow goes in its tip: Back to the threads, Back to the page, Back to Pages, Back to Decisions. <!-- 20261113112457-A79.md -->

## 0.40.4
<!-- at 2b5d8870 -->

- fix: Scroll a site under the touchpad with one pan in its page at a time, each gesture keeping the scroller it started on, as Edge does <!-- 20261114020250-L106.md -->

## 0.40.3
<!-- at fb04205a -->

- fix: Draws the line between a page and its margin in every state, a question open whole and the margin's head included <!-- 20261113233250-L102.md -->

## 0.40.2
<!-- at a37061c1 -->

- fix: Shows a message that wakes a paused agent once, its waiting line folding away as the agent takes it <!-- 20261113115715-A73.md -->

## 0.40.1
<!-- at d0cd7393 -->

- fix: Shows Windows' CPU as busy time, as Process Explorer does, in place of Task Manager's utility <!-- 20261114000338-L107.md -->

## 0.40.0
<!-- at 760a305e -->

- feat: Brings Projects to the phone: the open project's views and chats on Home, every project at its foot, and each view as a screen <!-- 20261113224052-A83.md -->

## 0.39.0
<!-- at 4e169bbd -->

- feat: Lists the chats whose agent works at the top of the rail, and moves a chat up once when you send it a message <!-- 20261113213057-L101.md -->

## 0.38.0
<!-- at e5fac950 -->

- feat: Shows the model and effort a new chat's agent runs on by default, on its third chip and its card, when no role names them. <!-- 20261113211305-A87.md -->

## 0.37.1
<!-- at 913d7ffe -->

- fix: Presses Enter again for a message whose image Claude was still pasting, and shows one that went in joined to a mail as yours, then the mail <!-- 20261113182320-L103.md -->

## 0.37.0
<!-- at 2d7556a2 -->

- feat: Draws every text an agent or you wrote as its message does: bold, italic, code and links as words in the chat list, info lines, what an agent does, the state, Needs you, notes, questions, options and calls, a text shown on one line flattened to its first, and never a raw mark. <!-- 20261113200816-A69.md -->

## 0.36.1
<!-- at 28ba93c0 -->

- fix: Scrolls a chat's thread up while it has older history, even when what's drawn fits the window, and reads the page before <!-- 20261113190849-L104.md -->

## 0.36.0
<!-- at c29754f8 -->

- feat: Passes your answer on to the next decision on you where you opened it, a Not blocking one included: a page's next question on the page, the chat's in the chat and the project's in its Decisions view, never another chat's, staying after the last. <!-- 20261113170259-A80.md -->

## 0.35.1
<!-- at fd4a5284 -->

- fix: Shows a chat opened in a long turn from where the turn began, and says why while its history is on its way <!-- 20261113142918-L100.md -->

## 0.35.0
<!-- at 95a9cc0a -->

- feat: Lets you pick what a chat's agent runs on: at its idle moment the server compacts its session, then types the agent's own /model and /effort into it, and every later resume keeps what the session runs. <!-- 20261113121905-S85.md -->
- feat: Names what a chat's agent runs on as you rest on its avatar in the chat's header, its role, agent, model and effort, and opens its card on a click, or a tap on the phone's app bar, where a model or an effort picks what it runs on from its next turn. <!-- 20261113134559-A71.md -->
- feat: Rings a chat's avatar while a pick waits for its turn's end or its resume, its tip saying what comes and what runs until then, and says in the chat where the pick took, as Opus · high from here. <!-- 20261113134559-A71.md -->
- feat: Gives a new chat a third chip with what it will run on, its role's model and effort, which opens the same card with Runs on, Claude or Codex, above its rows. <!-- 20261113134559-A71.md -->
- feat: Names each member's model and effort in the team's strip, in place of Claude or Codex. <!-- 20261113134559-A71.md -->

## 0.34.1
<!-- at c513f823 -->

- fix: Names each note's images in its line by their place among the message's, so an agent given several notes with images at once tells which image each one means. <!-- 20261113112942-S97.md -->

## 0.34.0
<!-- at 5124f3e7 -->

- feat: Shows a note, a write in a page's thread or a decision's note dimmed under Queued until its agent has it, and till its agent is back while it is paused <!-- 20261113093450-L96.md -->

## 0.33.0
<!-- at a36123e6 -->

- feat: Holds a page's questions among its threads in one margin beside it, docked and given the window, under a head that says how many there are, Threads opening it and putting it away; those whose element doesn't show where the page is wait at its top, in half of it at the most, where the wheel scrolls them, and resolved threads at its foot. <!-- 20261113074936-A78.md -->
- feat: Folds every card in a page's margin to its line but the one you focus, and unfolds one over the others as the pointer rests on it, a thread to its last reply and a question to its options or what you answered. <!-- 20261113074936-A78.md -->
- feat: Opens a page's question whole in its margin, under a head that goes back to the threads and steps to the page's question before or after; on the phone, in the page's sheet, from any door. <!-- 20261113074936-A78.md -->
- feat: Counts on a page's Threads only what waits on you, in the accent. <!-- 20261113074936-A78.md -->
- feat: Turns a page's margin to its threads with a new note's field ready on a Ctrl+click on the page, whatever the margin showed. <!-- 20261113074936-A78.md -->
- feat: Keeps the images of your notes and answers on decisions and pages with their chat's, and gives them to the agent as a message's are, each image's path on its own line after the note's. <!-- 20261113102841-S84.md -->

## 0.32.2
<!-- at 49ea697a -->

- fix: Shows on a chat's row the line its agent wrote as the server began following it, such as a running agent's line just before a bring-in took it, instead of waiting for the next one. <!-- 20261113090214-S96.md -->

## 0.32.1
<!-- at 53a66ada -->

- fix: Lets a page's threads take their margin from the page, never the chat, with lines to drag beside it, the wheel over the margin scrolling the page, and one scrollbar at its end <!-- 20261113072452-L95.md -->
- fix: Folds a decision's pill to its dot, its words in its tip, where its head is too narrow for them <!-- 20261113072452-L95.md -->

## 0.32.0
<!-- at 7acfa870 -->

- feat: Counts each time you open where things stand, with the items you read and the context a question to the agent would have had it read again, and adds `ruddr savings` to read them back by day and by chat. <!-- 20261113075224-S87.md -->

## 0.31.0
<!-- at a1f4fbba -->

- feat: Lists a chat's pages and decisions, and a project's decisions, in three groups, Waiting on you, Answered and Settled, a page standing for its questions and its threads. <!-- 20261113031347-A77.md -->
- feat: Says on a page's row in Pages what stands it there: its questions, notes to send and threads waiting on you, or what waits on its agent. <!-- 20261113031347-A77.md -->
- feat: Counts under a chat's Pages a page whose thread has its agent's reply as the last word. <!-- 20261113031347-A77.md -->
- feat: Folds a project's other pages under one row at the foot of a chat's Pages, and every topic of Settled until you open it. <!-- 20261113031347-A77.md -->
- fix: Closes What's new after a Reopen while a page's threads take the window, and keeps it moving and up to date there. <!-- 20261113043550-L98.md -->
- fix: Levels the side panel's head with the chat's header, and the page's or decision's bar under it with the chat's state <!-- 20261113053012-L99.md -->
- feat: Writes a reply on a page's note, a new note, a decision's note or answer and a question on a block of the state in the chat's own box, Enter sending on the desktop and Shift+Enter starting a new line as in a chat. <!-- 20261113053421-A70.md -->
- feat: Keeps what you wrote in a page's reply, a new note and a question on the state while the app runs, through Escape and a click elsewhere, until you send it. <!-- 20261113053421-A70.md -->
- feat: Grows each message box a line at a time as you write, up to ten lines in a chat and six in a thread, then scrolls inside it, the line you write whole at its foot. <!-- 20261113053421-A70.md -->
- fix: Lets a page's sheet of threads on the phone be swiped down or closed with a tap on the page above it, as the other sheets are <!-- 20261113061038-L97.md -->
- fix: Loads a chat's messages within a second while the server starts or an agent resumes, however long its transcript. <!-- 20261113072748-S91.md -->

## 0.30.0
<!-- at 62d7416f -->

- feat: Shows the working line's words without an icon, its timer in the size of a message's time and closer to its Stop. <!-- 20261113032033-L94.md -->
- feat: Draws Send as an arrow up again, in every box. <!-- 20261113032033-L94.md -->
- feat: Leaves more room between the last message and the box, in a chat and in a decision's thread. <!-- 20261113032033-L94.md -->

## 0.29.0
<!-- at 22d2f1f7 -->

- feat: Adds a switch to a page's bar for how your notes reach its agent, together or at once, kept per page, and Send notes, counting what waits, while they go together. <!-- 20261113013317-A68.md -->
- feat: Shows a note that waits to be sent dimmed in its thread, saying so, with Delete, on the page and on its questions. <!-- 20261113013317-A68.md -->
- feat: Says on a page's card in the chat and its row in Pages how many of your notes wait to be sent, and counts the page under the chat's Pages. <!-- 20261113013317-A68.md -->
- feat: Starts a new page with its notes going together, each round reaching its agent in one turn. <!-- 20261113013317-A68.md -->
- feat: Shows Changes on the phone as the one sheet: All changes grows it to the screen's top, and What's new in Home's ⋮ opens it on the latest changes. <!-- 20261113022417-L93.md -->

## 0.28.0
<!-- at 1a39cc62 -->

- feat: Adds Pages and Decisions to a chat's header, each counting what waits on you there and opening its list in the side panel, back where you were when you come from the other. <!-- 20261113001042-A76.md -->
- feat: Names what the side panel holds in its head, Pages or Decisions, in place of its tabs, and opens a page by its address under Pages. <!-- 20261113001042-A76.md -->
- feat: Puts Pages and Decisions in a chat's app bar on the phone, each list on a screen of its own, in place of the bar's menu. <!-- 20261113001042-A76.md -->

## 0.27.0
<!-- at 835253c0 -->

- feat: Takes you back from a decision's code and topic to its card in the chat, ringed, and from a page's title to the message that brought it <!-- 20261112235629-A81.md -->
- feat: Opens a decision's history from its version, and its commits from Built in once it is built <!-- 20261112235629-A81.md -->

## 0.26.0
<!-- at 3aa27f62 -->

- fix: Fixes What's new and Changes showing a change twice, in place of another that came with it. <!-- 20261112230643-A74.md -->
- fix: Lists every change of a server unit in Changes, where only its last showed. <!-- 20261112230643-A74.md -->
- feat: Widens What's new and Changes, and the list of what a golden Reopen brings, so fewer changes wrap. <!-- 20261112230643-A74.md -->
- fix: Reads a chat's past messages again until the server answers, as while it starts, instead of showing only what comes after. <!-- 20261112231328-L90.md -->

## 0.25.0
<!-- at d6174c48 -->

- feat: Lists what the server runs in What's new and Changes, marked server, once it runs it. <!-- 20261112222858-L86b.md -->

## 0.24.0
<!-- at 76be0956 -->

- feat: Opens What's new once after a Reopen or a phone update, with what the new build brings. <!-- 20261112211357-L86.md -->
- feat: Lists every build this device ran and what it brought in Changes, behind the app's name or What's new in Home's ⋮ on the phone. <!-- 20261112211357-L86.md -->
- feat: Lists what a golden Reopen brings as the pointer rests on it. <!-- 20261112211357-L86.md -->

## 0.23.0
<!-- at 5bd0cca1 -->

- feat: Orders the chat list by when a chat last had something for you, so a working agent's lines move no row. <!-- 20261112200638-L81.md -->

## 0.22.0
<!-- at 6577a906 -->

- feat: Says a check's own word, Approve or Done, wherever its answer shows. <!-- 20261112191055-L75.md -->
- fix: Reads a message another session sends mid-turn as that session's, not yours. <!-- 20261112192552-S88.md -->
- feat: Lets a page stand for its questions as one row, in Needs you, the card and the Decisions view. <!-- 20261112194045-A67c.md -->

## 0.21.0
<!-- at 1116f7a6 -->

- feat: Draws a chat's name bold in the list while its row carries its dot. <!-- 20261112183318-L82.md -->

## 0.20.0
<!-- at 38ad4aad -->

- feat: Lets an agent take back a page or a question it opened by mistake, with `ruddr page drop` and `ruddr decision withdraw`. <!-- 20261112174303-S83.md -->
- feat: Lets a check name its one answer, such as Approve where Done would mislead, with `--answer`. <!-- 20261112175104-S86.md -->
- feat: Keeps one chat list across Chats and Projects, so its chats move to their place. <!-- 20261112180501-L80.md -->

## 0.19.1
<!-- at 79519c37 -->

- fix: Breaks inline code as the words around it, so a long span never runs over the next line. <!-- 20261112152417-L79.md -->

## 0.19.0
<!-- at 8339c78c -->

- feat: Puts an entry's age after its words in the Needs you card, so Open page ends every row. <!-- 20261112140608-L77.md -->

## 0.18.2
<!-- at 15149ed4 -->

- fix: Quits without crashing after a page was open. <!-- 20261112125722-L76.md -->

## 0.18.1
<!-- at dc5bf186 -->

- fix: Cuts a state's long name short on the line a page's question's thread starts with. <!-- 20261112114950-L73.md -->
- fix: Keeps the window active when a page takes a click. <!-- 20261112121822-L74.md -->

## 0.18.0
<!-- at 4cafa342 -->

- fix: Lays an expanded decision out at its resting width as its panel opens. <!-- 20261112102705-L71.md -->
- feat: Holds Needs you as one row per chat, with its questions on hover. <!-- 20261112110450-A67b.md -->
- feat: Dots a chat only for news that needs you. <!-- 20261112110450-A67b.md -->

## 0.17.0
<!-- at cb0525c1 -->

- feat: Numbers pasted images where they stand in your words. <!-- 20261112071005-A66.md -->
- fix: Shows a message sent mid-turn once. <!-- 20261112071005-A66.md -->
- fix: Puts a bubble's pictures side by side when they fit. <!-- 20261112071005-A66.md -->
- feat: Shows whom a decision waits on, you or its agent. <!-- 20261112085341-A67a.md -->
- feat: Locks your answer to a decision until its agent replies. <!-- 20261112085341-A67a.md -->
- feat: Passes on to the next decision waiting on you once you answer. <!-- 20261112085341-A67a.md -->

## 0.16.0
<!-- at 16c3452c -->

- feat: Drops a state item's steps and its place: a feature or a fix is its title, its members and what it waits on. <!-- 20261112034948-S77.md -->
- feat: Keeps a page's thread on its newest message when you're at its foot, as the chat does. <!-- 20261112040942-L69.md -->
- feat: Shows a chat's context as its count alone when its model has no window set. <!-- 20261112043027-L70.md -->
- feat: Keeps what's done under Done until Clear all. <!-- 20261112051131-L63.md -->
- fix: Keeps a dropped fact or flag out of the panel. <!-- 20261112051131-L63.md -->
- fix: Draws a chat's past messages from where each page says its turns stand, reading only the pages the view needs. <!-- 20261112053131-A64.md -->
- feat: Holds a page's notes until Send notes when its page is set to Together, and delivers them as one. <!-- 20261112053730-S81.md -->

## 0.15.0
<!-- at 03f13bb1 -->

- feat: Puts Pause right after the agent's name, apart from Pages, the team and the panel's buttons. <!-- 20261112033208-L68.md -->

## 0.14.1
<!-- at 6d7a26c1 -->

- fix: Draws a page's web view on whole pixels, so it stays sharp beside its threads. <!-- 20261112030139-L65.md -->

## 0.14.0
<!-- at d081a2d7 -->

- feat: Writes a chat's state as items: features, fixes, up next, facts and flags. <!-- 20261112012427-S75a.md -->
- fix: Takes a web page's Back, and a page in a project's view, back to the chat's pages. <!-- 20261112014806-L62.md -->

## 0.13.2
<!-- at ddbcad21 -->

- fix: Gives every page in a chat's panel its way back to the chat's pages. <!-- 20261112011551-L60.md -->

## 0.13.1
<!-- at abb3efe9 -->

- fix: Shows what the stream brings as a chat opens in place at once, without the glide. <!-- 20261111232659-A63.md -->

## 0.13.0
<!-- at 5f965921 -->

- feat: Opens Claude's own question as a decision in Needs you, showing its dialog only when that fails. <!-- 20261111213421-S66.md -->

## 0.12.1
<!-- at c0202a8e -->

- fix: Brings a session in only once its agent has loaded it, and never one another process holds. <!-- 20261111203149-S70.md -->

## 0.12.0
<!-- at 78971e8e -->

- feat: Lets you paste or pick images into a message, shows them in its bubble, and brings them back with Up. <!-- 20261111202455-A59.md -->

## 0.11.0
<!-- at fbd79e97 -->

- fix: Keeps a docked page's threads in the margin beside it, widening the panel, and the sheet on the phone alone. <!-- 20261111180802-L57.md -->
- feat: Carries a message's images to its agent as files, and shows them in the chat. <!-- 20261111185907-S72.md -->
- feat: Opens a page on the phone full screen, its threads in a sheet. <!-- 20261111190917-L56.md -->
- feat: Gives each chat its own side panel, found again as you left it. <!-- 20261111194330-A60.md -->

## 0.10.0
<!-- at 2b3ea939 -->

- feat: Shows the answer of a job left running in your turn on the page. <!-- 20261111163957-A58.md -->
- feat: Brings a page's threads up in a sheet when it is docked, keeping the page in sight. <!-- 20261111165019-L55.md -->
- fix: Leaves the page where it was when you send a note. <!-- 20261111165019-L55.md -->
- feat: Teaches the quiet skill to change a chat's state only where it changed, in one response. <!-- 20261111174234-S73.md -->

## 0.9.0
<!-- at 7baddb5c -->

- feat: Shows WSL's disk in the Machine panel, its share of C: and its use inside. <!-- 20261111160142-A55.md -->

## 0.8.0
<!-- at bfcbf5e2 -->

- feat: Starts a note on a page's element with Ctrl+click. <!-- 20261111153955-L54.md -->
- feat: Draws a page's hover outline lighter. <!-- 20261111153955-L54.md -->
- fix: Never outlines a change inside another. <!-- 20261111153955-L54.md -->
- feat: Refuses the calls that speak for the owner to an agent's process. <!-- 20261111154845-S71.md -->

## 0.7.0
<!-- at e68331ab -->

- feat: Keeps the element you clicked with a note on a page's question, and shows it in the question's thread. <!-- 20261111152512-A53.md -->
- feat: Names a finished job's call on its notice to the agent. <!-- 20261111152830-S69.md -->
- feat: Lets a job an agent left running in your turn answer you. <!-- 20261111152830-S69.md -->

## 0.6.0
<!-- at ca14783b -->

- perf: Steps working avatars 20 times a second, and holds them still while the window isn't focused. <!-- 20261111145158-L53.md -->
- feat: Lets an agent reach any chat by its number, as itself, with `ruddr agent send chat:<n>`. <!-- 20261111145959-S68.md -->

## 0.5.0
<!-- at bd4978a2 -->

- feat: Reads a brought-in session's history as yours. <!-- 20261111143359-A57.md -->
- feat: Shows a message a run opens as Markdown. <!-- 20261111143359-A57.md -->
- feat: Draws hc's paths as files. <!-- 20261111143359-A57.md -->
- fix: Leaves out the lines of keys pressed on an agent's screen. <!-- 20261111143359-A57.md -->
- feat: Lets a coordinator detach a member into a chat of its own, with `ruddr agent detach`. <!-- 20261111143959-S67.md -->
- fix: Takes members only from the coordinator's own project. <!-- 20261111143959-S67.md -->

## 0.4.0
<!-- at 428ba26a -->

- feat: Shows the working line alone, in the run's style, with its time at the right and a stop before it. <!-- 20261111130706-A56.md -->
- feat: Opens any page by its address in the side panel, an artifact's line and a message's links among them. <!-- 20261111132715-L52.md -->

## 0.3.0
<!-- at 7920c332 -->

- feat: Moves a page's note outline only once the pointer rests, gliding to the next element. <!-- 20261111042256-A51.md -->
- feat: Shows a page's notes as threads beside it, each card level with its element. <!-- 20261111113816-L47.md -->
- feat: Reopens to the view as it stood, a page at its state and scroll. <!-- 20261111115949-A54.md -->
- feat: Marks a page's thread while it holds a reply you haven't read. <!-- 20261111121550-L51.md -->

## 0.2.0
<!-- at 3b9ae805 -->

- feat: Opens a chat's pages from its header, listed in the side panel. <!-- 20261111030630-L48.md -->
- feat: Draws the Reopen button in gold. <!-- 20261111032349-L49.md -->
- feat: Draws the team button without a ground. <!-- 20261111032349-L49.md -->
- fix: Draws an avatar's rise smoothly on Windows. <!-- 20261111035846-A50.md -->
- feat: Keeps a settled decision as a card, shrunk to its question and Settled. <!-- 20261111040342-L50.md -->

## 0.1.0
<!-- at b564aa78 -->

The first install of Ruddr.
