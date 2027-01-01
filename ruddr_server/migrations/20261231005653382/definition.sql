BEGIN;

--
-- Class AgentLog as table agent_log
--
CREATE TABLE "agent_log" (
    "id" INTEGER PRIMARY KEY,
    "chatId" INTEGER NOT NULL,
    "move" TEXT NOT NULL,
    "who" TEXT NOT NULL,
    "why" TEXT NOT NULL,
    "at" INTEGER NOT NULL,
    "fromState" TEXT,
    "toState" TEXT NOT NULL,
    CONSTRAINT "agent_log_fk_0" FOREIGN KEY ("chatId") REFERENCES "chat" ("id") ON DELETE CASCADE ON UPDATE NO ACTION
) STRICT;

-- Indexes
CREATE INDEX "agent_log_chat_idx" ON "agent_log" ("chatId");


--
-- Class ApprovalLine as table approval_line
--
CREATE TABLE "approval_line" (
    "id" INTEGER PRIMARY KEY,
    "chatId" INTEGER NOT NULL,
    "approvalId" TEXT NOT NULL,
    "askId" TEXT,
    "agentId" TEXT NOT NULL,
    "kind" TEXT NOT NULL,
    "tool" TEXT NOT NULL,
    "summary" TEXT NOT NULL,
    "requestedAt" INTEGER NOT NULL,
    "at" INTEGER NOT NULL,
    "end" TEXT,
    "wentAt" INTEGER,
    CONSTRAINT "approval_line_fk_0" FOREIGN KEY ("chatId") REFERENCES "chat" ("id") ON DELETE CASCADE ON UPDATE NO ACTION
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "approval_line_idx" ON "approval_line" ("chatId", "approvalId");


--
-- Class BoxDraft as table box_draft
--
CREATE TABLE "box_draft" (
    "id" INTEGER PRIMARY KEY,
    "kind" TEXT NOT NULL,
    "placeId" INTEGER NOT NULL,
    "key" TEXT NOT NULL,
    "chatId" INTEGER,
    "text" TEXT NOT NULL,
    "title" TEXT,
    "images" TEXT,
    "chips" TEXT,
    "newChat" TEXT,
    "extra" TEXT,
    "at" INTEGER NOT NULL,
    "version" INTEGER NOT NULL,
    "sentAs" TEXT,
    "leaving" TEXT,
    "write" TEXT
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "box_draft_idx" ON "box_draft" ("kind", "placeId", "key");


--
-- Class Call as table call
--
CREATE TABLE "call" (
    "id" INTEGER PRIMARY KEY,
    "type" TEXT NOT NULL,
    "item" TEXT NOT NULL,
    "chatId" INTEGER NOT NULL,
    "decisionId" INTEGER,
    "approvalId" TEXT,
    "at" INTEGER NOT NULL,
    "pushedTo" TEXT,
    "owed" INTEGER,
    "threadId" INTEGER,
    "sentAs" INTEGER
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "call_item_idx" ON "call" ("type", "item");


--
-- Class CallSince as table call_since
--
CREATE TABLE "call_since" (
    "id" INTEGER PRIMARY KEY,
    "at" INTEGER NOT NULL
) STRICT;


--
-- Class Chat as table chat
--
CREATE TABLE "chat" (
    "id" INTEGER PRIMARY KEY,
    "agentKind" TEXT NOT NULL,
    "cwd" TEXT NOT NULL,
    "createdAt" INTEGER NOT NULL,
    "avatarSeed" TEXT NOT NULL DEFAULT ('chat'),
    "name" TEXT,
    "sessionId" TEXT,
    "role" TEXT,
    "roleBody" TEXT,
    "coordinatorChatId" INTEGER,
    "memberName" TEXT,
    "tokenHash" TEXT,
    "tokenSecret" TEXT,
    "projectId" INTEGER,
    "autoCompact" INTEGER,
    "heldLineId" TEXT,
    "heldDequeues" TEXT,
    "draft" TEXT,
    "draftAt" INTEGER,
    "draftVersion" INTEGER NOT NULL DEFAULT (0),
    "model" TEXT,
    "effort" TEXT,
    "permissionMode" TEXT,
    "launchKept" INTEGER NOT NULL DEFAULT (0),
    "skillsHash" TEXT,
    "seenAt" INTEGER,
    "answeredAt" INTEGER,
    "answersReadTo" INTEGER,
    "newsAt" INTEGER,
    "removedLinks" TEXT,
    "freshFrom" TEXT,
    "deletedAt" INTEGER,
    "staged" TEXT,
    "leftOutHash" TEXT,
    "agentRecord" TEXT,
    "columnsBefore" TEXT,
    "subscriptionId" INTEGER,
    "pinnedAt" INTEGER,
    "pinnedBy" TEXT,
    "subscriptionPickedAt" INTEGER,
    "wroteAt" INTEGER,
    "followsTab" TEXT,
    "followsKept" INTEGER,
    "freshName" TEXT,
    "sendId" TEXT,
    "draftImages" TEXT,
    "draftChips" TEXT,
    "draftExtra" TEXT,
    "draftWrite" TEXT,
    CONSTRAINT "chat_fk_0" FOREIGN KEY ("projectId") REFERENCES "project" ("id") ON DELETE SET NULL ON UPDATE NO ACTION
) STRICT;


--
-- Class ChatFresh as table chat_fresh
--
CREATE TABLE "chat_fresh" (
    "id" INTEGER PRIMARY KEY,
    "chatId" INTEGER NOT NULL,
    "at" INTEGER NOT NULL,
    "fromSession" TEXT,
    "toldAt" INTEGER,
    CONSTRAINT "chat_fresh_fk_0" FOREIGN KEY ("chatId") REFERENCES "chat" ("id") ON DELETE CASCADE ON UPDATE NO ACTION
) STRICT;

-- Indexes
CREATE INDEX "chat_fresh_chat_idx" ON "chat_fresh" ("chatId");


--
-- Class ChatHandover as table chat_handover
--
CREATE TABLE "chat_handover" (
    "id" INTEGER PRIMARY KEY,
    "chatId" INTEGER NOT NULL,
    "at" INTEGER NOT NULL,
    "inAt" INTEGER,
    "from" TEXT NOT NULL,
    "to" TEXT NOT NULL,
    "model" TEXT NOT NULL,
    "effort" TEXT NOT NULL,
    "by" TEXT,
    "fromSession" TEXT,
    "fromModel" TEXT,
    "fromEffort" TEXT,
    "fromPermissionMode" TEXT,
    "fromSubscriptionId" INTEGER,
    "fromLaunchKept" INTEGER NOT NULL DEFAULT (0),
    "fromRole" TEXT,
    "fromRoleBody" TEXT,
    "fromPinnedAt" INTEGER,
    "fromPinnedBy" TEXT,
    "fromSubscriptionPickedAt" INTEGER,
    "fromFreshFrom" TEXT,
    "fromSkillsHash" TEXT,
    "fromLeftOutHash" TEXT,
    "saidTo" INTEGER,
    "failure" TEXT,
    "refused" INTEGER NOT NULL DEFAULT (0),
    "toldAt" INTEGER,
    "notedAt" INTEGER,
    "ended" TEXT,
    "endedAt" INTEGER,
    CONSTRAINT "chat_handover_fk_0" FOREIGN KEY ("chatId") REFERENCES "chat" ("id") ON DELETE CASCADE ON UPDATE NO ACTION
) STRICT;

-- Indexes
CREATE INDEX "chat_handover_chat_idx" ON "chat_handover" ("chatId");


--
-- Class ChatLostConnection as table chat_lost_connection
--
CREATE TABLE "chat_lost_connection" (
    "id" INTEGER PRIMARY KEY,
    "chatId" INTEGER NOT NULL,
    "cause" TEXT NOT NULL,
    "since" INTEGER NOT NULL,
    "tries" INTEGER NOT NULL,
    "words" TEXT,
    "wordsAt" INTEGER,
    "lastTryAt" INTEGER,
    "backAt" INTEGER,
    "backOn" INTEGER,
    "endedAt" INTEGER,
    "endedFor" TEXT,
    CONSTRAINT "chat_lost_connection_fk_0" FOREIGN KEY ("chatId") REFERENCES "chat" ("id") ON DELETE CASCADE ON UPDATE NO ACTION
) STRICT;

-- Indexes
CREATE INDEX "chat_lost_connection_chat_idx" ON "chat_lost_connection" ("chatId");


--
-- Class ChatOnKept as table chat_on_kept
--
CREATE TABLE "chat_on_kept" (
    "id" INTEGER PRIMARY KEY,
    "chatId" INTEGER NOT NULL,
    "told" TEXT NOT NULL,
    "off" TEXT NOT NULL,
    "ended" TEXT NOT NULL,
    "opened" TEXT NOT NULL,
    CONSTRAINT "chat_on_kept_fk_0" FOREIGN KEY ("chatId") REFERENCES "chat" ("id") ON DELETE CASCADE ON UPDATE NO ACTION
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "chat_on_kept_chat_idx" ON "chat_on_kept" ("chatId");


--
-- Class ChatPause as table chat_pause
--
CREATE TABLE "chat_pause" (
    "id" INTEGER PRIMARY KEY,
    "chatId" INTEGER NOT NULL,
    "pausedAt" INTEGER NOT NULL,
    "resumedAt" INTEGER,
    "reason" TEXT,
    CONSTRAINT "chat_pause_fk_0" FOREIGN KEY ("chatId") REFERENCES "chat" ("id") ON DELETE CASCADE ON UPDATE NO ACTION
) STRICT;

-- Indexes
CREATE INDEX "chat_pause_chat_idx" ON "chat_pause" ("chatId");


--
-- Class ChatPick as table chat_pick
--
CREATE TABLE "chat_pick" (
    "id" INTEGER PRIMARY KEY,
    "chatId" INTEGER NOT NULL,
    "at" INTEGER NOT NULL,
    "model" TEXT NOT NULL,
    "effort" TEXT NOT NULL,
    CONSTRAINT "chat_pick_fk_0" FOREIGN KEY ("chatId") REFERENCES "chat" ("id") ON DELETE CASCADE ON UPDATE NO ACTION
) STRICT;

-- Indexes
CREATE INDEX "chat_pick_chat_idx" ON "chat_pick" ("chatId");


--
-- Class ChatRowRead as table chat_row_read
--
CREATE TABLE "chat_row_read" (
    "id" INTEGER PRIMARY KEY,
    "chatId" INTEGER NOT NULL,
    "readFrom" TEXT NOT NULL,
    "latestMessage" TEXT,
    "latestMessageAt" INTEGER,
    "latestWords" TEXT,
    "latestLineAt" INTEGER,
    "title" TEXT,
    "contextTokens" INTEGER,
    "contextAt" INTEGER,
    "contextModel" TEXT,
    "contextWindow" INTEGER,
    "lastTurnEndedAt" INTEGER,
    "lineAt" INTEGER,
    "lastTurnEndedIn" TEXT,
    "lastTurnFailedIn" TEXT,
    "lineIn" TEXT,
    "lastTurnFailedAt" INTEGER,
    "atRest" INTEGER,
    "restOf" TEXT,
    "running" TEXT,
    "sessionSince" INTEGER,
    "sinceOf" TEXT,
    "hasArtifacts" INTEGER,
    "at" INTEGER NOT NULL,
    CONSTRAINT "chat_row_read_fk_0" FOREIGN KEY ("chatId") REFERENCES "chat" ("id") ON DELETE CASCADE ON UPDATE NO ACTION
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "chat_row_read_chat_idx" ON "chat_row_read" ("chatId");


--
-- Class ChatStop as table chat_stop
--
CREATE TABLE "chat_stop" (
    "id" INTEGER PRIMARY KEY,
    "chatId" INTEGER NOT NULL,
    "kind" TEXT,
    "cause" TEXT,
    "model" TEXT,
    "agentKind" TEXT NOT NULL,
    "startLimitSeconds" INTEGER,
    "at" INTEGER NOT NULL,
    "wentAt" INTEGER,
    CONSTRAINT "chat_stop_fk_0" FOREIGN KEY ("chatId") REFERENCES "chat" ("id") ON DELETE CASCADE ON UPDATE NO ACTION
) STRICT;

-- Indexes
CREATE INDEX "chat_stop_chat_idx" ON "chat_stop" ("chatId");


--
-- Class ChatSwitch as table chat_switch
--
CREATE TABLE "chat_switch" (
    "id" INTEGER PRIMARY KEY,
    "chatId" INTEGER NOT NULL,
    "at" INTEGER NOT NULL,
    "ranOut" INTEGER NOT NULL,
    "subscription" TEXT NOT NULL,
    "line" TEXT,
    "window" TEXT,
    "resetsAt" INTEGER,
    "model" TEXT,
    "effort" TEXT,
    "answer" TEXT,
    "pinned" INTEGER,
    "picked" INTEGER,
    "removed" INTEGER,
    "refused" INTEGER,
    "goesOnWith" TEXT,
    "by" TEXT,
    "waitsFor" TEXT,
    "goesOnAt" INTEGER,
    "threadId" INTEGER,
    "limitId" INTEGER,
    "answersYou" INTEGER,
    CONSTRAINT "chat_switch_fk_0" FOREIGN KEY ("chatId") REFERENCES "chat" ("id") ON DELETE CASCADE ON UPDATE NO ACTION
) STRICT;

-- Indexes
CREATE INDEX "chat_switch_chat_idx" ON "chat_switch" ("chatId");


--
-- Class ChatThread as table chat_thread
--
CREATE TABLE "chat_thread" (
    "id" INTEGER PRIMARY KEY,
    "chatId" INTEGER NOT NULL,
    "number" INTEGER NOT NULL,
    "topic" TEXT NOT NULL,
    "fromItem" TEXT,
    "fromAt" INTEGER,
    "byAgent" INTEGER NOT NULL,
    "openedAt" INTEGER NOT NULL,
    "replies" INTEGER NOT NULL DEFAULT (0),
    "lastAt" INTEGER,
    "lastByAgent" INTEGER NOT NULL DEFAULT (0),
    "yoursIn" INTEGER NOT NULL DEFAULT (0),
    "agentAt" INTEGER,
    "readAt" INTEGER,
    "resolvedAt" INTEGER,
    "resolvedByAgent" INTEGER,
    "lastIn" TEXT,
    "agentIn" TEXT,
    "resolvedIn" TEXT,
    "folder" TEXT,
    "path" TEXT,
    "firstLine" INTEGER,
    "lastLine" INTEGER,
    "sendId" TEXT,
    "resolveSendId" TEXT
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "chat_thread_number_idx" ON "chat_thread" ("chatId", "number");


--
-- Class ChatTranscript as table chat_transcript
--
CREATE TABLE "chat_transcript" (
    "id" INTEGER PRIMARY KEY,
    "chatId" INTEGER NOT NULL,
    "sessionId" TEXT NOT NULL,
    "path" TEXT NOT NULL,
    "source" TEXT NOT NULL,
    "at" INTEGER NOT NULL,
    "agent" TEXT,
    "parts" TEXT,
    CONSTRAINT "chat_transcript_fk_0" FOREIGN KEY ("chatId") REFERENCES "chat" ("id") ON DELETE CASCADE ON UPDATE NO ACTION
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "chat_transcript_session_idx" ON "chat_transcript" ("chatId", "sessionId");
CREATE INDEX "chat_transcript_at_idx" ON "chat_transcript" ("chatId", "at");
CREATE INDEX "chat_transcript_held_idx" ON "chat_transcript" ("sessionId");


--
-- Class AgentSubscription as table claude_subscription
--
CREATE TABLE "claude_subscription" (
    "id" INTEGER PRIMARY KEY,
    "agentKind" TEXT NOT NULL DEFAULT ('claude'),
    "name" TEXT NOT NULL,
    "token" TEXT NOT NULL,
    "loginFile" TEXT,
    "addedAt" INTEGER NOT NULL,
    "tokenEndsAt" INTEGER,
    "unconfirmedSince" INTEGER,
    "refusedAt" INTEGER,
    "refusedWith" INTEGER,
    "removedAt" INTEGER,
    "windows" TEXT,
    "readAt" INTEGER,
    "accountWindows" TEXT,
    "plan" TEXT,
    "planAskedAt" INTEGER,
    "planQuestionId" INTEGER
) STRICT;


--
-- Class CollaboratorLogin as table collaborator_login
--
CREATE TABLE "collaborator_login" (
    "id" INTEGER PRIMARY KEY,
    "projectId" INTEGER NOT NULL,
    "login" TEXT NOT NULL,
    "standing" TEXT NOT NULL,
    "movedAt" INTEGER NOT NULL
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "collaborator_login_idx" ON "collaborator_login" ("projectId", "login");


--
-- Class Compaction as table compaction
--
CREATE TABLE "compaction" (
    "id" INTEGER PRIMARY KEY,
    "chatId" INTEGER NOT NULL,
    "cause" TEXT NOT NULL,
    "at" INTEGER NOT NULL,
    "unit" TEXT,
    "focus" TEXT,
    "seen" INTEGER,
    "endedAt" INTEGER,
    "rec" INTEGER,
    CONSTRAINT "compaction_fk_0" FOREIGN KEY ("chatId") REFERENCES "chat" ("id") ON DELETE CASCADE ON UPDATE NO ACTION
) STRICT;

-- Indexes
CREATE INDEX "compaction_chat_idx" ON "compaction" ("chatId");


--
-- Class Decision as table decision
--
CREATE TABLE "decision" (
    "id" INTEGER PRIMARY KEY,
    "projectId" INTEGER NOT NULL,
    "topic" TEXT NOT NULL,
    "code" TEXT NOT NULL,
    "chatId" INTEGER NOT NULL,
    "state" TEXT NOT NULL,
    "kind" TEXT NOT NULL,
    "checkAnswer" TEXT,
    "latestVersion" INTEGER NOT NULL,
    "goesOnWith" TEXT,
    "folder" TEXT NOT NULL,
    "watchedUpTo" INTEGER NOT NULL DEFAULT (0),
    "sentUpTo" INTEGER NOT NULL DEFAULT (0),
    "replyUnseen" INTEGER NOT NULL DEFAULT (0),
    "openedAt" INTEGER,
    "openedIn" TEXT,
    "seenVersion" INTEGER NOT NULL DEFAULT (0),
    "pageAt" TEXT,
    "pageOn" TEXT,
    "fromNote" TEXT,
    "byServer" INTEGER
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "decision_code_idx" ON "decision" ("projectId", "topic", "code");


--
-- Class Device as table device
--
CREATE TABLE "device" (
    "id" INTEGER PRIMARY KEY,
    "platform" TEXT NOT NULL,
    "fcmToken" TEXT NOT NULL,
    "registeredAt" INTEGER NOT NULL,
    "pairedDeviceId" INTEGER,
    "noteKey" TEXT
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "device_token_idx" ON "device" ("fcmToken");


--
-- Class DiskOutage as table disk_outage
--
CREATE TABLE "disk_outage" (
    "id" INTEGER PRIMARY KEY,
    "kind" TEXT NOT NULL,
    "since" INTEGER NOT NULL,
    "until" INTEGER,
    "drive" TEXT,
    "chatIds" TEXT NOT NULL,
    "pushedTo" TEXT
) STRICT;


--
-- Class HeldMessage as table held_message
--
CREATE TABLE "held_message" (
    "id" INTEGER PRIMARY KEY,
    "chatId" INTEGER NOT NULL,
    "text" TEXT NOT NULL,
    "chips" TEXT,
    "caller" TEXT,
    "fromChatId" INTEGER,
    "fromName" TEXT,
    "at" INTEGER NOT NULL,
    "seq" INTEGER NOT NULL,
    "state" TEXT NOT NULL DEFAULT ('waiting'),
    "sentAt" INTEGER,
    "sentAfter" TEXT,
    "sentReports" INTEGER,
    "sentMidTurn" TEXT,
    "forChatId" INTEGER,
    "wakes" INTEGER NOT NULL DEFAULT (1),
    "pulledBack" INTEGER NOT NULL DEFAULT (0),
    "sendId" TEXT,
    "notSent" TEXT,
    CONSTRAINT "held_message_fk_0" FOREIGN KEY ("chatId") REFERENCES "chat" ("id") ON DELETE CASCADE ON UPDATE NO ACTION
) STRICT;

-- Indexes
CREATE INDEX "held_message_chat_idx" ON "held_message" ("chatId");


--
-- Class HeldWords as table held_words
--
CREATE TABLE "held_words" (
    "id" INTEGER PRIMARY KEY,
    "chatId" INTEGER NOT NULL,
    "text" TEXT NOT NULL,
    "at" INTEGER NOT NULL,
    CONSTRAINT "held_words_fk_0" FOREIGN KEY ("chatId") REFERENCES "chat" ("id") ON DELETE CASCADE ON UPDATE NO ACTION
) STRICT;

-- Indexes
CREATE INDEX "held_words_chat_idx" ON "held_words" ("chatId");


--
-- Class HouseLine as table house_line
--
CREATE TABLE "house_line" (
    "id" INTEGER PRIMARY KEY,
    "chatId" INTEGER NOT NULL,
    "at" INTEGER NOT NULL,
    "kind" TEXT NOT NULL,
    "toName" TEXT,
    "toChatId" INTEGER,
    "text" TEXT,
    CONSTRAINT "house_line_fk_0" FOREIGN KEY ("chatId") REFERENCES "chat" ("id") ON DELETE CASCADE ON UPDATE NO ACTION
) STRICT;

-- Indexes
CREATE INDEX "house_line_chat_idx" ON "house_line" ("chatId");


--
-- Class IssueChat as table issue_chat
--
CREATE TABLE "issue_chat" (
    "id" INTEGER PRIMARY KEY,
    "projectId" INTEGER NOT NULL,
    "repository" TEXT NOT NULL,
    "number" INTEGER NOT NULL,
    "chatId" INTEGER NOT NULL,
    "started" INTEGER NOT NULL DEFAULT (0),
    "at" INTEGER NOT NULL,
    "givenBefore" INTEGER,
    "firstNote" TEXT,
    "title" TEXT,
    CONSTRAINT "issue_chat_fk_0" FOREIGN KEY ("chatId") REFERENCES "chat" ("id") ON DELETE CASCADE ON UPDATE NO ACTION
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "issue_chat_idx" ON "issue_chat" ("projectId", "repository", "number");


--
-- Class IssueCopy as table issue_copy
--
CREATE TABLE "issue_copy" (
    "id" INTEGER PRIMARY KEY,
    "repository" TEXT NOT NULL,
    "number" INTEGER NOT NULL,
    "title" TEXT NOT NULL,
    "author" TEXT NOT NULL,
    "avatarUrl" TEXT NOT NULL,
    "association" TEXT NOT NULL,
    "labels" TEXT NOT NULL,
    "assignees" TEXT NOT NULL,
    "body" TEXT NOT NULL,
    "openedAt" INTEGER NOT NULL,
    "updatedAt" INTEGER NOT NULL,
    "comments" INTEGER NOT NULL
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "issue_copy_idx" ON "issue_copy" ("repository", "number");


--
-- Class IssueCopyComment as table issue_copy_comment
--
CREATE TABLE "issue_copy_comment" (
    "id" INTEGER PRIMARY KEY,
    "repository" TEXT NOT NULL,
    "number" INTEGER NOT NULL,
    "commentId" INTEGER NOT NULL,
    "author" TEXT NOT NULL,
    "avatarUrl" TEXT NOT NULL,
    "association" TEXT NOT NULL,
    "body" TEXT NOT NULL,
    "at" INTEGER NOT NULL,
    "updatedAt" INTEGER NOT NULL
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "issue_copy_comment_idx" ON "issue_copy_comment" ("repository", "commentId");
CREATE INDEX "issue_copy_comment_issue_idx" ON "issue_copy_comment" ("repository", "number");


--
-- Class IssueCopyRead as table issue_copy_read
--
CREATE TABLE "issue_copy_read" (
    "id" INTEGER PRIMARY KEY,
    "repository" TEXT NOT NULL,
    "readAt" INTEGER,
    "pullsReadAt" INTEGER,
    "pullsSince" TEXT,
    "since" TEXT,
    "login" TEXT,
    "yours" INTEGER,
    "collaborators" INTEGER,
    "community" INTEGER
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "issue_copy_read_idx" ON "issue_copy_read" ("repository");


--
-- Class IssueNotePlace as table issue_note_place
--
CREATE TABLE "issue_note_place" (
    "id" INTEGER PRIMARY KEY,
    "pageId" INTEGER NOT NULL,
    "note" TEXT NOT NULL,
    "movedTo" INTEGER,
    "goneAt" INTEGER,
    CONSTRAINT "issue_note_place_fk_0" FOREIGN KEY ("pageId") REFERENCES "page" ("id") ON DELETE CASCADE ON UPDATE NO ACTION
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "issue_note_place_idx" ON "issue_note_place" ("pageId", "note");


--
-- Class IssueReplyDraft as table issue_reply_draft
--
CREATE TABLE "issue_reply_draft" (
    "id" INTEGER PRIMARY KEY,
    "projectId" INTEGER NOT NULL,
    "repository" TEXT,
    "number" INTEGER NOT NULL,
    "words" TEXT NOT NULL,
    "writtenAt" INTEGER NOT NULL,
    "byChatId" INTEGER,
    "draftVersion" INTEGER,
    "agentWords" TEXT,
    "agentWroteAt" INTEGER,
    "agentChatId" INTEGER
) STRICT;

-- Indexes
CREATE INDEX "issue_reply_draft_idx" ON "issue_reply_draft" ("projectId", "repository", "number");


--
-- Class IssueYours as table issue_yours
--
CREATE TABLE "issue_yours" (
    "id" INTEGER PRIMARY KEY,
    "projectId" INTEGER NOT NULL,
    "repository" TEXT NOT NULL,
    "number" INTEGER NOT NULL,
    "seenUpTo" INTEGER,
    "seenAt" INTEGER,
    "draft" TEXT,
    "draftAt" INTEGER,
    "draftVersion" INTEGER NOT NULL DEFAULT (0),
    "draftNote" INTEGER NOT NULL DEFAULT (0),
    "title" TEXT,
    "author" TEXT,
    "avatarUrl" TEXT,
    "closed" INTEGER,
    "draftImages" TEXT,
    "draftChips" TEXT,
    "draftExtra" TEXT,
    "draftWrite" TEXT,
    "undone" TEXT,
    "repliedAt" INTEGER,
    "repliedUrl" TEXT,
    "repliedWords" TEXT,
    "repliedComment" INTEGER
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "issue_yours_idx" ON "issue_yours" ("projectId", "repository", "number");


--
-- Class LandEntryIndex as table land_entry_index
--
CREATE TABLE "land_entry_index" (
    "id" INTEGER PRIMARY KEY,
    "landId" INTEGER NOT NULL,
    "entry" INTEGER,
    "unit" INTEGER,
    "patch" TEXT NOT NULL,
    "commit" TEXT,
    "remade" TEXT
) STRICT;

-- Indexes
CREATE INDEX "land_entry_index_land_idx" ON "land_entry_index" ("landId");
CREATE INDEX "land_entry_index_commit_idx" ON "land_entry_index" ("commit");
CREATE INDEX "land_entry_index_unit_idx" ON "land_entry_index" ("unit", "patch");


--
-- Class MainReading as table main_reading
--
CREATE TABLE "main_reading" (
    "id" INTEGER PRIMARY KEY,
    "agentKind" TEXT NOT NULL DEFAULT ('claude'),
    "windows" TEXT NOT NULL,
    "readAt" INTEGER NOT NULL,
    "accountWindows" TEXT,
    "resetsLeft" INTEGER,
    "firstResetExpiresAt" INTEGER,
    "resetsReadAt" INTEGER
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "main_reading_agent_idx" ON "main_reading" ("agentKind");


--
-- Class MemberAsk as table member_ask
--
CREATE TABLE "member_ask" (
    "id" INTEGER PRIMARY KEY,
    "chatId" INTEGER NOT NULL,
    "coordinatorChatId" INTEGER NOT NULL,
    "type" TEXT NOT NULL,
    "item" TEXT NOT NULL,
    "approvalId" TEXT,
    "what" TEXT NOT NULL,
    "at" INTEGER NOT NULL,
    "toldAt" INTEGER,
    "forward" TEXT,
    "forwardedAt" INTEGER,
    CONSTRAINT "member_ask_fk_0" FOREIGN KEY ("chatId") REFERENCES "chat" ("id") ON DELETE CASCADE ON UPDATE NO ACTION
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "member_ask_item_idx" ON "member_ask" ("type", "item");


--
-- Class MetGoal as table met_goal
--
CREATE TABLE "met_goal" (
    "id" INTEGER PRIMARY KEY,
    "chatId" INTEGER NOT NULL,
    "metAt" INTEGER NOT NULL,
    "at" INTEGER NOT NULL,
    "durationMs" INTEGER,
    "tokens" INTEGER,
    CONSTRAINT "met_goal_fk_0" FOREIGN KEY ("chatId") REFERENCES "chat" ("id") ON DELETE CASCADE ON UPDATE NO ACTION
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "met_goal_chat_idx" ON "met_goal" ("chatId", "metAt");


--
-- Class NightlyRun as table nightly_run
--
CREATE TABLE "nightly_run" (
    "id" INTEGER PRIMARY KEY,
    "project" TEXT NOT NULL,
    "night" TEXT NOT NULL,
    "key" TEXT NOT NULL,
    "folder" TEXT NOT NULL,
    "worktree" TEXT NOT NULL,
    "tip" TEXT NOT NULL,
    "startedAt" INTEGER NOT NULL,
    "endedAt" INTEGER,
    "clean" INTEGER
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "nightly_run_key_idx" ON "nightly_run" ("key");
CREATE INDEX "nightly_run_night_idx" ON "nightly_run" ("project", "night");


--
-- Class Note as table note
--
CREATE TABLE "note" (
    "id" INTEGER PRIMARY KEY,
    "uuid" TEXT NOT NULL,
    "projectId" INTEGER NOT NULL,
    "title" TEXT NOT NULL,
    "text" TEXT NOT NULL,
    "images" TEXT,
    "chips" TEXT,
    "placements" TEXT,
    "updatedAt" INTEGER NOT NULL,
    "rev" INTEGER,
    "titleRev" INTEGER,
    "titleAt" INTEGER,
    "wordsRev" INTEGER,
    "wordsAt" INTEGER,
    "deletedAt" INTEGER,
    "byChatId" INTEGER,
    "byBlock" TEXT,
    "byUnit" TEXT,
    "titleWrite" TEXT,
    "wordsWrite" TEXT,
    CONSTRAINT "note_fk_0" FOREIGN KEY ("projectId") REFERENCES "project" ("id") ON DELETE CASCADE ON UPDATE NO ACTION
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "note_uuid_idx" ON "note" ("uuid");
CREATE INDEX "note_project_idx" ON "note" ("projectId");
CREATE INDEX "note_flag_idx" ON "note" ("byChatId", "byBlock");


--
-- Class Page as table page
--
CREATE TABLE "page" (
    "id" INTEGER PRIMARY KEY,
    "projectId" INTEGER NOT NULL,
    "topic" TEXT NOT NULL,
    "chatId" INTEGER NOT NULL,
    "kind" TEXT NOT NULL DEFAULT ('file'),
    "file" TEXT NOT NULL,
    "fileRoot" TEXT,
    "folder" TEXT NOT NULL,
    "latestVersion" INTEGER NOT NULL,
    "openedAt" INTEGER NOT NULL,
    "heldSince" INTEGER NOT NULL,
    "seenVersion" INTEGER NOT NULL DEFAULT (0),
    "replyUnseen" INTEGER NOT NULL DEFAULT (0),
    "notesReadUpTo" INTEGER,
    "watchedUpTo" INTEGER NOT NULL DEFAULT (0),
    "notes" TEXT NOT NULL DEFAULT ('atOnce'),
    "sentUpTo" INTEGER NOT NULL DEFAULT (0),
    "droppedAt" INTEGER,
    "issue" INTEGER,
    "repository" TEXT,
    "notesLineKept" TEXT,
    "draftsGiven" TEXT
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "page_topic_idx" ON "page" ("projectId", "topic");


--
-- Class PagesStyleChoice as table pages_style_choice
--
CREATE TABLE "pages_style_choice" (
    "id" INTEGER PRIMARY KEY,
    "phone" INTEGER NOT NULL,
    "style" TEXT NOT NULL
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "pages_style_choice_phone_idx" ON "pages_style_choice" ("phone");


--
-- Class PairedDevice as table paired_device
--
CREATE TABLE "paired_device" (
    "id" INTEGER PRIMARY KEY,
    "tokenHash" TEXT NOT NULL,
    "way" TEXT NOT NULL,
    "platform" TEXT NOT NULL,
    "pairedAt" INTEGER NOT NULL,
    "endpointId" TEXT,
    "model" TEXT,
    "lastHereAt" INTEGER,
    "claimHash" TEXT
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "paired_device_token_idx" ON "paired_device" ("tokenHash");


--
-- Class PairingCode as table pairing_code
--
CREATE TABLE "pairing_code" (
    "id" INTEGER PRIMARY KEY,
    "codeHash" TEXT NOT NULL,
    "deviceId" INTEGER,
    "expiresAt" INTEGER
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "pairing_code_hash_idx" ON "pairing_code" ("codeHash");
CREATE INDEX "pairing_code_device_idx" ON "pairing_code" ("deviceId");


--
-- Class PauseAllChoice as table pause_all_choice
--
CREATE TABLE "pause_all_choice" (
    "id" INTEGER PRIMARY KEY,
    "resumesAfterRestart" INTEGER NOT NULL
) STRICT;


--
-- Class Project as table project
--
CREATE TABLE "project" (
    "id" INTEGER PRIMARY KEY,
    "name" TEXT NOT NULL,
    "folder" TEXT NOT NULL,
    "gitDir" TEXT,
    "palette" TEXT NOT NULL,
    "color" TEXT,
    "createdAt" INTEGER NOT NULL,
    "flagsSeenAt" INTEGER,
    "sourceRepository" TEXT,
    "forkRepository" TEXT,
    "pickedRepository" TEXT,
    "archivedAt" INTEGER,
    "step" TEXT,
    "deletedAt" INTEGER,
    "knownBy" TEXT,
    "approvedAs" TEXT
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "project_folder_idx" ON "project" ("folder");


--
-- Class PullCopy as table pull_copy
--
CREATE TABLE "pull_copy" (
    "id" INTEGER PRIMARY KEY,
    "repository" TEXT NOT NULL,
    "number" INTEGER NOT NULL,
    "title" TEXT NOT NULL,
    "author" TEXT NOT NULL,
    "avatarUrl" TEXT NOT NULL,
    "association" TEXT,
    "draft" INTEGER NOT NULL,
    "closing" TEXT NOT NULL,
    "closes" TEXT NOT NULL,
    "openedAt" INTEGER NOT NULL,
    "updatedAt" TEXT,
    "head" TEXT NOT NULL,
    "move" TEXT NOT NULL,
    "onYou" INTEGER NOT NULL,
    "requestedAgain" INTEGER NOT NULL,
    "backAt" INTEGER,
    "teamsAsked" TEXT,
    "standing" TEXT,
    "lines" INTEGER NOT NULL,
    "files" INTEGER NOT NULL,
    "generatedLines" INTEGER NOT NULL,
    "uncounted" INTEGER NOT NULL,
    "countedByGit" INTEGER NOT NULL,
    "checks" INTEGER NOT NULL,
    "doneChecks" INTEGER NOT NULL,
    "failedChecks" INTEGER NOT NULL,
    "cancelledChecks" INTEGER,
    "failingCheck" TEXT,
    "reviewPending" INTEGER NOT NULL,
    "pendingComments" INTEGER,
    "whole" INTEGER NOT NULL,
    "readAs" TEXT,
    "rules" INTEGER NOT NULL,
    "headBranch" TEXT,
    "closingElsewhere" TEXT,
    "closesElsewhere" TEXT
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "pull_copy_idx" ON "pull_copy" ("repository", "number");


--
-- Class PullRequestIgnore as table pull_request_ignore
--
CREATE TABLE "pull_request_ignore" (
    "id" INTEGER PRIMARY KEY,
    "projectId" INTEGER NOT NULL,
    "repository" TEXT NOT NULL,
    "number" INTEGER NOT NULL,
    "ignoredAt" INTEGER NOT NULL
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "pull_request_ignore_number_idx" ON "pull_request_ignore" ("projectId", "repository", "number");


--
-- Class PullRequestPin as table pull_request_pin
--
CREATE TABLE "pull_request_pin" (
    "id" INTEGER PRIMARY KEY,
    "projectId" INTEGER NOT NULL,
    "repository" TEXT NOT NULL,
    "number" INTEGER NOT NULL,
    "place" INTEGER NOT NULL
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "pull_request_pin_number_idx" ON "pull_request_pin" ("projectId", "repository", "number");


--
-- Class PullRequestPrepared as table pull_request_prepared
--
CREATE TABLE "pull_request_prepared" (
    "id" INTEGER PRIMARY KEY,
    "repository" TEXT NOT NULL,
    "number" INTEGER NOT NULL,
    "preparedAt" INTEGER NOT NULL
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "pull_request_prepared_number_idx" ON "pull_request_prepared" ("repository", "number");


--
-- Class Review as table review
--
CREATE TABLE "review" (
    "id" INTEGER PRIMARY KEY,
    "pageId" INTEGER NOT NULL,
    "source" TEXT NOT NULL,
    "folder" TEXT NOT NULL,
    "branch" TEXT NOT NULL,
    "baseBranch" TEXT NOT NULL,
    "repository" TEXT,
    "baseRef" TEXT,
    "uncommitted" TEXT,
    "url" TEXT,
    "title" TEXT,
    "worktree" TEXT,
    "base" TEXT NOT NULL,
    "head" TEXT NOT NULL,
    "seenHead" TEXT,
    "seenAt" INTEGER,
    "askedAt" INTEGER,
    "openedAt" INTEGER,
    "closed" TEXT,
    "pullClosedAt" INTEGER,
    "box" TEXT NOT NULL DEFAULT ('note'),
    "card" TEXT,
    "ask" TEXT,
    "reviewerChatId" INTEGER,
    "givenBefore" INTEGER,
    "cardEnds" TEXT,
    "author" TEXT,
    "avatarUrl" TEXT,
    "association" TEXT,
    "byYou" INTEGER,
    "gitHubSeenAt" INTEGER
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "review_page_idx" ON "review" ("pageId");


--
-- Class ReviewFolder as table review_folder
--
CREATE TABLE "review_folder" (
    "id" INTEGER PRIMARY KEY,
    "pageId" INTEGER NOT NULL,
    "folder" TEXT NOT NULL,
    "branch" TEXT NOT NULL,
    "baseBranch" TEXT NOT NULL,
    "base" TEXT NOT NULL,
    "head" TEXT NOT NULL,
    "uncommitted" TEXT,
    "seenHead" TEXT,
    "seenAt" INTEGER,
    "away" INTEGER NOT NULL DEFAULT (0)
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "review_folder_page_idx" ON "review_folder" ("pageId", "folder");


--
-- Class ReviewMark as table review_mark
--
CREATE TABLE "review_mark" (
    "id" INTEGER PRIMARY KEY,
    "pageId" INTEGER NOT NULL,
    "path" TEXT NOT NULL,
    "change" TEXT NOT NULL,
    "markedAt" INTEGER NOT NULL
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "review_mark_change_idx" ON "review_mark" ("pageId", "change");


--
-- Class ReviewNoteCommits as table review_note_commits
--
CREATE TABLE "review_note_commits" (
    "id" INTEGER PRIMARY KEY,
    "pageId" INTEGER NOT NULL,
    "lines" TEXT NOT NULL,
    "commits" TEXT NOT NULL
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "review_note_commits_idx" ON "review_note_commits" ("pageId", "lines");


--
-- Class ReviewPartMark as table review_part_mark
--
CREATE TABLE "review_part_mark" (
    "id" INTEGER PRIMARY KEY,
    "pageId" INTEGER NOT NULL,
    "change" TEXT NOT NULL,
    "rows" TEXT NOT NULL
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "review_part_mark_idx" ON "review_part_mark" ("pageId", "change", "rows");


--
-- Class ReviewPush as table review_push
--
CREATE TABLE "review_push" (
    "id" INTEGER PRIMARY KEY,
    "pageId" INTEGER NOT NULL,
    "folder" TEXT NOT NULL,
    "at" INTEGER NOT NULL,
    "was" TEXT NOT NULL,
    "head" TEXT NOT NULL,
    "onto" TEXT,
    "replaced" TEXT NOT NULL
) STRICT;

-- Indexes
CREATE INDEX "review_push_folder_idx" ON "review_push" ("pageId", "folder");


--
-- Class ReviewUnit as table review_unit
--
CREATE TABLE "review_unit" (
    "id" INTEGER PRIMARY KEY,
    "pageId" INTEGER NOT NULL,
    "unit" TEXT NOT NULL,
    "round" INTEGER NOT NULL,
    "base" TEXT NOT NULL,
    "head" TEXT NOT NULL,
    "worktree" TEXT NOT NULL,
    "seenHead" TEXT,
    "seenAt" INTEGER,
    "patchSha" TEXT
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "review_unit_page_idx" ON "review_unit" ("pageId", "unit");


--
-- Class ReviewedCommit as table reviewed_commit
--
CREATE TABLE "reviewed_commit" (
    "id" INTEGER PRIMARY KEY,
    "pageId" INTEGER NOT NULL,
    "commit" TEXT NOT NULL
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "reviewed_commit_idx" ON "reviewed_commit" ("pageId", "commit");


--
-- Class Routine as table routine
--
CREATE TABLE "routine" (
    "id" INTEGER PRIMARY KEY,
    "chatId" INTEGER NOT NULL,
    "name" TEXT NOT NULL,
    "instructions" TEXT NOT NULL,
    "nextAt" INTEGER,
    "active" INTEGER NOT NULL,
    "startsFresh" INTEGER,
    "cron" TEXT,
    "dueAt" INTEGER,
    "startedFresh" INTEGER,
    "deletedAt" INTEGER,
    CONSTRAINT "routine_fk_0" FOREIGN KEY ("chatId") REFERENCES "chat" ("id") ON DELETE CASCADE ON UPDATE NO ACTION
) STRICT;

-- Indexes
CREATE INDEX "routine_chat_idx" ON "routine" ("chatId");


--
-- Class RoutineMove as table routine_move
--
CREATE TABLE "routine_move" (
    "id" INTEGER PRIMARY KEY,
    "chatId" INTEGER NOT NULL,
    "at" INTEGER NOT NULL,
    "step" TEXT NOT NULL,
    "by" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "runs" TEXT,
    CONSTRAINT "routine_move_fk_0" FOREIGN KEY ("chatId") REFERENCES "chat" ("id") ON DELETE CASCADE ON UPDATE NO ACTION
) STRICT;

-- Indexes
CREATE INDEX "routine_move_chat_idx" ON "routine_move" ("chatId");


--
-- Class RowNumber as table row_number
--
CREATE TABLE "row_number" (
    "id" INTEGER PRIMARY KEY,
    "name" TEXT NOT NULL,
    "last" INTEGER NOT NULL
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "row_number_name_idx" ON "row_number" ("name");


--
-- Class RuleRow as table rule_row
--
CREATE TABLE "rule_row" (
    "id" INTEGER PRIMARY KEY,
    "projectId" INTEGER NOT NULL,
    "doc" TEXT NOT NULL,
    "number" INTEGER NOT NULL,
    "section" TEXT NOT NULL,
    "rule" TEXT NOT NULL,
    "place" TEXT,
    "decision" TEXT,
    "status" TEXT NOT NULL,
    "unit" TEXT,
    "coordinatorChatId" INTEGER,
    "commit" TEXT,
    "evidence" TEXT,
    "addedAt" INTEGER NOT NULL,
    "toldAt" INTEGER,
    CONSTRAINT "rule_row_fk_0" FOREIGN KEY ("coordinatorChatId") REFERENCES "chat" ("id") ON DELETE SET NULL ON UPDATE NO ACTION
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "rule_row_number_idx" ON "rule_row" ("projectId", "doc", "number");
CREATE INDEX "rule_row_status_idx" ON "rule_row" ("projectId", "doc", "status");


--
-- Class SaveLine as table save_line
--
CREATE TABLE "save_line" (
    "id" INTEGER PRIMARY KEY,
    "chatId" INTEGER NOT NULL,
    "at" INTEGER NOT NULL,
    "line" TEXT NOT NULL,
    "toldAt" INTEGER,
    CONSTRAINT "save_line_fk_0" FOREIGN KEY ("chatId") REFERENCES "chat" ("id") ON DELETE CASCADE ON UPDATE NO ACTION
) STRICT;

-- Indexes
CREATE INDEX "save_line_chat_idx" ON "save_line" ("chatId");


--
-- Class SentMessage as table sent_message
--
CREATE TABLE "sent_message" (
    "id" INTEGER PRIMARY KEY,
    "sendId" TEXT NOT NULL,
    "chatId" INTEGER NOT NULL,
    "at" INTEGER NOT NULL,
    "waits" INTEGER,
    "given" TEXT,
    "handed" INTEGER NOT NULL DEFAULT (0),
    "typedItem" TEXT,
    "refused" TEXT,
    "leftInBox" INTEGER NOT NULL DEFAULT (0),
    "canceled" INTEGER NOT NULL DEFAULT (0),
    "draftVersion" INTEGER,
    "stopsLoop" INTEGER NOT NULL DEFAULT (0),
    "stopLine" TEXT,
    "setsLoopAgain" INTEGER NOT NULL DEFAULT (0),
    "unseenAt" INTEGER,
    "unseenAfter" TEXT,
    CONSTRAINT "sent_message_fk_0" FOREIGN KEY ("chatId") REFERENCES "chat" ("id") ON DELETE CASCADE ON UPDATE NO ACTION
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "sent_message_send_id_idx" ON "sent_message" ("sendId");
CREATE INDEX "sent_message_at_idx" ON "sent_message" ("at");


--
-- Class SessionDefault as table session_default
--
CREATE TABLE "session_default" (
    "id" INTEGER PRIMARY KEY,
    "agent" TEXT NOT NULL,
    "model" TEXT,
    "effort" TEXT,
    "at" INTEGER NOT NULL
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "session_default_agent_idx" ON "session_default" ("agent");


--
-- Class StateBlock as table state_block
--
CREATE TABLE "state_block" (
    "id" INTEGER PRIMARY KEY,
    "chatId" INTEGER NOT NULL,
    "block" TEXT NOT NULL,
    "title" TEXT,
    "members" TEXT NOT NULL,
    "latestVersion" INTEGER NOT NULL,
    "changedAt" INTEGER NOT NULL,
    "droppedAt" INTEGER,
    "folder" TEXT NOT NULL,
    "typedUpTo" INTEGER NOT NULL DEFAULT (0),
    "kind" TEXT NOT NULL DEFAULT ('fix'),
    "upNext" INTEGER NOT NULL DEFAULT (0),
    "waits" TEXT,
    "readVersion" INTEGER NOT NULL DEFAULT (0),
    "questionsFrom" INTEGER NOT NULL DEFAULT (1),
    "goneAt" INTEGER
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "state_block_idx" ON "state_block" ("chatId", "block");


--
-- Class StateClosed as table state_closed
--
CREATE TABLE "state_closed" (
    "id" INTEGER PRIMARY KEY,
    "chatId" INTEGER NOT NULL,
    "closedAt" INTEGER NOT NULL
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "state_closed_chat_idx" ON "state_closed" ("chatId");


--
-- Class StateOpen as table state_open
--
CREATE TABLE "state_open" (
    "id" INTEGER PRIMARY KEY,
    "chatId" INTEGER NOT NULL,
    "at" INTEGER NOT NULL,
    "items" INTEGER NOT NULL,
    "contextTokens" INTEGER
) STRICT;

-- Indexes
CREATE INDEX "state_open_at_idx" ON "state_open" ("at");
CREATE INDEX "state_open_chat_idx" ON "state_open" ("chatId", "at");


--
-- Class StateSeen as table state_seen
--
CREATE TABLE "state_seen" (
    "id" INTEGER PRIMARY KEY,
    "chatId" INTEGER NOT NULL,
    "seenAt" INTEGER NOT NULL
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "state_seen_chat_idx" ON "state_seen" ("chatId");


--
-- Class SubscriptionLimit as table subscription_limit
--
CREATE TABLE "subscription_limit" (
    "id" INTEGER PRIMARY KEY,
    "vendor" TEXT NOT NULL,
    "subscriptionId" INTEGER,
    "chatId" INTEGER,
    "window" TEXT,
    "model" TEXT,
    "until" INTEGER NOT NULL,
    "at" INTEGER NOT NULL,
    CONSTRAINT "subscription_limit_fk_0" FOREIGN KEY ("chatId") REFERENCES "chat" ("id") ON DELETE SET NULL ON UPDATE NO ACTION
) STRICT;

-- Indexes
CREATE INDEX "subscription_limit_until_idx" ON "subscription_limit" ("until");
CREATE INDEX "subscription_limit_report_idx" ON "subscription_limit" ("chatId", "at");


--
-- Class TakenCall as table taken_call
--
CREATE TABLE "taken_call" (
    "id" INTEGER PRIMARY KEY,
    "sendId" TEXT NOT NULL,
    "at" INTEGER NOT NULL,
    "answer" TEXT
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "taken_call_send_id_idx" ON "taken_call" ("sendId");
CREATE INDEX "taken_call_at_idx" ON "taken_call" ("at");


--
-- Class TeamUnit as table team_unit
--
CREATE TABLE "team_unit" (
    "id" INTEGER PRIMARY KEY,
    "coordinatorChatId" INTEGER NOT NULL,
    "name" TEXT NOT NULL,
    "title" TEXT NOT NULL,
    "member" TEXT NOT NULL,
    "reviewer" TEXT,
    "lane" TEXT NOT NULL,
    "kind" TEXT NOT NULL DEFAULT ('feature'),
    "status" TEXT NOT NULL,
    "heldFrom" TEXT,
    "heldUntil" TEXT,
    "goesInWith" TEXT,
    "place" INTEGER NOT NULL,
    "overUnit" TEXT,
    "afterLand" TEXT,
    "item" TEXT,
    "round" INTEGER NOT NULL,
    "patchSha" TEXT,
    "reportSha" TEXT,
    "addedAt" INTEGER NOT NULL,
    "startedAt" INTEGER,
    "doneAt" INTEGER,
    "passedAt" INTEGER,
    "landedAt" INTEGER,
    "landFailed" TEXT,
    "landsBefore" TEXT,
    "pullRequest" TEXT,
    "handedAt" INTEGER,
    "steppedAt" INTEGER NOT NULL,
    "stalledAt" INTEGER,
    "wokeAt" INTEGER,
    CONSTRAINT "team_unit_fk_0" FOREIGN KEY ("coordinatorChatId") REFERENCES "chat" ("id") ON DELETE CASCADE ON UPDATE NO ACTION
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "team_unit_name_idx" ON "team_unit" ("coordinatorChatId", "name");


--
-- Class ThreadSpan as table thread_span
--
CREATE TABLE "thread_span" (
    "id" INTEGER PRIMARY KEY,
    "threadId" INTEGER NOT NULL,
    "chatId" INTEGER NOT NULL,
    "path" TEXT NOT NULL,
    "start" INTEGER NOT NULL,
    "end" INTEGER,
    "at" INTEGER NOT NULL,
    "kind" TEXT NOT NULL,
    "answered" INTEGER NOT NULL DEFAULT (0)
) STRICT;

-- Indexes
CREATE INDEX "thread_span_chat_idx" ON "thread_span" ("chatId");
CREATE UNIQUE INDEX "thread_span_start_idx" ON "thread_span" ("threadId", "path", "start");


--
-- Class KeptScan as table transcript_scan
--
CREATE TABLE "transcript_scan" (
    "id" INTEGER PRIMARY KEY,
    "chatId" INTEGER NOT NULL,
    "path" TEXT NOT NULL,
    "reading" TEXT NOT NULL,
    "readTo" INTEGER NOT NULL,
    "mark" INTEGER NOT NULL,
    "commands" TEXT NOT NULL,
    "stopping" TEXT,
    "wakes" TEXT,
    "skills" TEXT,
    "told" TEXT,
    "place" INTEGER,
    "pending" TEXT,
    "open" TEXT,
    "calls" TEXT,
    "polls" TEXT,
    "cells" TEXT,
    "ended" TEXT,
    "scriptEnds" TEXT,
    "ran" TEXT,
    "at" INTEGER NOT NULL,
    CONSTRAINT "transcript_scan_fk_0" FOREIGN KEY ("chatId") REFERENCES "chat" ("id") ON DELETE CASCADE ON UPDATE NO ACTION
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "transcript_scan_path_idx" ON "transcript_scan" ("path");


--
-- Class UnitLand as table unit_land
--
CREATE TABLE "unit_land" (
    "id" INTEGER PRIMARY KEY,
    "key" TEXT NOT NULL,
    "coordinatorChatId" INTEGER NOT NULL,
    "units" TEXT NOT NULL,
    "patches" TEXT NOT NULL,
    "shas" TEXT NOT NULL,
    "message" TEXT NOT NULL,
    "entries" TEXT,
    "checks" TEXT NOT NULL,
    "place" TEXT NOT NULL,
    "phase" TEXT NOT NULL,
    "half" TEXT,
    "splitOf" INTEGER,
    "queuedAt" INTEGER NOT NULL,
    "turn" INTEGER,
    "goesNext" INTEGER,
    "checker" TEXT,
    "checksHere" INTEGER,
    "parts" TEXT,
    "rechecks" INTEGER,
    "checksOver" TEXT,
    "checkedOn" TEXT,
    "flakes" TEXT,
    "againParts" TEXT,
    "againProject" INTEGER,
    "checkingAt" INTEGER,
    "committingAt" INTEGER,
    "endedAt" INTEGER,
    "words" TEXT,
    "tip" TEXT,
    "worktree" TEXT,
    "commitStartedAt" INTEGER,
    "commit" TEXT,
    "moveStartedAt" INTEGER,
    "movedAt" INTEGER,
    "syncStartedAt" INTEGER,
    "syncLock" TEXT,
    "syncKept" TEXT,
    "syncedAt" INTEGER,
    "pushStartedAt" INTEGER,
    "pushedAt" INTEGER,
    "afterStartedAt" INTEGER,
    "afterRuns" INTEGER,
    "afterEndedAt" INTEGER,
    "steps" TEXT,
    "stepStartedAt" INTEGER,
    "stepsRun" INTEGER,
    "stepsEndedAt" INTEGER,
    "pullRequest" TEXT,
    "deletedAt" INTEGER,
    CONSTRAINT "unit_land_fk_0" FOREIGN KEY ("coordinatorChatId") REFERENCES "chat" ("id") ON DELETE CASCADE ON UPDATE NO ACTION
) STRICT;

-- Indexes
CREATE INDEX "unit_land_phase_idx" ON "unit_land" ("phase");
CREATE UNIQUE INDEX "unit_land_key_idx" ON "unit_land" ("key");
CREATE INDEX "unit_land_steps_idx" ON "unit_land" ("stepsRun");


--
-- Class UnitLine as table unit_line
--
CREATE TABLE "unit_line" (
    "id" INTEGER PRIMARY KEY,
    "chatId" INTEGER NOT NULL,
    "unitId" INTEGER,
    "at" INTEGER NOT NULL,
    "line" TEXT NOT NULL,
    "wakes" INTEGER NOT NULL,
    "toldAt" INTEGER,
    "idleChatId" INTEGER,
    CONSTRAINT "unit_line_fk_0" FOREIGN KEY ("chatId") REFERENCES "chat" ("id") ON DELETE CASCADE ON UPDATE NO ACTION,
    CONSTRAINT "unit_line_fk_1" FOREIGN KEY ("unitId") REFERENCES "team_unit" ("id") ON DELETE CASCADE ON UPDATE NO ACTION,
    CONSTRAINT "unit_line_fk_2" FOREIGN KEY ("idleChatId") REFERENCES "chat" ("id") ON DELETE SET NULL ON UPDATE NO ACTION
) STRICT;

-- Indexes
CREATE INDEX "unit_line_chat_idx" ON "unit_line" ("chatId");
CREATE INDEX "unit_line_told_idx" ON "unit_line" ("toldAt");
CREATE INDEX "unit_line_idle_idx" ON "unit_line" ("idleChatId");


--
-- Class UnitStep as table unit_step
--
CREATE TABLE "unit_step" (
    "id" INTEGER PRIMARY KEY,
    "unitId" INTEGER NOT NULL,
    "at" INTEGER NOT NULL,
    "kind" TEXT NOT NULL,
    "by" TEXT NOT NULL,
    "round" INTEGER NOT NULL,
    "text" TEXT,
    "patchSha" TEXT,
    "base" TEXT,
    "over" TEXT,
    CONSTRAINT "unit_step_fk_0" FOREIGN KEY ("unitId") REFERENCES "team_unit" ("id") ON DELETE CASCADE ON UPDATE NO ACTION
) STRICT;

-- Indexes
CREATE INDEX "unit_step_unit_idx" ON "unit_step" ("unitId");
CREATE INDEX "unit_step_kind_idx" ON "unit_step" ("kind", "unitId");


--
-- Class UnitTry as table unit_try
--
CREATE TABLE "unit_try" (
    "id" INTEGER PRIMARY KEY,
    "project" TEXT NOT NULL,
    "repository" TEXT NOT NULL,
    "onto" TEXT NOT NULL,
    "folder" TEXT NOT NULL,
    "workflow" TEXT NOT NULL,
    "branch" TEXT NOT NULL,
    "base" TEXT NOT NULL,
    "tree" TEXT NOT NULL,
    "commit" TEXT,
    "paths" TEXT NOT NULL,
    "most" INTEGER NOT NULL,
    "machines" INTEGER NOT NULL,
    "askedAt" INTEGER NOT NULL,
    "review" INTEGER NOT NULL DEFAULT (0),
    "movedAt" INTEGER,
    "units" TEXT,
    "firstAt" INTEGER,
    "pushedAt" INTEGER,
    "run" TEXT,
    "url" TEXT,
    "endedAt" INTEGER,
    "branchGoneAt" INTEGER,
    "wakeId" INTEGER,
    CONSTRAINT "unit_try_fk_0" FOREIGN KEY ("wakeId") REFERENCES "wake_ask" ("id") ON DELETE SET NULL ON UPDATE NO ACTION
) STRICT;

-- Indexes
CREATE INDEX "unit_try_gone_idx" ON "unit_try" ("branchGoneAt");


--
-- Class VersionMove as table version_move
--
CREATE TABLE "version_move" (
    "id" INTEGER PRIMARY KEY,
    "chatId" INTEGER NOT NULL,
    "version" TEXT NOT NULL,
    "terminal" TEXT,
    "startedAt" INTEGER NOT NULL,
    "at" INTEGER,
    "failure" TEXT,
    CONSTRAINT "version_move_fk_0" FOREIGN KEY ("chatId") REFERENCES "chat" ("id") ON DELETE CASCADE ON UPDATE NO ACTION
) STRICT;

-- Indexes
CREATE INDEX "version_move_chat_idx" ON "version_move" ("chatId");


--
-- Class WakeAsk as table wake_ask
--
CREATE TABLE "wake_ask" (
    "id" INTEGER PRIMARY KEY,
    "chatId" INTEGER NOT NULL,
    "kind" TEXT NOT NULL,
    "unitId" INTEGER,
    "restChatId" INTEGER,
    "target" TEXT NOT NULL,
    "cause" TEXT,
    "wakesAt" INTEGER,
    "at" INTEGER NOT NULL,
    "line" TEXT,
    "firedAt" INTEGER,
    "toldAt" INTEGER,
    "droppedAt" INTEGER,
    CONSTRAINT "wake_ask_fk_0" FOREIGN KEY ("chatId") REFERENCES "chat" ("id") ON DELETE CASCADE ON UPDATE NO ACTION,
    CONSTRAINT "wake_ask_fk_1" FOREIGN KEY ("unitId") REFERENCES "team_unit" ("id") ON DELETE CASCADE ON UPDATE NO ACTION
) STRICT;

-- Indexes
CREATE INDEX "wake_ask_chat_idx" ON "wake_ask" ("chatId");


--
-- Class WorkKept as table work_kept
--
CREATE TABLE "work_kept" (
    "id" INTEGER PRIMARY KEY,
    "projectId" INTEGER NOT NULL,
    "rows" TEXT NOT NULL
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "work_kept_project_idx" ON "work_kept" ("projectId");


--
-- Class CloudStorageEntry as table serverpod_cloud_storage
--
CREATE TABLE "serverpod_cloud_storage" (
    "id" INTEGER PRIMARY KEY,
    "storageId" TEXT NOT NULL,
    "path" TEXT NOT NULL,
    "addedTime" INTEGER NOT NULL,
    "expiration" INTEGER,
    "byteData" BLOB NOT NULL,
    "verified" INTEGER NOT NULL,
    "contentType" TEXT,
    "cacheControl" TEXT,
    "contentDisposition" TEXT,
    "contentEncoding" TEXT,
    "customMetadata" TEXT
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "serverpod_cloud_storage_path_idx" ON "serverpod_cloud_storage" ("storageId", "path");
CREATE INDEX "serverpod_cloud_storage_expiration" ON "serverpod_cloud_storage" ("expiration");


--
-- Class CloudStorageDirectDownloadEntry as table serverpod_cloud_storage_direct_download
--
CREATE TABLE "serverpod_cloud_storage_direct_download" (
    "id" INTEGER PRIMARY KEY,
    "storageId" TEXT NOT NULL,
    "path" TEXT NOT NULL,
    "expiration" INTEGER NOT NULL,
    "authKey" TEXT NOT NULL,
    "downloadFileName" TEXT,
    "contentType" TEXT
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "serverpod_cloud_storage_direct_download_auth_key" ON "serverpod_cloud_storage_direct_download" ("authKey");
CREATE INDEX "serverpod_cloud_storage_direct_download_expiration" ON "serverpod_cloud_storage_direct_download" ("expiration");


--
-- Class CloudStorageDirectUploadEntry as table serverpod_cloud_storage_direct_upload
--
CREATE TABLE "serverpod_cloud_storage_direct_upload" (
    "id" INTEGER PRIMARY KEY,
    "storageId" TEXT NOT NULL,
    "path" TEXT NOT NULL,
    "expiration" INTEGER NOT NULL,
    "authKey" TEXT NOT NULL,
    "maxFileSize" INTEGER NOT NULL DEFAULT (10485760),
    "contentLength" INTEGER,
    "preventOverwrite" INTEGER NOT NULL DEFAULT (0),
    "contentType" TEXT,
    "cacheControl" TEXT,
    "contentDisposition" TEXT,
    "contentEncoding" TEXT,
    "customMetadata" TEXT
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "serverpod_cloud_storage_direct_upload_storage_path" ON "serverpod_cloud_storage_direct_upload" ("storageId", "path");


--
-- Class FutureCallEntry as table serverpod_future_call
--
CREATE TABLE "serverpod_future_call" (
    "id" INTEGER PRIMARY KEY,
    "name" TEXT NOT NULL,
    "time" INTEGER NOT NULL,
    "serializedObject" TEXT,
    "serverId" TEXT NOT NULL,
    "identifier" TEXT,
    "scheduling" TEXT,
    "serializedRetryPolicy" TEXT,
    "failedAttempts" INTEGER NOT NULL DEFAULT (0)
) STRICT;

-- Indexes
CREATE INDEX "serverpod_future_call_time_idx" ON "serverpod_future_call" ("time");
CREATE INDEX "serverpod_future_call_serverId_idx" ON "serverpod_future_call" ("serverId");
CREATE INDEX "serverpod_future_call_identifier_idx" ON "serverpod_future_call" ("identifier");


--
-- Class FutureCallClaimEntry as table serverpod_future_call_claim
--
CREATE TABLE "serverpod_future_call_claim" (
    "id" INTEGER PRIMARY KEY,
    "futureCallId" INTEGER,
    "lastHeartbeatTime" INTEGER NOT NULL,
    CONSTRAINT "serverpod_future_call_claim_fk_0" FOREIGN KEY ("futureCallId") REFERENCES "serverpod_future_call" ("id") ON DELETE CASCADE ON UPDATE NO ACTION
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "future_call_unique_idx" ON "serverpod_future_call_claim" ("futureCallId");


--
-- Class ServerHealthConnectionInfo as table serverpod_health_connection_info
--
CREATE TABLE "serverpod_health_connection_info" (
    "id" INTEGER PRIMARY KEY,
    "serverId" TEXT NOT NULL,
    "timestamp" INTEGER NOT NULL,
    "active" INTEGER NOT NULL,
    "closing" INTEGER NOT NULL,
    "idle" INTEGER NOT NULL,
    "granularity" INTEGER NOT NULL
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "serverpod_health_connection_info_timestamp_idx" ON "serverpod_health_connection_info" ("timestamp", "serverId", "granularity");


--
-- Class ServerHealthMetric as table serverpod_health_metric
--
CREATE TABLE "serverpod_health_metric" (
    "id" INTEGER PRIMARY KEY,
    "name" TEXT NOT NULL,
    "serverId" TEXT NOT NULL,
    "timestamp" INTEGER NOT NULL,
    "isHealthy" INTEGER NOT NULL,
    "value" REAL NOT NULL,
    "granularity" INTEGER NOT NULL
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "serverpod_health_metric_timestamp_idx" ON "serverpod_health_metric" ("timestamp", "serverId", "name", "granularity");


--
-- Class LogEntry as table serverpod_log
--
CREATE TABLE "serverpod_log" (
    "id" INTEGER PRIMARY KEY,
    "sessionLogId" INTEGER NOT NULL,
    "messageId" INTEGER,
    "reference" TEXT,
    "serverId" TEXT NOT NULL,
    "time" INTEGER NOT NULL,
    "logLevel" INTEGER NOT NULL,
    "message" TEXT NOT NULL,
    "error" TEXT,
    "stackTrace" TEXT,
    "order" INTEGER NOT NULL,
    CONSTRAINT "serverpod_log_fk_0" FOREIGN KEY ("sessionLogId") REFERENCES "serverpod_session_log" ("id") ON DELETE CASCADE ON UPDATE NO ACTION
) STRICT;

-- Indexes
CREATE INDEX "serverpod_log_sessionLogId_idx" ON "serverpod_log" ("sessionLogId", "order");


--
-- Class MessageLogEntry as table serverpod_message_log
--
CREATE TABLE "serverpod_message_log" (
    "id" INTEGER PRIMARY KEY,
    "sessionLogId" INTEGER NOT NULL,
    "serverId" TEXT NOT NULL,
    "messageId" INTEGER NOT NULL,
    "endpoint" TEXT NOT NULL,
    "messageName" TEXT NOT NULL,
    "duration" REAL NOT NULL,
    "error" TEXT,
    "stackTrace" TEXT,
    "slow" INTEGER NOT NULL,
    "order" INTEGER NOT NULL,
    CONSTRAINT "serverpod_message_log_fk_0" FOREIGN KEY ("sessionLogId") REFERENCES "serverpod_session_log" ("id") ON DELETE CASCADE ON UPDATE NO ACTION
) STRICT;

-- Indexes
CREATE INDEX "serverpod_message_log_sessionLogId_idx" ON "serverpod_message_log" ("sessionLogId", "order");


--
-- Class MethodInfo as table serverpod_method
--
CREATE TABLE "serverpod_method" (
    "id" INTEGER PRIMARY KEY,
    "endpoint" TEXT NOT NULL,
    "method" TEXT NOT NULL
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "serverpod_method_endpoint_method_idx" ON "serverpod_method" ("endpoint", "method");


--
-- Class DatabaseMigrationVersion as table serverpod_migrations
--
CREATE TABLE "serverpod_migrations" (
    "id" INTEGER PRIMARY KEY,
    "module" TEXT NOT NULL,
    "version" TEXT NOT NULL,
    "timestamp" INTEGER
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "serverpod_migrations_ids" ON "serverpod_migrations" ("module");


--
-- Class QueryLogEntry as table serverpod_query_log
--
CREATE TABLE "serverpod_query_log" (
    "id" INTEGER PRIMARY KEY,
    "serverId" TEXT NOT NULL,
    "sessionLogId" INTEGER NOT NULL,
    "messageId" INTEGER,
    "query" TEXT NOT NULL,
    "duration" REAL NOT NULL,
    "numRows" INTEGER,
    "error" TEXT,
    "stackTrace" TEXT,
    "slow" INTEGER NOT NULL,
    "order" INTEGER NOT NULL,
    CONSTRAINT "serverpod_query_log_fk_0" FOREIGN KEY ("sessionLogId") REFERENCES "serverpod_session_log" ("id") ON DELETE CASCADE ON UPDATE NO ACTION
) STRICT;

-- Indexes
CREATE INDEX "serverpod_query_log_sessionLogId_idx" ON "serverpod_query_log" ("sessionLogId", "order");


--
-- Class ReadWriteTestEntry as table serverpod_readwrite_test
--
CREATE TABLE "serverpod_readwrite_test" (
    "id" INTEGER PRIMARY KEY,
    "number" INTEGER NOT NULL
) STRICT;


--
-- Class RuntimeSettings as table serverpod_runtime_settings
--
CREATE TABLE "serverpod_runtime_settings" (
    "id" INTEGER PRIMARY KEY,
    "logSettings" TEXT NOT NULL,
    "logSettingsOverrides" TEXT NOT NULL,
    "logServiceCalls" INTEGER NOT NULL,
    "logMalformedCalls" INTEGER NOT NULL
) STRICT;


--
-- Class SessionLogEntry as table serverpod_session_log
--
CREATE TABLE "serverpod_session_log" (
    "id" INTEGER PRIMARY KEY,
    "serverId" TEXT NOT NULL,
    "time" INTEGER NOT NULL,
    "module" TEXT,
    "endpoint" TEXT,
    "method" TEXT,
    "duration" REAL,
    "numQueries" INTEGER,
    "slow" INTEGER,
    "error" TEXT,
    "stackTrace" TEXT,
    "authenticatedUserId" INTEGER,
    "userId" TEXT,
    "isOpen" INTEGER,
    "touched" INTEGER NOT NULL
) STRICT;

-- Indexes
CREATE INDEX "serverpod_session_log_serverid_idx" ON "serverpod_session_log" ("serverId");
CREATE INDEX "serverpod_session_log_time_idx" ON "serverpod_session_log" ("time");
CREATE INDEX "serverpod_session_log_touched_idx" ON "serverpod_session_log" ("touched");
CREATE INDEX "serverpod_session_log_isopen_idx" ON "serverpod_session_log" ("isOpen");


--
-- STORE COLUMN TYPES FOR MIGRATIONS
--
DROP TABLE IF EXISTS "serverpod_sqlite_schema";

CREATE TABLE "serverpod_sqlite_schema" (
    "table_name" TEXT NOT NULL,
    "column_name" TEXT NOT NULL,
    "column_type" TEXT NOT NULL,
    "column_vector_dimension" INTEGER,
    PRIMARY KEY ("table_name", "column_name")
);

INSERT INTO "serverpod_sqlite_schema" VALUES
    ('agent_log', 'at', 'timestampWithoutTimeZone', NULL),
    ('approval_line', 'requestedAt', 'timestampWithoutTimeZone', NULL),
    ('approval_line', 'at', 'timestampWithoutTimeZone', NULL),
    ('approval_line', 'wentAt', 'timestampWithoutTimeZone', NULL),
    ('box_draft', 'images', 'json', NULL),
    ('box_draft', 'chips', 'json', NULL),
    ('box_draft', 'newChat', 'json', NULL),
    ('box_draft', 'at', 'timestampWithoutTimeZone', NULL),
    ('box_draft', 'sentAs', 'json', NULL),
    ('box_draft', 'write', 'json', NULL),
    ('call', 'at', 'timestampWithoutTimeZone', NULL),
    ('call', 'pushedTo', 'json', NULL),
    ('call', 'owed', 'boolean', NULL),
    ('call_since', 'at', 'timestampWithoutTimeZone', NULL),
    ('chat', 'createdAt', 'timestampWithoutTimeZone', NULL),
    ('chat', 'autoCompact', 'boolean', NULL),
    ('chat', 'heldDequeues', 'json', NULL),
    ('chat', 'draftAt', 'timestampWithoutTimeZone', NULL),
    ('chat', 'launchKept', 'boolean', NULL),
    ('chat', 'seenAt', 'timestampWithoutTimeZone', NULL),
    ('chat', 'answeredAt', 'timestampWithoutTimeZone', NULL),
    ('chat', 'answersReadTo', 'timestampWithoutTimeZone', NULL),
    ('chat', 'newsAt', 'timestampWithoutTimeZone', NULL),
    ('chat', 'removedLinks', 'json', NULL),
    ('chat', 'deletedAt', 'timestampWithoutTimeZone', NULL),
    ('chat', 'staged', 'json', NULL),
    ('chat', 'pinnedAt', 'timestampWithoutTimeZone', NULL),
    ('chat', 'subscriptionPickedAt', 'timestampWithoutTimeZone', NULL),
    ('chat', 'wroteAt', 'timestampWithoutTimeZone', NULL),
    ('chat', 'followsKept', 'boolean', NULL),
    ('chat', 'draftImages', 'json', NULL),
    ('chat', 'draftChips', 'json', NULL),
    ('chat', 'draftWrite', 'json', NULL),
    ('chat_fresh', 'at', 'timestampWithoutTimeZone', NULL),
    ('chat_fresh', 'toldAt', 'timestampWithoutTimeZone', NULL),
    ('chat_handover', 'at', 'timestampWithoutTimeZone', NULL),
    ('chat_handover', 'inAt', 'timestampWithoutTimeZone', NULL),
    ('chat_handover', 'fromLaunchKept', 'boolean', NULL),
    ('chat_handover', 'fromPinnedAt', 'timestampWithoutTimeZone', NULL),
    ('chat_handover', 'fromSubscriptionPickedAt', 'timestampWithoutTimeZone', NULL),
    ('chat_handover', 'refused', 'boolean', NULL),
    ('chat_handover', 'toldAt', 'timestampWithoutTimeZone', NULL),
    ('chat_handover', 'notedAt', 'timestampWithoutTimeZone', NULL),
    ('chat_handover', 'ended', 'json', NULL),
    ('chat_handover', 'endedAt', 'timestampWithoutTimeZone', NULL),
    ('chat_lost_connection', 'since', 'timestampWithoutTimeZone', NULL),
    ('chat_lost_connection', 'wordsAt', 'timestampWithoutTimeZone', NULL),
    ('chat_lost_connection', 'lastTryAt', 'timestampWithoutTimeZone', NULL),
    ('chat_lost_connection', 'backAt', 'timestampWithoutTimeZone', NULL),
    ('chat_lost_connection', 'endedAt', 'timestampWithoutTimeZone', NULL),
    ('chat_on_kept', 'told', 'json', NULL),
    ('chat_on_kept', 'off', 'json', NULL),
    ('chat_on_kept', 'ended', 'json', NULL),
    ('chat_on_kept', 'opened', 'json', NULL),
    ('chat_pause', 'pausedAt', 'timestampWithoutTimeZone', NULL),
    ('chat_pause', 'resumedAt', 'timestampWithoutTimeZone', NULL),
    ('chat_pick', 'at', 'timestampWithoutTimeZone', NULL),
    ('chat_row_read', 'readFrom', 'json', NULL),
    ('chat_row_read', 'latestMessageAt', 'timestampWithoutTimeZone', NULL),
    ('chat_row_read', 'latestWords', 'json', NULL),
    ('chat_row_read', 'latestLineAt', 'timestampWithoutTimeZone', NULL),
    ('chat_row_read', 'contextAt', 'timestampWithoutTimeZone', NULL),
    ('chat_row_read', 'lastTurnEndedAt', 'timestampWithoutTimeZone', NULL),
    ('chat_row_read', 'lineAt', 'timestampWithoutTimeZone', NULL),
    ('chat_row_read', 'lastTurnFailedAt', 'timestampWithoutTimeZone', NULL),
    ('chat_row_read', 'atRest', 'boolean', NULL),
    ('chat_row_read', 'running', 'json', NULL),
    ('chat_row_read', 'sessionSince', 'timestampWithoutTimeZone', NULL),
    ('chat_row_read', 'hasArtifacts', 'boolean', NULL),
    ('chat_row_read', 'at', 'timestampWithoutTimeZone', NULL),
    ('chat_stop', 'at', 'timestampWithoutTimeZone', NULL),
    ('chat_stop', 'wentAt', 'timestampWithoutTimeZone', NULL),
    ('chat_switch', 'at', 'timestampWithoutTimeZone', NULL),
    ('chat_switch', 'ranOut', 'boolean', NULL),
    ('chat_switch', 'resetsAt', 'timestampWithoutTimeZone', NULL),
    ('chat_switch', 'pinned', 'boolean', NULL),
    ('chat_switch', 'picked', 'boolean', NULL),
    ('chat_switch', 'removed', 'boolean', NULL),
    ('chat_switch', 'refused', 'boolean', NULL),
    ('chat_switch', 'goesOnAt', 'timestampWithoutTimeZone', NULL),
    ('chat_switch', 'answersYou', 'boolean', NULL),
    ('chat_thread', 'fromAt', 'timestampWithoutTimeZone', NULL),
    ('chat_thread', 'byAgent', 'boolean', NULL),
    ('chat_thread', 'openedAt', 'timestampWithoutTimeZone', NULL),
    ('chat_thread', 'lastAt', 'timestampWithoutTimeZone', NULL),
    ('chat_thread', 'lastByAgent', 'boolean', NULL),
    ('chat_thread', 'yoursIn', 'boolean', NULL),
    ('chat_thread', 'agentAt', 'timestampWithoutTimeZone', NULL),
    ('chat_thread', 'readAt', 'timestampWithoutTimeZone', NULL),
    ('chat_thread', 'resolvedAt', 'timestampWithoutTimeZone', NULL),
    ('chat_thread', 'resolvedByAgent', 'boolean', NULL),
    ('chat_transcript', 'at', 'timestampWithoutTimeZone', NULL),
    ('chat_transcript', 'parts', 'json', NULL),
    ('claude_subscription', 'addedAt', 'timestampWithoutTimeZone', NULL),
    ('claude_subscription', 'tokenEndsAt', 'timestampWithoutTimeZone', NULL),
    ('claude_subscription', 'unconfirmedSince', 'timestampWithoutTimeZone', NULL),
    ('claude_subscription', 'refusedAt', 'timestampWithoutTimeZone', NULL),
    ('claude_subscription', 'removedAt', 'timestampWithoutTimeZone', NULL),
    ('claude_subscription', 'windows', 'json', NULL),
    ('claude_subscription', 'readAt', 'timestampWithoutTimeZone', NULL),
    ('claude_subscription', 'accountWindows', 'json', NULL),
    ('claude_subscription', 'planAskedAt', 'timestampWithoutTimeZone', NULL),
    ('collaborator_login', 'movedAt', 'timestampWithoutTimeZone', NULL),
    ('compaction', 'at', 'timestampWithoutTimeZone', NULL),
    ('compaction', 'seen', 'boolean', NULL),
    ('compaction', 'endedAt', 'timestampWithoutTimeZone', NULL),
    ('decision', 'replyUnseen', 'boolean', NULL),
    ('decision', 'openedAt', 'timestampWithoutTimeZone', NULL),
    ('decision', 'byServer', 'boolean', NULL),
    ('device', 'registeredAt', 'timestampWithoutTimeZone', NULL),
    ('disk_outage', 'since', 'timestampWithoutTimeZone', NULL),
    ('disk_outage', 'until', 'timestampWithoutTimeZone', NULL),
    ('disk_outage', 'chatIds', 'json', NULL),
    ('disk_outage', 'pushedTo', 'json', NULL),
    ('held_message', 'chips', 'json', NULL),
    ('held_message', 'at', 'timestampWithoutTimeZone', NULL),
    ('held_message', 'sentAt', 'timestampWithoutTimeZone', NULL),
    ('held_message', 'wakes', 'boolean', NULL),
    ('held_message', 'pulledBack', 'boolean', NULL),
    ('held_words', 'at', 'timestampWithoutTimeZone', NULL),
    ('house_line', 'at', 'timestampWithoutTimeZone', NULL),
    ('issue_chat', 'started', 'boolean', NULL),
    ('issue_chat', 'at', 'timestampWithoutTimeZone', NULL),
    ('issue_copy', 'labels', 'json', NULL),
    ('issue_copy', 'assignees', 'json', NULL),
    ('issue_copy', 'openedAt', 'timestampWithoutTimeZone', NULL),
    ('issue_copy', 'updatedAt', 'timestampWithoutTimeZone', NULL),
    ('issue_copy_comment', 'at', 'timestampWithoutTimeZone', NULL),
    ('issue_copy_comment', 'updatedAt', 'timestampWithoutTimeZone', NULL),
    ('issue_copy_read', 'readAt', 'timestampWithoutTimeZone', NULL),
    ('issue_copy_read', 'pullsReadAt', 'timestampWithoutTimeZone', NULL),
    ('issue_copy_read', 'yours', 'timestampWithoutTimeZone', NULL),
    ('issue_copy_read', 'collaborators', 'timestampWithoutTimeZone', NULL),
    ('issue_copy_read', 'community', 'timestampWithoutTimeZone', NULL),
    ('issue_note_place', 'goneAt', 'timestampWithoutTimeZone', NULL),
    ('issue_reply_draft', 'writtenAt', 'timestampWithoutTimeZone', NULL),
    ('issue_reply_draft', 'agentWroteAt', 'timestampWithoutTimeZone', NULL),
    ('issue_yours', 'seenAt', 'timestampWithoutTimeZone', NULL),
    ('issue_yours', 'draftAt', 'timestampWithoutTimeZone', NULL),
    ('issue_yours', 'draftNote', 'boolean', NULL),
    ('issue_yours', 'closed', 'boolean', NULL),
    ('issue_yours', 'draftImages', 'json', NULL),
    ('issue_yours', 'draftChips', 'json', NULL),
    ('issue_yours', 'draftWrite', 'json', NULL),
    ('issue_yours', 'undone', 'json', NULL),
    ('issue_yours', 'repliedAt', 'timestampWithoutTimeZone', NULL),
    ('land_entry_index', 'remade', 'json', NULL),
    ('main_reading', 'windows', 'json', NULL),
    ('main_reading', 'readAt', 'timestampWithoutTimeZone', NULL),
    ('main_reading', 'accountWindows', 'json', NULL),
    ('main_reading', 'firstResetExpiresAt', 'timestampWithoutTimeZone', NULL),
    ('main_reading', 'resetsReadAt', 'timestampWithoutTimeZone', NULL),
    ('member_ask', 'at', 'timestampWithoutTimeZone', NULL),
    ('member_ask', 'toldAt', 'timestampWithoutTimeZone', NULL),
    ('member_ask', 'forwardedAt', 'timestampWithoutTimeZone', NULL),
    ('met_goal', 'metAt', 'timestampWithoutTimeZone', NULL),
    ('met_goal', 'at', 'timestampWithoutTimeZone', NULL),
    ('nightly_run', 'startedAt', 'timestampWithoutTimeZone', NULL),
    ('nightly_run', 'endedAt', 'timestampWithoutTimeZone', NULL),
    ('nightly_run', 'clean', 'boolean', NULL),
    ('note', 'images', 'json', NULL),
    ('note', 'chips', 'json', NULL),
    ('note', 'placements', 'json', NULL),
    ('note', 'updatedAt', 'timestampWithoutTimeZone', NULL),
    ('note', 'titleAt', 'timestampWithoutTimeZone', NULL),
    ('note', 'wordsAt', 'timestampWithoutTimeZone', NULL),
    ('note', 'deletedAt', 'timestampWithoutTimeZone', NULL),
    ('note', 'titleWrite', 'json', NULL),
    ('note', 'wordsWrite', 'json', NULL),
    ('page', 'openedAt', 'timestampWithoutTimeZone', NULL),
    ('page', 'heldSince', 'timestampWithoutTimeZone', NULL),
    ('page', 'replyUnseen', 'boolean', NULL),
    ('page', 'droppedAt', 'timestampWithoutTimeZone', NULL),
    ('page', 'draftsGiven', 'json', NULL),
    ('pages_style_choice', 'phone', 'boolean', NULL),
    ('paired_device', 'pairedAt', 'timestampWithoutTimeZone', NULL),
    ('paired_device', 'lastHereAt', 'timestampWithoutTimeZone', NULL),
    ('pairing_code', 'expiresAt', 'timestampWithoutTimeZone', NULL),
    ('pause_all_choice', 'resumesAfterRestart', 'boolean', NULL),
    ('project', 'createdAt', 'timestampWithoutTimeZone', NULL),
    ('project', 'flagsSeenAt', 'timestampWithoutTimeZone', NULL),
    ('project', 'archivedAt', 'timestampWithoutTimeZone', NULL),
    ('project', 'deletedAt', 'timestampWithoutTimeZone', NULL),
    ('pull_copy', 'draft', 'boolean', NULL),
    ('pull_copy', 'closing', 'json', NULL),
    ('pull_copy', 'closes', 'json', NULL),
    ('pull_copy', 'openedAt', 'timestampWithoutTimeZone', NULL),
    ('pull_copy', 'onYou', 'boolean', NULL),
    ('pull_copy', 'requestedAgain', 'boolean', NULL),
    ('pull_copy', 'backAt', 'timestampWithoutTimeZone', NULL),
    ('pull_copy', 'teamsAsked', 'json', NULL),
    ('pull_copy', 'standing', 'json', NULL),
    ('pull_copy', 'uncounted', 'boolean', NULL),
    ('pull_copy', 'countedByGit', 'boolean', NULL),
    ('pull_copy', 'reviewPending', 'boolean', NULL),
    ('pull_copy', 'whole', 'boolean', NULL),
    ('pull_copy', 'closingElsewhere', 'json', NULL),
    ('pull_copy', 'closesElsewhere', 'json', NULL),
    ('pull_request_ignore', 'ignoredAt', 'timestampWithoutTimeZone', NULL),
    ('pull_request_prepared', 'preparedAt', 'timestampWithoutTimeZone', NULL),
    ('review', 'seenAt', 'timestampWithoutTimeZone', NULL),
    ('review', 'askedAt', 'timestampWithoutTimeZone', NULL),
    ('review', 'openedAt', 'timestampWithoutTimeZone', NULL),
    ('review', 'pullClosedAt', 'timestampWithoutTimeZone', NULL),
    ('review', 'card', 'json', NULL),
    ('review', 'byYou', 'boolean', NULL),
    ('review', 'gitHubSeenAt', 'timestampWithoutTimeZone', NULL),
    ('review_folder', 'seenAt', 'timestampWithoutTimeZone', NULL),
    ('review_folder', 'away', 'boolean', NULL),
    ('review_mark', 'markedAt', 'timestampWithoutTimeZone', NULL),
    ('review_note_commits', 'commits', 'json', NULL),
    ('review_push', 'at', 'timestampWithoutTimeZone', NULL),
    ('review_push', 'replaced', 'json', NULL),
    ('review_unit', 'seenAt', 'timestampWithoutTimeZone', NULL),
    ('routine', 'nextAt', 'timestampWithoutTimeZone', NULL),
    ('routine', 'active', 'boolean', NULL),
    ('routine', 'startsFresh', 'boolean', NULL),
    ('routine', 'dueAt', 'timestampWithoutTimeZone', NULL),
    ('routine', 'startedFresh', 'boolean', NULL),
    ('routine', 'deletedAt', 'timestampWithoutTimeZone', NULL),
    ('routine_move', 'at', 'timestampWithoutTimeZone', NULL),
    ('rule_row', 'addedAt', 'timestampWithoutTimeZone', NULL),
    ('rule_row', 'toldAt', 'timestampWithoutTimeZone', NULL),
    ('save_line', 'at', 'timestampWithoutTimeZone', NULL),
    ('save_line', 'toldAt', 'timestampWithoutTimeZone', NULL),
    ('sent_message', 'at', 'timestampWithoutTimeZone', NULL),
    ('sent_message', 'waits', 'boolean', NULL),
    ('sent_message', 'handed', 'boolean', NULL),
    ('sent_message', 'leftInBox', 'boolean', NULL),
    ('sent_message', 'canceled', 'boolean', NULL),
    ('sent_message', 'stopsLoop', 'boolean', NULL),
    ('sent_message', 'setsLoopAgain', 'boolean', NULL),
    ('sent_message', 'unseenAt', 'timestampWithoutTimeZone', NULL),
    ('session_default', 'at', 'timestampWithoutTimeZone', NULL),
    ('state_block', 'members', 'json', NULL),
    ('state_block', 'changedAt', 'timestampWithoutTimeZone', NULL),
    ('state_block', 'droppedAt', 'timestampWithoutTimeZone', NULL),
    ('state_block', 'upNext', 'boolean', NULL),
    ('state_block', 'goneAt', 'timestampWithoutTimeZone', NULL),
    ('state_closed', 'closedAt', 'timestampWithoutTimeZone', NULL),
    ('state_open', 'at', 'timestampWithoutTimeZone', NULL),
    ('state_seen', 'seenAt', 'timestampWithoutTimeZone', NULL),
    ('subscription_limit', 'until', 'timestampWithoutTimeZone', NULL),
    ('subscription_limit', 'at', 'timestampWithoutTimeZone', NULL),
    ('taken_call', 'at', 'timestampWithoutTimeZone', NULL),
    ('team_unit', 'addedAt', 'timestampWithoutTimeZone', NULL),
    ('team_unit', 'startedAt', 'timestampWithoutTimeZone', NULL),
    ('team_unit', 'doneAt', 'timestampWithoutTimeZone', NULL),
    ('team_unit', 'passedAt', 'timestampWithoutTimeZone', NULL),
    ('team_unit', 'landedAt', 'timestampWithoutTimeZone', NULL),
    ('team_unit', 'landsBefore', 'json', NULL),
    ('team_unit', 'pullRequest', 'json', NULL),
    ('team_unit', 'handedAt', 'timestampWithoutTimeZone', NULL),
    ('team_unit', 'steppedAt', 'timestampWithoutTimeZone', NULL),
    ('team_unit', 'stalledAt', 'timestampWithoutTimeZone', NULL),
    ('team_unit', 'wokeAt', 'timestampWithoutTimeZone', NULL),
    ('thread_span', 'at', 'timestampWithoutTimeZone', NULL),
    ('thread_span', 'answered', 'boolean', NULL),
    ('transcript_scan', 'commands', 'json', NULL),
    ('transcript_scan', 'stopping', 'json', NULL),
    ('transcript_scan', 'wakes', 'json', NULL),
    ('transcript_scan', 'skills', 'json', NULL),
    ('transcript_scan', 'told', 'json', NULL),
    ('transcript_scan', 'pending', 'json', NULL),
    ('transcript_scan', 'open', 'json', NULL),
    ('transcript_scan', 'calls', 'json', NULL),
    ('transcript_scan', 'polls', 'json', NULL),
    ('transcript_scan', 'cells', 'json', NULL),
    ('transcript_scan', 'ended', 'json', NULL),
    ('transcript_scan', 'scriptEnds', 'json', NULL),
    ('transcript_scan', 'ran', 'json', NULL),
    ('transcript_scan', 'at', 'timestampWithoutTimeZone', NULL),
    ('unit_land', 'units', 'json', NULL),
    ('unit_land', 'patches', 'json', NULL),
    ('unit_land', 'shas', 'json', NULL),
    ('unit_land', 'entries', 'json', NULL),
    ('unit_land', 'checks', 'json', NULL),
    ('unit_land', 'place', 'json', NULL),
    ('unit_land', 'queuedAt', 'timestampWithoutTimeZone', NULL),
    ('unit_land', 'goesNext', 'boolean', NULL),
    ('unit_land', 'checksHere', 'boolean', NULL),
    ('unit_land', 'parts', 'json', NULL),
    ('unit_land', 'checksOver', 'json', NULL),
    ('unit_land', 'flakes', 'json', NULL),
    ('unit_land', 'againParts', 'json', NULL),
    ('unit_land', 'againProject', 'boolean', NULL),
    ('unit_land', 'checkingAt', 'timestampWithoutTimeZone', NULL),
    ('unit_land', 'committingAt', 'timestampWithoutTimeZone', NULL),
    ('unit_land', 'endedAt', 'timestampWithoutTimeZone', NULL),
    ('unit_land', 'commitStartedAt', 'timestampWithoutTimeZone', NULL),
    ('unit_land', 'moveStartedAt', 'timestampWithoutTimeZone', NULL),
    ('unit_land', 'movedAt', 'timestampWithoutTimeZone', NULL),
    ('unit_land', 'syncStartedAt', 'timestampWithoutTimeZone', NULL),
    ('unit_land', 'syncKept', 'json', NULL),
    ('unit_land', 'syncedAt', 'timestampWithoutTimeZone', NULL),
    ('unit_land', 'pushStartedAt', 'timestampWithoutTimeZone', NULL),
    ('unit_land', 'pushedAt', 'timestampWithoutTimeZone', NULL),
    ('unit_land', 'afterStartedAt', 'timestampWithoutTimeZone', NULL),
    ('unit_land', 'afterEndedAt', 'timestampWithoutTimeZone', NULL),
    ('unit_land', 'steps', 'json', NULL),
    ('unit_land', 'stepStartedAt', 'timestampWithoutTimeZone', NULL),
    ('unit_land', 'stepsEndedAt', 'timestampWithoutTimeZone', NULL),
    ('unit_land', 'pullRequest', 'json', NULL),
    ('unit_land', 'deletedAt', 'timestampWithoutTimeZone', NULL),
    ('unit_line', 'at', 'timestampWithoutTimeZone', NULL),
    ('unit_line', 'wakes', 'boolean', NULL),
    ('unit_line', 'toldAt', 'timestampWithoutTimeZone', NULL),
    ('unit_step', 'at', 'timestampWithoutTimeZone', NULL),
    ('unit_step', 'over', 'json', NULL),
    ('unit_try', 'paths', 'json', NULL),
    ('unit_try', 'askedAt', 'timestampWithoutTimeZone', NULL),
    ('unit_try', 'review', 'boolean', NULL),
    ('unit_try', 'movedAt', 'timestampWithoutTimeZone', NULL),
    ('unit_try', 'units', 'json', NULL),
    ('unit_try', 'firstAt', 'timestampWithoutTimeZone', NULL),
    ('unit_try', 'pushedAt', 'timestampWithoutTimeZone', NULL),
    ('unit_try', 'endedAt', 'timestampWithoutTimeZone', NULL),
    ('unit_try', 'branchGoneAt', 'timestampWithoutTimeZone', NULL),
    ('version_move', 'startedAt', 'timestampWithoutTimeZone', NULL),
    ('version_move', 'at', 'timestampWithoutTimeZone', NULL),
    ('wake_ask', 'wakesAt', 'timestampWithoutTimeZone', NULL),
    ('wake_ask', 'at', 'timestampWithoutTimeZone', NULL),
    ('wake_ask', 'firedAt', 'timestampWithoutTimeZone', NULL),
    ('wake_ask', 'toldAt', 'timestampWithoutTimeZone', NULL),
    ('wake_ask', 'droppedAt', 'timestampWithoutTimeZone', NULL),
    ('work_kept', 'rows', 'json', NULL),
    ('serverpod_cloud_storage', 'addedTime', 'timestampWithoutTimeZone', NULL),
    ('serverpod_cloud_storage', 'expiration', 'timestampWithoutTimeZone', NULL),
    ('serverpod_cloud_storage', 'verified', 'boolean', NULL),
    ('serverpod_cloud_storage_direct_download', 'expiration', 'timestampWithoutTimeZone', NULL),
    ('serverpod_cloud_storage_direct_upload', 'expiration', 'timestampWithoutTimeZone', NULL),
    ('serverpod_cloud_storage_direct_upload', 'preventOverwrite', 'boolean', NULL),
    ('serverpod_future_call', 'time', 'timestampWithoutTimeZone', NULL),
    ('serverpod_future_call', 'scheduling', 'json', NULL),
    ('serverpod_future_call_claim', 'lastHeartbeatTime', 'timestampWithoutTimeZone', NULL),
    ('serverpod_health_connection_info', 'timestamp', 'timestampWithoutTimeZone', NULL),
    ('serverpod_health_metric', 'timestamp', 'timestampWithoutTimeZone', NULL),
    ('serverpod_health_metric', 'isHealthy', 'boolean', NULL),
    ('serverpod_log', 'time', 'timestampWithoutTimeZone', NULL),
    ('serverpod_message_log', 'slow', 'boolean', NULL),
    ('serverpod_migrations', 'timestamp', 'timestampWithoutTimeZone', NULL),
    ('serverpod_query_log', 'slow', 'boolean', NULL),
    ('serverpod_runtime_settings', 'logSettings', 'json', NULL),
    ('serverpod_runtime_settings', 'logSettingsOverrides', 'json', NULL),
    ('serverpod_runtime_settings', 'logServiceCalls', 'boolean', NULL),
    ('serverpod_runtime_settings', 'logMalformedCalls', 'boolean', NULL),
    ('serverpod_session_log', 'time', 'timestampWithoutTimeZone', NULL),
    ('serverpod_session_log', 'slow', 'boolean', NULL),
    ('serverpod_session_log', 'isOpen', 'boolean', NULL),
    ('serverpod_session_log', 'touched', 'timestampWithoutTimeZone', NULL);

--
-- MIGRATION VERSION FOR ruddr
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('ruddr', '20261231005653382', (unixepoch('now', 'subsecond') * 1000))
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20261231005653382', "timestamp" = (unixepoch('now', 'subsecond') * 1000);

--
-- MIGRATION VERSION FOR serverpod
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('serverpod', '20261016112037532', (unixepoch('now', 'subsecond') * 1000))
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20261016112037532', "timestamp" = (unixepoch('now', 'subsecond') * 1000);


COMMIT;
