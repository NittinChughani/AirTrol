import 'dart:io';
import 'dart:ui' as ui;
import 'package:airtrol/account.dart';
import 'package:airtrol/control.dart';
import 'package:airtrol/main.dart';
import 'package:airtrol/catalog.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class Fake extends Control {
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

class PreviewLibrary extends Library {
  PreviewLibrary() : super(preview: true);
  @override
  Future<void> load() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await CodeSet.load();
    await CodeSet.all.values
        .firstWhere((e) => e.model == 'BN59-01330C')
        .commands();
    await (FontLoader(
      'Exo 2',
    )..addFont(rootBundle.load('assets/Exo2.ttf'))).load();
    final dir = Platform.environment['FLUTTER_ROOT'];
    final font = FontLoader('Roboto');
    for (final style in ['Regular', 'Medium', 'Bold', 'Light']) {
      final file = File(
        '$dir/bin/cache/artifacts/material_fonts/Roboto-$style.ttf',
      );
      font.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
    }
    await font.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });
  testWidgets('Capture the actual launch frames', (t) async {
    if (!const bool.fromEnvironment('CAPTURE')) return;
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final key = GlobalKey();
    final data = PreviewLibrary();
    await t.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            fontFamily: 'Exo 2',
            scaffoldBackgroundColor: ink,
            brightness: Brightness.dark,
          ),
          home: Boot(data, AirTrol(data), onReady: () {}),
        ),
      ),
    );
    await t.pump();
    for (int i = 0; i <= 36; i++) {
      if (i > 0) await t.pump(const Duration(microseconds: 41667));
      final box =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await t.runAsync(() async {
        final image = await box.toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        Directory('build/launch').createSync(recursive: true);
        File(
          'build/launch/$i.png',
        ).writeAsBytesSync(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }
    await t.pumpAndSettle();
    expect(find.text('Add a device'), findsOneWidget);
  });
  testWidgets(
    'Add, verify and control a remote, switch rooms and request a free account',
    (t) async {
      final l = Library(preview: true);
      final driver = Fake();
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final frame = GlobalKey();
      await t.pumpWidget(
        RepaintBoundary(
          key: frame,
          child: AirTrol(l, control: driver),
        ),
      );
      Future<void> snap(String name) async {
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        if (!const bool.fromEnvironment('CAPTURE')) return;
        final box =
            frame.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        await t.runAsync(() async {
          final image = await box.toImage(pixelRatio: 2);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          Directory('preview-output').createSync();
          File(
            'preview-output/$name.png',
          ).writeAsBytesSync(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }

      Future<void> tap(Finder finder) async {
        await t.ensureVisible(finder);
        await t.tap(finder);
        await t.pumpAndSettle();
      }

      Future<void> searchRemote(String query) async {
        await t.enterText(find.byType(TextField).first, query);
        await t.pumpAndSettle();
      }

      await snap('start');
      await tap(find.text('Add a device'));
      await snap('models');
      expect(find.byType(TextField), findsNothing);
      await tap(find.text('TV'));
      await snap('brands');
      await t.scrollUntilVisible(
        find.widgetWithText(ListTile, 'LG'),
        210,
        scrollable: find.byType(Scrollable).first,
      );
      await tap(find.widgetWithText(ListTile, 'LG'));
      await snap('matching');
      await tap(find.text('Volume up'));
      await tap(find.text('Yes, it worked'));
      await tap(find.text('Mute'));
      await tap(find.text('Yes, it worked'));
      await snap('matched');
      await t.enterText(find.byType(TextField).first, 'Lounge TV');
      await tap(find.text('Save remote'));
      await snap('television');
      await tap(find.text('OK'));
      expect(driver.sent, ['Volume up', 'Mute', 'OK']);
      await tap(find.byTooltip('Swipe pad'));
      await snap('swipe');
      await t.drag(find.byType(SurfacePad), const Offset(90, 0));
      await t.pumpAndSettle();
      expect(driver.sent.last, 'Right');
      await t.pageBack();
      await t.pumpAndSettle();
      await t.pageBack();
      await t.pumpAndSettle();
      await tap(find.text('Devices'));
      await tap(find.byTooltip('Add device'));
      await tap(find.text('Air conditioner'));
      await searchRemote('LG');
      await tap(find.widgetWithText(ListTile, 'LG'));
      await tap(find.text('Choose a model manually'));
      await tap(find.widgetWithText(ListTile, 'LG AC').first);
      await t.enterText(find.byType(TextField).first, 'Bedroom AC');
      await t.enterText(find.byType(TextField).last, 'Bedroom');
      await tap(find.text('Test cooling at 24°C'));
      await tap(find.text('Yes'));
      await tap(find.text('Save remote'));
      await snap('climate');
      await tap(find.byTooltip('Warmer'));
      await tap(find.text('Send 25°C · Cool'));
      expect(driver.sent.last, 'Set');
      await t.pageBack();
      await t.pumpAndSettle();
      await snap('home');
      expect(find.byTooltip('Add device'), findsNothing);
      await tap(find.text('Devices'));
      await tap(find.text('All rooms'));
      await snap('devices');
      expect(find.byTooltip('Add device'), findsOneWidget);
      await tap(find.text('Home'));
      await tap(find.text('Devices'));
      await tap(find.byTooltip('Add device'));
      await snap('account');
      expect(find.text('Create free account'), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      await tap(find.text('Profile'));
      await snap('profile');
      await tap(find.text('Ceramic light theme'));
      await tap(find.text('Home'));
      await snap('ceramic');
      await tap(find.text('Open remote'));
      await snap('light');
      await t.pageBack();
      await t.pumpAndSettle();
      await tap(find.text('Profile'));
      await tap(find.text('Ceramic light theme'));
      l.account.email = 'sample@example.invalid';
      for (final p in [Profile.fan, Profile.projector]) {
        await tap(find.text('Devices'));
        await tap(find.byTooltip('Add device'));
        await tap(find.text(p.kind));
        final brand = p.label.split(' ').first;
        await searchRemote(brand);
        await tap(find.widgetWithText(ListTile, brand));
        await tap(find.text('Choose a model manually'));
        await tap(find.widgetWithText(ListTile, p.label).first);
        await tap(find.text(p == Profile.fan ? 'Test fan light' : 'Test menu'));
        await tap(find.text('Yes'));
        await tap(find.text('Save remote'));
        await snap(p.name);
        await tap(find.text(p == Profile.fan ? 'Boost' : 'HDMI 1'));
        expect(driver.sent.last, p == Profile.fan ? 'Boost' : 'HDMI 1');
        await t.pageBack();
        await t.pumpAndSettle();
      }
      await tap(find.text('Devices'));
      await tap(find.byTooltip('Add device'));
      await tap(find.text('TV'));
      await searchRemote('Samsung');
      await tap(find.widgetWithText(ListTile, 'Samsung'));
      await tap(find.text('Choose a model manually'));
      await snap('samsung');
      await searchRemote('BN5901330C');
      await tap(find.text('BN59-01330C'));
      await tap(find.text('Choose a test command'));
      await tap(find.text('Up'));
      await tap(find.text('Test Up'));
      await tap(find.text('No'));
      expect(find.text('Save remote'), findsNothing);
      await tap(find.text('Test Up'));
      await tap(find.text('Yes'));
      await tap(find.text('Save remote'));
      await tap(find.text('Edit keys'));
      final before = driver.sent.length;
      await tap(find.text('Home'));
      await tap(find.text('Done'));
      expect(driver.sent.length, before);
      expect(l.devices.last.shortcuts, ['Home']);
      await snap('keypad');
      await tap(find.text('Home'));
      expect(driver.sent.last, 'Home');
      await t.pageBack();
      await t.pumpAndSettle();
      await tap(find.text('Devices'));
      await tap(find.text('All rooms'));
      await tap(find.byTooltip('Manage Lounge TV'));
      await tap(find.text('Customize remote'));
      await tap(find.text('Add quick key'));
      await tap(find.text('Mute'));
      await tap(find.text('Add quick key'));
      await tap(find.text('Power'));
      await tap(find.byTooltip('Move up').last);
      await snap('layout');
      await tap(find.text('Save layout'));
      expect(l.devices.first.shortcuts, ['Power', 'Mute']);
      await tap(find.text('Profile'));
      await tap(find.text('Sync and sharing'));
      await snap('sync');
      await t.pageBack();
      await t.pumpAndSettle();
      await tap(find.text('Devices'));
      await tap(find.text('Routines'));
      await tap(find.text('New routine'));
      await t.enterText(find.byType(TextFormField), 'Movie night');
      await tap(find.text('Lounge TV'));
      await tap(find.text('Power'));
      await tap(find.text('Lounge TV').last);
      await tap(find.text('Volume up'));
      await tap(find.text('Save routine'));
      await snap('routines');
      await tap(find.byTooltip('Run routine'));
      await tap(find.text('Confirm'));
      await t.pump(const Duration(seconds: 2));
      await t.pumpAndSettle();
      expect(driver.sent.last, 'Volume up');
      await tap(find.text('Devices'));
      await tap(find.text('Lounge TV'));
      t.view.physicalSize = const Size(320, 640);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    },
  );
}
