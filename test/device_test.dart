import 'dart:convert';
import 'package:airtrol/account.dart';
import 'package:airtrol/control.dart';
import 'package:airtrol/main.dart';
import 'package:airtrol/catalog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class NoEmitter extends Control {
  @override
  Future<bool> emitter() async => false;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(CodeSet.load);
  test('Discovery only lists private replies for Sony IRCC', () {
    const reply = 'HTTP/1.1 200 OK\r\nST: $sonyService\r\n';
    expect(isSonyReply('192.168.1.10', reply), isTrue);
    expect(isSonyReply('8.8.8.8', reply), isFalse);
    expect(
      isSonyReply('192.168.1.10', reply.replaceAll(sonyService, 'ssdp:all')),
      isFalse,
    );
  });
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
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add a device'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No infrared emitter'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.text('TV'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Sony');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Sony'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sony BRAVIA'));
    await tester.pumpAndSettle();
    expect(find.text('TV local IPv4 address'), findsOneWidget);
  });
}
