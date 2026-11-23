BEGIN;

--
-- ACTION ALTER TABLE
--
ALTER TABLE "chat" ADD COLUMN "pauseMarkBy" TEXT;
ALTER TABLE "chat" ADD COLUMN "pauseMarkOwed" INTEGER NOT NULL DEFAULT 0;

--
-- A chat Pause all held before S161 is its Pause all's still, owed: a
-- restart goes on pausing it while it runs, as it did (S161, rule B).
--
UPDATE "chat" SET "pauseMarkBy" = 'pause-all:before-s161', "pauseMarkOwed" = 1 WHERE "inPauseAll" = 1;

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
    ('approval_line', 'requestedAt', 'timestampWithoutTimeZone', NULL),
    ('approval_line', 'at', 'timestampWithoutTimeZone', NULL),
    ('approval_line', 'wentAt', 'timestampWithoutTimeZone', NULL),
    ('call', 'at', 'timestampWithoutTimeZone', NULL),
    ('call', 'pushedTo', 'json', NULL),
    ('call_since', 'at', 'timestampWithoutTimeZone', NULL),
    ('chat', 'createdAt', 'timestampWithoutTimeZone', NULL),
    ('chat', 'endedAt', 'timestampWithoutTimeZone', NULL),
    ('chat', 'launchUnanswered', 'boolean', NULL),
    ('chat', 'autoCompact', 'boolean', NULL),
    ('chat', 'pausing', 'boolean', NULL),
    ('chat', 'pausedAt', 'timestampWithoutTimeZone', NULL),
    ('chat', 'resuming', 'boolean', NULL),
    ('chat', 'heldDequeues', 'json', NULL),
    ('chat', 'draftAt', 'timestampWithoutTimeZone', NULL),
    ('chat', 'launchKept', 'boolean', NULL),
    ('chat', 'relaunching', 'boolean', NULL),
    ('chat', 'seenAt', 'timestampWithoutTimeZone', NULL),
    ('chat', 'answeredAt', 'timestampWithoutTimeZone', NULL),
    ('chat', 'answersReadTo', 'timestampWithoutTimeZone', NULL),
    ('chat', 'newsAt', 'timestampWithoutTimeZone', NULL),
    ('chat', 'inPauseAll', 'boolean', NULL),
    ('chat', 'removedLinks', 'json', NULL),
    ('chat', 'freshing', 'boolean', NULL),
    ('chat', 'deletedAt', 'timestampWithoutTimeZone', NULL),
    ('chat', 'archivedAt', 'timestampWithoutTimeZone', NULL),
    ('chat', 'staged', 'json', NULL),
    ('chat', 'takesRole', 'json', NULL),
    ('chat', 'compactsForRole', 'timestampWithoutTimeZone', NULL),
    ('chat', 'interruption', 'json', NULL),
    ('chat', 'pauseMarkOwed', 'boolean', NULL),
    ('chat_fresh', 'at', 'timestampWithoutTimeZone', NULL),
    ('chat_fresh', 'toldAt', 'timestampWithoutTimeZone', NULL),
    ('chat_pause', 'pausedAt', 'timestampWithoutTimeZone', NULL),
    ('chat_pause', 'resumedAt', 'timestampWithoutTimeZone', NULL),
    ('chat_pick', 'at', 'timestampWithoutTimeZone', NULL),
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
    ('compaction', 'at', 'timestampWithoutTimeZone', NULL),
    ('compaction', 'dropped', 'boolean', NULL),
    ('decision', 'replyUnseen', 'boolean', NULL),
    ('decision', 'openedAt', 'timestampWithoutTimeZone', NULL),
    ('decision', 'byServer', 'boolean', NULL),
    ('device', 'registeredAt', 'timestampWithoutTimeZone', NULL),
    ('held_message', 'at', 'timestampWithoutTimeZone', NULL),
    ('held_message', 'sentAt', 'timestampWithoutTimeZone', NULL),
    ('held_message', 'wakes', 'boolean', NULL),
    ('held_message', 'pulledBack', 'boolean', NULL),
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
    ('project', 'createdAt', 'timestampWithoutTimeZone', NULL),
    ('project', 'flagsSeenAt', 'timestampWithoutTimeZone', NULL),
    ('review', 'askedAt', 'timestampWithoutTimeZone', NULL),
    ('review', 'openedAt', 'timestampWithoutTimeZone', NULL),
    ('review_mark', 'markedAt', 'timestampWithoutTimeZone', NULL),
    ('session_default', 'at', 'timestampWithoutTimeZone', NULL),
    ('state_block', 'members', 'json', NULL),
    ('state_block', 'changedAt', 'timestampWithoutTimeZone', NULL),
    ('state_block', 'droppedAt', 'timestampWithoutTimeZone', NULL),
    ('state_block', 'upNext', 'boolean', NULL),
    ('state_open', 'at', 'timestampWithoutTimeZone', NULL),
    ('state_seen', 'seenAt', 'timestampWithoutTimeZone', NULL),
    ('team_unit', 'addedAt', 'timestampWithoutTimeZone', NULL),
    ('team_unit', 'startedAt', 'timestampWithoutTimeZone', NULL),
    ('team_unit', 'doneAt', 'timestampWithoutTimeZone', NULL),
    ('team_unit', 'passedAt', 'timestampWithoutTimeZone', NULL),
    ('team_unit', 'landedAt', 'timestampWithoutTimeZone', NULL),
    ('team_unit', 'handedAt', 'timestampWithoutTimeZone', NULL),
    ('team_unit', 'steppedAt', 'timestampWithoutTimeZone', NULL),
    ('team_unit', 'stalledAt', 'timestampWithoutTimeZone', NULL),
    ('thread_span', 'at', 'timestampWithoutTimeZone', NULL),
    ('thread_span', 'answered', 'boolean', NULL),
    ('unit_line', 'at', 'timestampWithoutTimeZone', NULL),
    ('unit_line', 'wakes', 'boolean', NULL),
    ('unit_line', 'toldAt', 'timestampWithoutTimeZone', NULL),
    ('unit_step', 'at', 'timestampWithoutTimeZone', NULL),
    ('unit_step', 'over', 'json', NULL),
    ('wake_ask', 'at', 'timestampWithoutTimeZone', NULL),
    ('wake_ask', 'firedAt', 'timestampWithoutTimeZone', NULL),
    ('wake_ask', 'toldAt', 'timestampWithoutTimeZone', NULL),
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
    VALUES ('ruddr', '20261122081856623', (unixepoch('now', 'subsecond') * 1000))
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20261122081856623', "timestamp" = (unixepoch('now', 'subsecond') * 1000);

--
-- MIGRATION VERSION FOR serverpod
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('serverpod', '20260824182259319', (unixepoch('now', 'subsecond') * 1000))
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20260824182259319', "timestamp" = (unixepoch('now', 'subsecond') * 1000);


COMMIT;
