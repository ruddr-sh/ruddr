BEGIN;

--
-- ACTION CREATE TABLE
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
    ('chat_pause', 'pausedAt', 'timestampWithoutTimeZone', NULL),
    ('chat_pause', 'resumedAt', 'timestampWithoutTimeZone', NULL),
    ('chat_transcript', 'at', 'timestampWithoutTimeZone', NULL),
    ('compaction', 'at', 'timestampWithoutTimeZone', NULL),
    ('compaction', 'dropped', 'boolean', NULL),
    ('decision', 'replyUnseen', 'boolean', NULL),
    ('decision', 'openedAt', 'timestampWithoutTimeZone', NULL),
    ('device', 'registeredAt', 'timestampWithoutTimeZone', NULL),
    ('held_message', 'at', 'timestampWithoutTimeZone', NULL),
    ('held_message', 'sentAt', 'timestampWithoutTimeZone', NULL),
    ('held_message', 'wakes', 'boolean', NULL),
    ('member_ask', 'at', 'timestampWithoutTimeZone', NULL),
    ('member_ask', 'toldAt', 'timestampWithoutTimeZone', NULL),
    ('member_ask', 'forwardedAt', 'timestampWithoutTimeZone', NULL),
    ('note', 'updatedAt', 'timestampWithoutTimeZone', NULL),
    ('note', 'deletedAt', 'timestampWithoutTimeZone', NULL),
    ('page', 'openedAt', 'timestampWithoutTimeZone', NULL),
    ('page', 'heldSince', 'timestampWithoutTimeZone', NULL),
    ('page', 'replyUnseen', 'boolean', NULL),
    ('project', 'createdAt', 'timestampWithoutTimeZone', NULL),
    ('state_block', 'members', 'json', NULL),
    ('state_block', 'changedAt', 'timestampWithoutTimeZone', NULL),
    ('state_block', 'droppedAt', 'timestampWithoutTimeZone', NULL),
    ('state_seen', 'seenAt', 'timestampWithoutTimeZone', NULL),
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
    VALUES ('ruddr', '20261110173137494', (unixepoch('now', 'subsecond') * 1000))
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20261110173137494', "timestamp" = (unixepoch('now', 'subsecond') * 1000);

--
-- MIGRATION VERSION FOR serverpod
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('serverpod', '20260824182259319', (unixepoch('now', 'subsecond') * 1000))
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20260824182259319', "timestamp" = (unixepoch('now', 'subsecond') * 1000);


COMMIT;
