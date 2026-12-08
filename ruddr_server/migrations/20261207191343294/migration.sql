BEGIN;

--
-- ACTION ALTER TABLE
--
ALTER TABLE "team_unit" ADD COLUMN "wokeAt" INTEGER;

--
-- The wakes a server before S370 asked, which it kept in memory alone:
-- each unit not over whose holder, its reviewer in review, else its
-- member, was paused as that server stopped is marked at the epoch, which
-- the units' start settles (Units.start), once it knows what that
-- server's look asked for.
--
UPDATE "team_unit" SET "wokeAt" = 0
WHERE "status" NOT IN ('landed', 'dropped')
  AND EXISTS (
    SELECT 1 FROM "chat" AS "holder"
    JOIN "chat_pause" AS "pause" ON "pause"."chatId" = "holder"."id"
    WHERE "holder"."coordinatorChatId" = "team_unit"."coordinatorChatId"
      AND "holder"."memberName" = CASE "team_unit"."status"
        WHEN 'review' THEN "team_unit"."reviewer"
        ELSE "team_unit"."member"
      END
      AND "pause"."resumedAt" IS NULL
  );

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
    ('call', 'at', 'timestampWithoutTimeZone', NULL),
    ('call', 'pushedTo', 'json', NULL),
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
    ('chat_fresh', 'at', 'timestampWithoutTimeZone', NULL),
    ('chat_fresh', 'toldAt', 'timestampWithoutTimeZone', NULL),
    ('chat_lost_connection', 'since', 'timestampWithoutTimeZone', NULL),
    ('chat_lost_connection', 'wordsAt', 'timestampWithoutTimeZone', NULL),
    ('chat_lost_connection', 'lastTryAt', 'timestampWithoutTimeZone', NULL),
    ('chat_lost_connection', 'backAt', 'timestampWithoutTimeZone', NULL),
    ('chat_lost_connection', 'endedAt', 'timestampWithoutTimeZone', NULL),
    ('chat_pause', 'pausedAt', 'timestampWithoutTimeZone', NULL),
    ('chat_pause', 'resumedAt', 'timestampWithoutTimeZone', NULL),
    ('chat_pick', 'at', 'timestampWithoutTimeZone', NULL),
    ('chat_row_read', 'readFrom', 'json', NULL),
    ('chat_row_read', 'latestMessageAt', 'timestampWithoutTimeZone', NULL),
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
    ('chat_switch', 'at', 'timestampWithoutTimeZone', NULL),
    ('chat_switch', 'ranOut', 'boolean', NULL),
    ('chat_switch', 'resetsAt', 'timestampWithoutTimeZone', NULL),
    ('chat_switch', 'pinned', 'boolean', NULL),
    ('chat_switch', 'picked', 'boolean', NULL),
    ('chat_switch', 'goesOnAt', 'timestampWithoutTimeZone', NULL),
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
    ('claude_subscription', 'addedAt', 'timestampWithoutTimeZone', NULL),
    ('claude_subscription', 'tokenEndsAt', 'timestampWithoutTimeZone', NULL),
    ('claude_subscription', 'removedAt', 'timestampWithoutTimeZone', NULL),
    ('claude_subscription', 'windows', 'json', NULL),
    ('claude_subscription', 'readAt', 'timestampWithoutTimeZone', NULL),
    ('claude_subscription', 'planAskedAt', 'timestampWithoutTimeZone', NULL),
    ('compaction', 'at', 'timestampWithoutTimeZone', NULL),
    ('compaction', 'seen', 'boolean', NULL),
    ('compaction', 'endedAt', 'timestampWithoutTimeZone', NULL),
    ('decision', 'replyUnseen', 'boolean', NULL),
    ('decision', 'openedAt', 'timestampWithoutTimeZone', NULL),
    ('decision', 'byServer', 'boolean', NULL),
    ('device', 'registeredAt', 'timestampWithoutTimeZone', NULL),
    ('held_message', 'at', 'timestampWithoutTimeZone', NULL),
    ('held_message', 'sentAt', 'timestampWithoutTimeZone', NULL),
    ('held_message', 'wakes', 'boolean', NULL),
    ('held_message', 'pulledBack', 'boolean', NULL),
    ('house_line', 'at', 'timestampWithoutTimeZone', NULL),
    ('main_reading', 'windows', 'json', NULL),
    ('main_reading', 'readAt', 'timestampWithoutTimeZone', NULL),
    ('member_ask', 'at', 'timestampWithoutTimeZone', NULL),
    ('member_ask', 'toldAt', 'timestampWithoutTimeZone', NULL),
    ('member_ask', 'forwardedAt', 'timestampWithoutTimeZone', NULL),
    ('note', 'images', 'json', NULL),
    ('note', 'updatedAt', 'timestampWithoutTimeZone', NULL),
    ('note', 'deletedAt', 'timestampWithoutTimeZone', NULL),
    ('page', 'openedAt', 'timestampWithoutTimeZone', NULL),
    ('page', 'heldSince', 'timestampWithoutTimeZone', NULL),
    ('page', 'replyUnseen', 'boolean', NULL),
    ('page', 'droppedAt', 'timestampWithoutTimeZone', NULL),
    ('pages_style_choice', 'phone', 'boolean', NULL),
    ('paired_device', 'pairedAt', 'timestampWithoutTimeZone', NULL),
    ('pairing_code', 'expiresAt', 'timestampWithoutTimeZone', NULL),
    ('project', 'createdAt', 'timestampWithoutTimeZone', NULL),
    ('project', 'flagsSeenAt', 'timestampWithoutTimeZone', NULL),
    ('review', 'seenAt', 'timestampWithoutTimeZone', NULL),
    ('review', 'askedAt', 'timestampWithoutTimeZone', NULL),
    ('review', 'openedAt', 'timestampWithoutTimeZone', NULL),
    ('review', 'pullClosedAt', 'timestampWithoutTimeZone', NULL),
    ('review_folder', 'away', 'boolean', NULL),
    ('review_mark', 'markedAt', 'timestampWithoutTimeZone', NULL),
    ('review_note_commits', 'commits', 'json', NULL),
    ('review_push', 'at', 'timestampWithoutTimeZone', NULL),
    ('review_push', 'replaced', 'json', NULL),
    ('sent_message', 'at', 'timestampWithoutTimeZone', NULL),
    ('sent_message', 'waits', 'boolean', NULL),
    ('sent_message', 'handed', 'boolean', NULL),
    ('sent_message', 'leftInBox', 'boolean', NULL),
    ('sent_message', 'canceled', 'boolean', NULL),
    ('session_default', 'at', 'timestampWithoutTimeZone', NULL),
    ('state_block', 'members', 'json', NULL),
    ('state_block', 'changedAt', 'timestampWithoutTimeZone', NULL),
    ('state_block', 'droppedAt', 'timestampWithoutTimeZone', NULL),
    ('state_block', 'upNext', 'boolean', NULL),
    ('state_open', 'at', 'timestampWithoutTimeZone', NULL),
    ('state_seen', 'seenAt', 'timestampWithoutTimeZone', NULL),
    ('subscription_limit', 'until', 'timestampWithoutTimeZone', NULL),
    ('subscription_limit', 'at', 'timestampWithoutTimeZone', NULL),
    ('team_unit', 'addedAt', 'timestampWithoutTimeZone', NULL),
    ('team_unit', 'startedAt', 'timestampWithoutTimeZone', NULL),
    ('team_unit', 'doneAt', 'timestampWithoutTimeZone', NULL),
    ('team_unit', 'passedAt', 'timestampWithoutTimeZone', NULL),
    ('team_unit', 'landedAt', 'timestampWithoutTimeZone', NULL),
    ('team_unit', 'handedAt', 'timestampWithoutTimeZone', NULL),
    ('team_unit', 'steppedAt', 'timestampWithoutTimeZone', NULL),
    ('team_unit', 'stalledAt', 'timestampWithoutTimeZone', NULL),
    ('team_unit', 'wokeAt', 'timestampWithoutTimeZone', NULL),
    ('thread_span', 'at', 'timestampWithoutTimeZone', NULL),
    ('thread_span', 'answered', 'boolean', NULL),
    ('transcript_scan', 'commands', 'json', NULL),
    ('transcript_scan', 'stopping', 'json', NULL),
    ('transcript_scan', 'skills', 'json', NULL),
    ('transcript_scan', 'told', 'json', NULL),
    ('transcript_scan', 'pending', 'json', NULL),
    ('transcript_scan', 'open', 'json', NULL),
    ('transcript_scan', 'calls', 'json', NULL),
    ('transcript_scan', 'polls', 'json', NULL),
    ('transcript_scan', 'cells', 'json', NULL),
    ('transcript_scan', 'ended', 'json', NULL),
    ('transcript_scan', 'scriptEnds', 'json', NULL),
    ('transcript_scan', 'at', 'timestampWithoutTimeZone', NULL),
    ('unit_land', 'units', 'json', NULL),
    ('unit_land', 'patches', 'json', NULL),
    ('unit_land', 'shas', 'json', NULL),
    ('unit_land', 'entries', 'json', NULL),
    ('unit_land', 'checks', 'json', NULL),
    ('unit_land', 'place', 'json', NULL),
    ('unit_land', 'queuedAt', 'timestampWithoutTimeZone', NULL),
    ('unit_land', 'goesNext', 'boolean', NULL),
    ('unit_land', 'parts', 'json', NULL),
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
    ('unit_land', 'deletedAt', 'timestampWithoutTimeZone', NULL),
    ('unit_line', 'at', 'timestampWithoutTimeZone', NULL),
    ('unit_line', 'wakes', 'boolean', NULL),
    ('unit_line', 'toldAt', 'timestampWithoutTimeZone', NULL),
    ('unit_step', 'at', 'timestampWithoutTimeZone', NULL),
    ('unit_step', 'over', 'json', NULL),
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
    VALUES ('ruddr', '20261207191343294', (unixepoch('now', 'subsecond') * 1000))
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20261207191343294', "timestamp" = (unixepoch('now', 'subsecond') * 1000);

--
-- MIGRATION VERSION FOR serverpod
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('serverpod', '20260824182259319', (unixepoch('now', 'subsecond') * 1000))
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20260824182259319', "timestamp" = (unixepoch('now', 'subsecond') * 1000);


COMMIT;
