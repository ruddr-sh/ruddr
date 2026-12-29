import 'dart:io';

// The test PC's https (A309): a self-signed certificate made for these
// tests, for 127.0.0.1 and 127.0.0.2, and its key, both checked in under
// test/fixtures/tls.

/// The test PC's key, as a QR carries it: the SHA-256 of its
/// certificate's DER.
const testPcKey =
    '56bdc54a6bdd5c69ac597527a47eac2b0f24317965d3b9c2e2a73b964a36c362';

/// A key no test server holds, as another PC's: the SHA-256 of nothing.
const otherPcKey =
    'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855';

/// The test PC's certificate, as a file.
const testPcCertificate = 'test/fixtures/tls/pc.crt';

/// What a server needs to answer as the test PC, its certificate and key.
SecurityContext testPcSecurity() => SecurityContext()
  ..useCertificateChain(testPcCertificate)
  ..usePrivateKey('test/fixtures/tls/pc.key');

/// Has this isolate's streams take the test PC's certificate: a test's
/// isolate opened its first WebSocket before the app's https stood, the test
/// runner's own, so its streams never take the pin, as the phone's do
/// (on_phone.dart), only what the isolate trusts. Its calls are pinned all
/// the same.
void trustTestPc() =>
    SecurityContext.defaultContext.setTrustedCertificates(testPcCertificate);
