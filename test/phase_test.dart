import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:airtrol/control.dart';
import 'package:airtrol/account.dart';
import 'package:airtrol/main.dart';
import 'package:airtrol/catalog.dart';
import 'package:material_ui/material_ui.dart';

class Recorder extends Control {
  final sent = <String>[];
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

class Memory extends Library {
  Memory() : super(preview: true);
  @override
  Future<void> load() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(CodeSet.load);
  test(
    'Backup excludes network credentials and preserves local tokens on merge',
    () async {
      final a = Library(preview: true);
      final d = Appliance(
        Profile.media,
        'Radio',
        'Kitchen',
        address: 'https://test.invalid',
        entity: 'media_player.private',
        key: 'secret',
        columns: 2,
        shortcuts: ['On'],
        aliases: {'On': 'Start'},
      );
      a.devices.add(d);
      a.routines.add(Routine('Start radio', [(id: d.id, key: 'On', pause: 1)]));
      final json = jsonEncode(a.backup());
      expect(json, isNot(contains('"key":')));
      for (final v in ['secret', 'private', 'test.invalid', 'address']) {
        expect(json, isNot(contains(v)));
      }
      final other = Library(preview: true);
      await other.merge(jsonDecode(json));
      expect(other.devices.single.reconnect, isTrue);
      expect(other.routines.single.steps.single.key, 'On');
      expect(other.devices.single.aliases['On'], 'Start');
      await a.merge(jsonDecode(json));
      expect(a.devices.single.key, 'secret');
      expect(a.devices.single.entity, 'media_player.private');
    },
  );
  test(
    'One-time copies use original labels and leave the launcher alone',
    () async {
      final lib = Library(preview: true);
      final d = Appliance(
        Profile.lg,
        'TV',
        'Home',
        pinned: true,
        aliases: {'Power': 'Mute'},
      );
      await lib.merge({
        'devices': [portable(d)],
      }, shared: true);
      expect(lib.devices.single.aliases, isEmpty);
      expect(lib.devices.single.pinned, isFalse);
      expect(
        () => Routine.read({
          'name': 'Bad',
          'steps': [
            {'id': d.id, 'key': 'Power', 'pause': 11},
          ],
        }),
        throwsA(isA<Failure>()),
      );
    },
  );
  test('Shared profiles cannot supply a destination or a token', () async {
    final v = portable(Appliance(Profile.sony, 'TV', 'Studio'))
      ..addAll({'key': 'foreign', 'address': '192.168.0.1'});
    final device = importRemote(v);
    expect(device.reconnect, isTrue);
    expect(device.key, isEmpty);
    expect(
      () => importRemote({...v, 'id': 'invalid'}),
      throwsA(isA<Failure>()),
    );
  });
  test('Preflight and cancellation prevent unintended commands', () async {
    final a = Library(preview: true);
    final d = Appliance(Profile.lg, 'TV', 'Studio');
    a.devices.add(d);
    final r = Recorder();
    final plan = Routine('TV', [
      (id: d.id, key: 'Power', pause: 0),
      (id: d.id, key: 'Mute', pause: 0),
    ]);
    await Routine.read(plan.json()).run(a, r, () => r.sent.isNotEmpty);
    expect(r.sent, ['Power']);
    plan.steps.add((id: 'missing', key: 'On', pause: 0));
    await expectLater(plan.run(a, r, () => false), throwsA(isA<Failure>()));
    expect(r.sent, ['Power']);
  });
  test('Home Assistant rejects unsafe server addresses and malformed keys', () {
    for (final a in [
      'http://example.org',
      'https://token@example.org',
      'https://example.org/a',
      'https://example.org?a=1',
    ]) {
      expect(
        () => homeEndpoint(a, 'remote/send_command'),
        throwsA(isA<Failure>()),
      );
    }
    expect(
      homeEndpoint('https://house.example:8123', 'light/turn_on').path,
      '/api/services/light/turn_on',
    );
    expect(validLearned('b64:x'), isFalse);
  });
  test('38 kHz Broadlink conversion keeps pulse timings within a tick', () {
    final encoded = broadlink('r38000,9000,4500,560,560,560,1690,560');
    final (hz, pulses) = packet('b${encoded.substring(4)}');
    expect(hz, 38000);
    expect(pulses.length, 7);
    expect(pulses.first, closeTo(9000, 16));
  });
  testWidgets('Launch clears in 1.85 seconds with ready local data', (t) async {
    await t.pumpWidget(
      MaterialApp(home: Boot(Memory(), const Text('Ready'), onReady: () {})),
    );
    await t.pump();
    expect(find.byType(Launch), findsOneWidget);
    await t.pump(const Duration(milliseconds: 220));
    final early = t.widget<Launch>(find.byType(Launch)).progress;
    expect(early, inExclusiveRange(0.0, .4));
    await t.pump(const Duration(milliseconds: 620));
    expect(t.widget<Launch>(find.byType(Launch)).progress, greaterThan(early));
    await t.pump(const Duration(milliseconds: 1009));
    expect(find.byType(Launch), findsOneWidget);
    await t.pump(const Duration(milliseconds: 1));
    expect(find.byType(Launch), findsNothing);
    expect(find.text('Ready'), findsOneWidget);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump(const Duration(milliseconds: 120));
    expect(find.byType(Launch), findsNothing);
    expect(find.text('Ready'), findsOneWidget);
  });
  testWidgets('Reduced motion skips the logo animation', (t) async {
    await t.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Boot(Memory(), const Text('Ready'), onReady: () {}),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byType(Launch), findsNothing);
    expect(find.text('Ready'), findsOneWidget);
  });
}
