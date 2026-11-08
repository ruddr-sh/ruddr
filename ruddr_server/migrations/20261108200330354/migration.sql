BEGIN;

--
-- ACTION ALTER TABLE
--
CREATE TABLE "new_chat" (
    "id" INTEGER PRIMARY KEY,
    "agentKind" TEXT NOT NULL,
    "cwd" TEXT NOT NULL,
    "hcAddress" TEXT,
    "createdAt" INTEGER NOT NULL,
    "endedAt" INTEGER,
    "avatarSeed" TEXT NOT NULL DEFAULT ('chat'),
    "name" TEXT,
    "sessionId" TEXT,
    "launchUnanswered" INTEGER NOT NULL DEFAULT (0),
    "role" TEXT,
    "roleBody" TEXT,
    "coordinatorChatId" INTEGER,
    "memberName" TEXT,
    "tokenHash" TEXT,
    "tokenSecret" TEXT,
    "projectId" INTEGER,
    "autoCompact" INTEGER,
    "pausing" INTEGER NOT NULL DEFAULT (0),
    "pausedAt" INTEGER,
    "resuming" INTEGER NOT NULL DEFAULT (0),
    "heldLineId" TEXT,
    "heldDequeues" TEXT,
    CONSTRAINT "chat_fk_0" FOREIGN KEY ("projectId") REFERENCES "project" ("id") ON DELETE SET NULL ON UPDATE NO ACTION
) STRICT;

INSERT INTO "new_chat" ("id", "agentKind", "cwd", "hcAddress", "createdAt", "endedAt", "avatarSeed", "name", "sessionId", "launchUnanswered", "role", "roleBody", "coordinatorChatId", "memberName", "tokenHash", "tokenSecret", "autoCompact", "pausing", "pausedAt", "resuming", "heldLineId", "heldDequeues") SELECT "id", "agentKind", "cwd", "hcAddress", "createdAt", "endedAt", "avatarSeed", "name", "sessionId", "launchUnanswered", "role", "roleBody", "coordinatorChatId", "memberName", "tokenHash", "tokenSecret", "autoCompact", "pausing", "pausedAt", "resuming", "heldLineId", "heldDequeues" FROM "chat";
DROP TABLE "chat";
ALTER TABLE "new_chat" RENAME TO "chat";

--
-- ACTION CREATE TABLE
--
CREATE TABLE "note" (
    "id" INTEGER PRIMARY KEY,
    "uuid" TEXT NOT NULL,
    "projectId" INTEGER NOT NULL,
    "title" TEXT NOT NULL,
    "text" TEXT NOT NULL,
    "updatedAt" INTEGER NOT NULL,
    "deletedAt" INTEGER,
    CONSTRAINT "note_fk_0" FOREIGN KEY ("projectId") REFERENCES "project" ("id") ON DELETE CASCADE ON UPDATE NO ACTION
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "note_uuid_idx" ON "note" ("uuid");
CREATE INDEX "note_project_idx" ON "note" ("projectId");

--
-- ACTION CREATE TABLE
--
CREATE TABLE "project" (
    "id" INTEGER PRIMARY KEY,
    "name" TEXT NOT NULL,
    "folder" TEXT NOT NULL,
    "gitDir" TEXT,
    "palette" TEXT NOT NULL,
    "createdAt" INTEGER NOT NULL
) STRICT;

-- Indexes
CREATE UNIQUE INDEX "project_folder_idx" ON "project" ("folder");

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
    ('chat', 'createdAt', 'timestampWithoutTimeZone', NULL),
    ('chat', 'endedAt', 'timestampWithoutTimeZone', NULL),
    ('chat', 'launchUnanswered', 'boolean', NULL),
    ('chat', 'autoCompact', 'boolean', NULL),
    ('chat', 'pausing', 'boolean', NULL),
    ('chat', 'pausedAt', 'timestampWithoutTimeZone', NULL),
    ('chat', 'resuming', 'boolean', NULL),
    ('chat', 'heldDequeues', 'json', NULL),
    ('chat_pause', 'pausedAt', 'timestampWithoutTimeZone', NULL),
    ('chat_pause', 'resumedAt', 'timestampWithoutTimeZone', NULL),
    ('chat_transcript', 'at', 'timestampWithoutTimeZone', NULL),
    ('compaction', 'at', 'timestampWithoutTimeZone', NULL),
    ('compaction', 'dropped', 'boolean', NULL),
    ('held_message', 'at', 'timestampWithoutTimeZone', NULL),
    ('held_message', 'sentAt', 'timestampWithoutTimeZone', NULL),
    ('held_message', 'wakes', 'boolean', NULL),
    ('note', 'updatedAt', 'timestampWithoutTimeZone', NULL),
    ('note', 'deletedAt', 'timestampWithoutTimeZone', NULL),
    ('project', 'createdAt', 'timestampWithoutTimeZone', NULL),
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
    VALUES ('ruddr', '20261108200330354', (unixepoch('now', 'subsecond') * 1000))
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20261108200330354', "timestamp" = (unixepoch('now', 'subsecond') * 1000);

--
-- MIGRATION VERSION FOR serverpod
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('serverpod', '20260824182259319', (unixepoch('now', 'subsecond') * 1000))
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20260824182259319', "timestamp" = (unixepoch('now', 'subsecond') * 1000);


COMMIT;
