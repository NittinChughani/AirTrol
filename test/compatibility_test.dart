import 'package:airtrol/account.dart';
import 'package:airtrol/catalog.dart';
import 'package:airtrol/control.dart';
import 'package:airtrol/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class TestSet extends CodeSet {
  TestSet(String id, this.values)
    : super([id, 'TV', 'LG', id, 0, 0, 0, values.length]);
  final Map<String, String> values;
  @override
  Future<Map<String, String>> commands() async => values;
}

class TestDriver extends Control {
  final sent = <String>[];
  @override
  Future<bool> emitter() async => true;
  @override
  Future<void> send(
    Appliance d,
    String command, {
    int temp = 24,
    int fan = 5,
  }) async {
    sent.add(command);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(CodeSet.load);
  test(
    'Odd learned signals keep their terminal mark and reject malformed counts',
    () {
      expect(packet(pronto('0000 006d 0001 0000 0015 010f 0015')).$2, [
        552,
        7126,
        552,
      ]);
      expect(
        () => pronto('0000 006d 0003 0000 0015 010f 0015'),
        throwsFormatException,
      );
    },
  );
  test(
    'Controller captures contain real timings and related codes stay in category',
    () async {
      final map = await CodeSet.all['s/climate/4180']!.commands();
      expect(packet(map['Off']!).$2.take(2), [8953, 4527]);
      final lg = await CodeSet.all['s/climate/4060']!.commands();
      expect(packet(lg['Off']!).$2.take(2), [8640, 4140]);
      final related = await CodeSet.related('TV', 'LG');
      expect(related, isNotEmpty);
      for (final key in related) {
        expect(CodeSet.all[key]!.kind, 'TV');
        expect(CodeSet.all[key]!.brand, isNot('LG'));
      }
    },
  );
  testWidgets(
    'Matching keeps alternate models and asks before sending reports',
    (t) async {
      final driver = TestDriver();
      final library = Library(preview: true);
      final items = [
        for (final id in ['A', 'B'])
          Choice(
            Profile.catalog,
            'LG',
            '',
            TestSet(id, {'Volume up': 'v', 'Mute': 'm', 'Menu': id}),
          ),
      ];
      await t.pumpWidget(
        MaterialApp(
          home: MatchView(
            kind: 'TV',
            brand: 'LG',
            items: items,
            wider: const [Choice(Profile.lg, 'Other', '')],
            ir: true,
            control: driver,
            library: library,
            onBack: () {},
            manual: () {},
            finish: (_) {},
            alternatives: const [],
          ),
        ),
      );
      await t.pumpAndSettle();
      Future<void> tap(String label) async {
        final f = find.text(label);
        if (f.evaluate().isEmpty) {
          await t.scrollUntilVisible(
            f,
            180,
            scrollable: find.byType(Scrollable).first,
          );
        }
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await tap('Skip configuration');
      expect(find.text('Configuration 2 of 2'), findsOneWidget);
      await tap('Check IR transmitter');
      expect(find.textContaining('Emitter detected'), findsOneWidget);
      await tap('Done');
      expect(driver.sent, isEmpty);
      await tap('Volume up');
      await tap('No, try another');
      await tap('Report a compatibility issue');
      expect(find.textContaining('TV · LG · Phone · No match'), findsOneWidget);
      await tap('Cancel');
      await tap('Try universal codes');
      expect(find.textContaining('Universal search'), findsOneWidget);
      expect(driver.sent, ['Volume up']);
      expect(library.devices, isEmpty);
    },
  );
}
