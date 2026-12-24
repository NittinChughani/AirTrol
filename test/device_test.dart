import 'dart:convert';
import 'package:airtrol/account.dart';
import 'package:airtrol/control.dart';
import 'package:airtrol/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class NoEmitter extends Control {
  @override
  Future<bool> emitter() async => false;
}

void main() {
  test('Stored devices retain their room, favorite and connection', () {
    final a = Appliance(
      Profile.sony,
      'Display',
      'Studio',
      address: '192.168.1.50',
      key: 'fixture',
      pinned: true,
    );
    final copy = Appliance.read(jsonDecode(jsonEncode(a)));
    expect(copy.toJson(), equals(a.toJson()));
  });
  test('No infrared command is sent without an emitter', () async {
    await expectLater(
      NoEmitter().send(Appliance(Profile.ac, 'AC', 'Office'), 'Set'),
      throwsA(isA<Failure>()),
    );
  });
  testWidgets('Phones without infrared can still add a Wi-Fi TV', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      AirTrol(Library(preview: true), control: NoEmitter()),
    );
    await tester.tap(find.byTooltip('Add device'));
    await tester.pumpAndSettle();
    final tiles = tester.widgetList<ListTile>(find.byType(ListTile)).toList();
    expect(tiles.first.enabled, isTrue);
    expect(tiles.skip(1).every((tile) => !tile.enabled), isTrue);
    await tester.tap(find.text('Sony BRAVIA'));
    await tester.pumpAndSettle();
    expect(find.text('TV local IPv4 address'), findsOneWidget);
  });
}
