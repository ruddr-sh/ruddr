# command_server

The app's server (SPEC §5.3): Serverpod 4.1.1 with SQLite (D7). Its generated
client is `../command_client`.

## Run

```sh
dart bin/main.dart --apply-migrations
```

The development run mode serves the API on 127.0.0.1:8740 only (SPEC §14):
`lib/src/loopback.dart` turns Serverpod's bind on every interface into the
loopback. Windows reaches it as `http://localhost:8740`. `GET /readyz` answers
200 once the server and its database are up. The database is
`command_dev.db`, next to `config/`.

## Generate and migrate

Use the project's own CLI, never a global `serverpod`:

```sh
dart run serverpod_cli --no-analytics generate
dart run serverpod_cli --no-analytics create-migration
```

Never edit `lib/src/generated/`, `test/integration/test_tools/` or
`../command_client/lib/src/protocol/`: `generate` rewrites them.

## Test

```sh
dart test
```

Tests take free ports, never 8080 to 8082 or 8740 to 8742.
