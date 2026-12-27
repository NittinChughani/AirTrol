import 'dart:convert';
import 'package:airtrol/account.dart';
import 'package:airtrol/control.dart';
import 'package:airtrol/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class CheckDriver extends Control {
  bool available = true;
  int transmissions = 0;
  @override
  Future<bool> emitter() async => available;
  @override
  Future<void> send(Appliance d, String command, {int temp = 24, int fan = 5}) async {
    transmissions++;
  }
}

class CancelGoogle extends Account {
  int browserCount = 0;
  @override
  bool get nativeGoogle => true;
  @override
  Future<void> google() async => throw const Failure('Google sign-in cancelled.');
  @override
  Future<void> googleBrowser() async {
    browserCount++;
    throw const Failure('Browser cancelled.');
  }
}

void main() {
  test('Templates are local and filter labels along with unsupported keys', () async {
    final data = Library(preview: true);
    final layout = LayoutTemplate('Evening', 'TV', 2,
        ['Mute', 'Volume up'], {'Mute': 'Quiet', 'Volume up': 'Louder'});
    await data.updateLayout(layout);
    final restored = LayoutTemplate.read(jsonDecode(jsonEncode(layout)));
    final next = restored.compatible(['Mute', 'Power']);
    expect(next.keys, ['Mute']);
    expect(next.aliases, {'Mute': 'Quiet'});
    expect(data.backup().containsKey('layouts'), isFalse);
    await data.updateLayout(next);
    expect(data.layouts.single.keys, ['Mute']);
    await data.updateLayout(next, remove: true);
    expect(data.layouts, isEmpty);
  });

  test('Room controls exclude mixed, missing and disconnected devices', () {
    final data = Library(preview: true);
    final tv = Appliance(Profile.lg, 'TV', 'Den');
    final fan = Appliance(Profile.fan, 'Fan', 'Bedroom');
    final other = Appliance(Profile.sony, 'Spare', 'Den');
    data.devices.addAll([tv, fan, other]);
    Routine scene(List<String> ids) => Routine('Movie', [
      for (final id in ids) (id: id, key: 'Power', pause: 0),
    ]);
    final local = scene([tv.id]);
    data.routines.addAll([local, scene([tv.id, fan.id]), scene(['gone']), scene([other.id])]);
    expect(data.inRoom('Den'), [local]);
    expect(data.inRoom('Bedroom'), isEmpty);
  });

  test('Brand matching promotes saved profiles without altering manual order', () {
    final data = Library(preview: true)..devices.add(Appliance(Profile.lg, 'TV', 'Den'));
    const choices = [Choice(Profile.sony, 'Sony', ''), Choice(Profile.lg, 'LG', '')];
    expect(prioritizeSaved(choices, data).first.profile, Profile.lg);
    expect(choices.first.profile, Profile.sony);
  });

  test('Checks reject missing or invalid endpoints before network access', () async {
    final drive = CheckDriver();
    for (final device in [
      Appliance(Profile.wled, 'Lamp', 'Den', address: 'example.org'),
      Appliance(Profile.sony, 'TV', 'Den'),
      Appliance(Profile.media, 'Box', 'Den', address: 'https://example.org',
        entity: 'remote.wrong', key: 'test'),
    ]) {
      await expectLater(drive.diagnose(device), throwsA(isA<Failure>()));
    }
    expect(drive.transmissions, 0);
  });

  testWidgets('Emitter checks and retry do not send remote commands', (t) async {
    final driver = CheckDriver()..available = false;
    await t.pumpWidget(MaterialApp(home: ConnectionCheck(
        Appliance(Profile.lg, 'TV', 'Den'), driver, null)));
    await t.tap(find.text('Run check'));
    await t.pumpAndSettle();
    expect(find.textContaining('No infrared'), findsOneWidget);
    driver.available = true;
    await t.tap(find.text('Check again'));
    await t.pumpAndSettle();
    expect(find.textContaining('Emitter detected'), findsOneWidget);
    expect(driver.transmissions, 0);
  });

  testWidgets('Two fingers right-click once, scrolling never clicks', (t) async {
    int left = 0, right = 0;
    await t.pumpWidget(MaterialApp(home: Scaffold(body: SurfacePad(
      pointer: true, onMove: (_, two) {}, label: 'Pad',
      onTap: () => left++, onSecondaryTap: () => right++,
    ))));
    final center = t.getCenter(find.byType(SurfacePad));
    expect(t.getRect(find.byType(SurfacePad)).contains(center + const Offset(60, 0)), isTrue);
    for (final scroll in [false, true]) {
      final first = await t.startGesture(center, pointer: 1);
      final second = await t.startGesture(center + const Offset(60, 0), pointer: 2);
      if (scroll) await second.moveBy(const Offset(0, 80));
      await second.up();
      await first.up();
      await t.pumpAndSettle();
    }
    expect(right, 1);
    expect(left, 0);
    await t.tap(find.byType(SurfacePad));
    await t.pumpAndSettle();
    expect(left, 1);
  });

  testWidgets('Cancelling account selection never launches a browser automatically', (t) async {
    final account = CancelGoogle();
    await t.pumpWidget(MaterialApp(home: SignIn(account)));
    await t.tap(find.text('Continue with Google'));
    await t.pumpAndSettle();
    expect(account.browserCount, 0);
    expect(account.email, isNull);
    expect(find.text('Use Google in browser'), findsNothing);
    await t.tap(find.text('Continue with Google'));
    await t.pumpAndSettle();
    expect(account.browserCount, 0);
  });
}
