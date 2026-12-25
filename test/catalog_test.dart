import 'package:airtrol/catalog.dart';
import 'package:airtrol/control.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'Every indexed command decodes within the Android transmitter limits',
    () async {
      await CodeSet.load();
      expect(CodeSet.all.length, greaterThanOrEqualTo(653));
      expect(
        CodeSet.all.values.map((e) => e.brand).toSet().length,
        greaterThanOrEqualTo(267),
      );
      final labels = <String>{};
      for (final entry in CodeSet.all.values) {
        expect(
          labels.add('${entry.kind} ${entry.label}'),
          isTrue,
          reason: entry.id,
        );
        final commands = await entry.commands();
        expect(commands.length, entry.count);
        for (final pair in commands.entries) {
          try {
            final (hz, times) = packet(pair.value);
            if (hz < 30000 ||
                hz > 56000 ||
                times.length < 3 ||
                times.length > 2047 ||
                times.any((x) => x <= 0 || x > 150000) ||
                times.reduce((a, b) => a + b) >= 1500000) {
              fail('Invalid carrier or timing');
            }
          } catch (e) {
            fail('${entry.id} ${pair.key} $e');
          }
        }
      }
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
  test('Legacy remotes and custom shortcuts survive migration', () {
    final old = Appliance(Profile.lg, 'TV', 'Lounge').toJson()
      ..remove('codeId')
      ..remove('shortcuts');
    expect(Appliance.read(old).shortcuts, isEmpty);
    final d = Appliance(
      Profile.catalog,
      'TV',
      'Room',
      codeId: 'a',
      shortcuts: ['Volume'],
    );
    expect(Appliance.read(d.toJson()).toJson(), d.toJson());
  });
}
