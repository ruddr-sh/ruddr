/// The ports Ruddr's server can listen on, as a test names them for one it
/// starts (L650), the app's tests and the server's alike: it imports
/// nothing, so each imports it by its path.
library;

/// What names each port the server can listen on: the variable of its
/// environment, by its key in the settings file of its data folder. An
/// installed server takes its own for one that neither names, 8740 to 8744,
/// which the owner's server holds; a development run, only the API's.
/// `owner_ports_test.dart` holds these to the server's own.
const serverPortNames = {
  'port': 'SERVERPOD_API_SERVER_PORT',
  'proxyPort': 'RUDDR_PROXY_PORT',
  'wifiPort': 'RUDDR_WIFI_PORT',
};

/// The environment that names every port of an installed server: its API's
/// [api], as one of `freePorts` where the test needs to know it, and each
/// other's 0, for one the system gives as it binds.
Map<String, String> serverPortsNamed({int api = 0}) => {
  for (final MapEntry(key: setting, value: variable) in serverPortNames.entries)
    variable: setting == 'port' ? '$api' : '0',
};

/// [serverPortsNamed] as lines of its settings file, for a server whose
/// environment the test doesn't give, as systemd's or launchd's.
String serverPortSettings({required int api}) => [
  for (final setting in serverPortNames.keys)
    '$setting: ${setting == 'port' ? api : 0}\n',
].join();
