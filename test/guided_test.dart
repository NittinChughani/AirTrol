import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:airtrol/main.dart';
import 'package:airtrol/catalog.dart';
import 'package:airtrol/control.dart';
import 'package:airtrol/account.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

class Driver extends Control {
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(CodeSet.load);
  test('12 visible categories keep hidden library entries readable', () {
    expect(categories.length, 12);
    expect(choices.where((x) => x.kind == 'TV').length, greaterThan(350));
    expect(
      choices.where((x) => x.kind == 'Projector').length,
      greaterThan(120),
    );
    expect(
      choices.where((x) => x.kind == 'Set-top box').length,
      greaterThan(150),
    );
    expect(
      choices
          .where((x) => x.kind == 'Camera')
          .map((e) => e.brand)
          .toSet()
          .length,
      greaterThanOrEqualTo(8),
    );
    expect(choices.any((v) => v.kind == 'Clock'), false);
    expect(CodeSet.all.values.any((e) => e.kind == 'Clock'), true);
  });
  test('Pronto decodes a two pulse shutter without the trailing gap', () {
    final (hz, p) = packet(pronto('0000 006D 0002 0000 0015 010F 0015 0ED8'));
    expect(hz, 38000);
    expect(p, [552, 7126, 552]);
    expect(
      () => pronto('0000 006D 0004 0000 0015 010F 0015 0ED8'),
      throwsFormatException,
    );
  });
  test('Touch controls and trial keys use available functions', () {
    expect(hasPad(['Menu', 'Power']), false);
    expect(hasPad(['Down', 'Right', 'Up', 'Left']), true);
    expect(swipeKey(const Offset(-32, 3)), 'Left');
    expect(swipeKey(const Offset(10, 45)), 'Down');
    expect(trialKeys('TV', ['Power', 'Volume up', 'Mute', 'Service']), [
      'Volume up',
      'Mute',
      'Power',
    ]);
    expect(trialKeys('Projector', ['Power', 'Menu']).first, 'Menu');
    expect(
      trialKeys('Air conditioner', ['Off', 'Cool · auto · 24']).first,
      'Cool · auto · 24',
    );
    expect(usKey('A'), (2, 4));
    expect(usKey('0'), (0, 39));
    expect(usKey('!'), (2, 30));
  });
  test('Bluetooth identifiers never enter cloud data', () {
    final d = Appliance(
      Profile.pointer,
      'Desktop',
      'Desk',
      address: '00:01:02:03:04:05',
    );
    expect(jsonEncode(portable(d)), isNot(contains(d.address)));
    expect(importRemote(portable(d)).reconnect, true);
  });
  testWidgets('Wrong codes never save and the manual path stays available', (
    t,
  ) async {
    final data = Library(preview: true);
    final driver = Driver();
    final options = [
      const Choice(Profile.lg, 'LG', ''),
      const Choice(Profile.sony, 'Sony', ''),
    ];
    await t.pumpWidget(
      MaterialApp(
        home: MatchView(
          brand: 'Test',
          kind: 'TV',
          items: options,
          ir: true,
          control: driver,
          library: data,
          onBack: () {},
          manual: () {},
          finish: (_) {},
          alternatives: [],
        ),
      ),
    );
    await t.pumpAndSettle();
    Future<void> tap(String label) async {
      final f = find.text(label);
      await t.ensureVisible(f);
      await t.tap(f);
      await t.pumpAndSettle();
    }

    expect(driver.sent, isEmpty);
    await tap('Volume up');
    await tap('No, try another');
    expect(find.text('Configuration 2 of 2'), findsOneWidget);
    await tap('Volume up');
    await tap('Yes, it worked');
    await tap('Mute');
    await tap('No, try another');
    expect(data.devices, isEmpty);
    expect(find.text('Choose a model manually'), findsOneWidget);
    await tap('Start again');
    expect(driver.sent.length, 3);
  });
  testWidgets(
    'A brand without a suggested action can still match without its model',
    (t) async {
      CodeSet? entry;
      for (final v in CodeSet.all.values.where(
        (e) => e.kind == 'Receiver' && e.brand == 'Classe Audio',
      )) {
        if (trialKeys(v.kind, (await v.commands()).keys.toList()).isEmpty) {
          entry = v;
          break;
        }
      }
      final v = entry!;
      final key = (await v.commands()).keys.first;
      final driver = Driver();
      await t.pumpWidget(
        MaterialApp(
          home: MatchView(
            brand: v.brand,
            kind: v.kind,
            items: [Choice(Profile.catalog, v.brand, '', v)],
            ir: true,
            control: driver,
            library: Library(preview: true),
            onBack: () {},
            manual: () {},
            finish: (_) {},
            alternatives: [],
          ),
        ),
      );
      await t.pumpAndSettle();
      Future<void> tap(String label) async {
        final f = find.text(label);
        await t.ensureVisible(f);
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await tap('Choose a test button');
      await tap(key);
      expect(driver.sent, isEmpty);
      await tap(key);
      expect(driver.sent, [key]);
      await tap('Yes, it worked');
      expect(find.text('Save remote'), findsOneWidget);
    },
  );
  testWidgets('Paired trackpad only sends input after host selection', (
    t,
  ) async {
    const channel = MethodChannel('airtrol/pointer');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final inputs = <List>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'devices') {
        return [
          {'id': 'demo', 'name': 'Studio PC'},
        ];
      }
      if (call.method == 'input') {
        inputs.add(call.arguments);
        return true;
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final data = Library(preview: true);
    if (const bool.fromEnvironment('CAPTURE')) {
      await t.runAsync(() async {
        final loader = FontLoader('Exo 2')
          ..addFont(rootBundle.load('assets/Exo2.ttf'));
        await loader.load();
        await (FontLoader(
          'MaterialIcons',
        )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
      });
    }
    await t.pumpWidget(AirTrol(data));
    await t.pumpAndSettle();
    final frame = GlobalKey();
    await t.pumpWidget(
      MaterialApp(
        home: RepaintBoundary(key: frame, child: BluetoothPad(data)),
        theme: ThemeData(
          brightness: Brightness.dark,
          fontFamily: 'Exo 2',
          scaffoldBackgroundColor: ink,
          colorScheme: ColorScheme.fromSeed(
            seedColor: red,
            brightness: Brightness.dark,
            primary: red,
            surface: const Color(0xff252521),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Show paired devices'));
    await t.pumpAndSettle();
    await t.tap(find.text('Studio PC'));
    await t.pumpAndSettle();
    expect(inputs, isEmpty);
    await messenger.handlePlatformMessage(
      channel.name,
      const StandardMethodCodec().encodeMethodCall(
        const MethodCall('state', true),
      ),
      (_) {},
    );
    await t.pumpAndSettle();
    if (const bool.fromEnvironment('CAPTURE')) {
      final box =
          frame.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await t.runAsync(() async {
        final image = await box.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        Directory('preview-output').createSync();
        File(
          'preview-output/trackpad.png',
        ).writeAsBytesSync(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }
    await t.tap(find.text('Left click'));
    await t.pumpAndSettle();
    expect(inputs, [
      [1, 1, 0, 0, 0],
      [1, 0, 0, 0, 0],
    ]);
    await t.drag(find.byType(SurfacePad), const Offset(48, 32));
    await t.pumpAndSettle();
    expect(inputs.length, greaterThan(2));
    await t.pump(const Duration(seconds: 13));
  });
}
