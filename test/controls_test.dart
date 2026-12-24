import 'package:airtrol/control.dart';
import 'package:airtrol/account.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('NEC extended commands preserve address and inverse byte', () {
    int decode(List<int> pattern) {
      int result = 0;
      for (int bit = 0; bit < 32; bit++) {
        if (pattern[3 + bit * 2] > 1000) {
          result |= 1 << bit;
        }
      }
      return result;
    }

    expect(decode(waveform(Profile.projector, 'Menu')), 0xf00f3000);
    expect(decode(waveform(Profile.fan, 'Light')), 0x6897f300);
    expect(() => waveform(Profile.fan, 'HDMI 2'), throwsArgumentError);
  });

  test('Sony commands only target private IPv4 addresses', () {
    for (final host in [
      '127.0.0.1',
      'example.com',
      '8.8.8.8',
      '172.32.0.1',
      '10.0.0.1:9000',
      '::1',
      '192.168.0.4/example',
    ]) {
      expect(privateHost(host), isFalse);
    }
    for (final host in ['192.168.1.90', '172.16.0.5', '10.0.0.1']) {
      expect(privateHost(host), isTrue);
    }
  });
  test('NEC TV command includes complementary bytes in wire order', () {
    final pattern = waveform(Profile.lg, 'Volume up');
    expect(pattern.length, 67);
    expect(pattern.take(8), [9000, 4500, 560, 560, 560, 560, 560, 1690]);
    for (int bit = 0; bit < 8; bit++) {
      expect(pattern[35 + bit * 2] + pattern[51 + bit * 2], 2250);
    }
    expect(() => waveform(Profile.lg, 'Unknown'), throwsArgumentError);
  });
  test('LG AC temperature, checksum and off command', () {
    expect(climateFrame(24, 5), 0x880095E);
    expect(() => climateFrame(15, 5), throwsRangeError);
    expect(() => climateFrame(31, 5), throwsRangeError);
    expect(waveform(Profile.ac, 'Off').length, 59);
    expect(waveform(Profile.ac, 'Off'), isNot(waveform(Profile.ac, 'Set')));
  });
  test(
    'guest limit preserves existing remotes and avoids duplicates',
    () async {
      final library = Library(preview: true);
      final a = Appliance(Profile.lg, 'TV', 'Lounge');
      await library.add(a);
      await expectLater(library.add(a), throwsA(isA<Failure>()));
      await library.add(Appliance(Profile.ac, 'AC', 'Lounge'));
      final third = Appliance(Profile.lg, 'TV', 'Bedroom');
      await expectLater(library.add(third), throwsA(isA<Failure>()));
      library.account.email = 'demo@example.invalid';
      await library.add(third);
      expect(library.devices, [a, isA<Appliance>(), third]);
    },
  );
}
