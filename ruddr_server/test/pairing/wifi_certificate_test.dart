import 'package:ruddr_server/src/pairing/wifi_certificate.dart';
import 'package:test/test.dart';

import '../support/scratch_files.dart';

/// The Wi-Fi listener's certificate, kept in the data folder (S448;
/// phone.md, On your own Wi-Fi): one that can't be read leaves the server
/// without the listener, logged, and starting all the same.
void main() {
  group(
    'Given a data folder whose Wi-Fi certificate holds no PEM certificate,',
    () {
      late String dataFolder;

      setUp(() async {
        dataFolder = await newScratch('wifi-certificate');
        await writeFiles(dataFolder, {
          'wifi/certificate.pem': 'not a certificate\n',
          'wifi/key.pem': 'not a key\n',
        });
      });

      group('when the listener\'s certificate is read,', () {
        late WifiCertificate? read;
        late List<String> log;

        setUp(() async {
          log = [];
          read = await WifiCertificate.inFolder(
            dataFolder,
            openssl: null,
            log: log.add,
          );
        });

        test('then it gives none.', () {
          expect(read, isNull);
        });

        test('then the log says it can\'t be read.', () {
          expect(log, [
            'the certificate in $dataFolder/wifi can\'t be read: '
                'FormatException: it holds no PEM certificate',
          ]);
        });
      });
    },
  );
}
