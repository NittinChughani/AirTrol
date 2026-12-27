import 'dart:io';
import 'package:airtrol/account.dart';
import 'package:airtrol/control.dart';
import 'package:airtrol/main.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

class FakeSessions extends MobileSessions {
  final paths = <String>[];
  bool expired = false, redirect = false;
  int drops = 0;
  final proof = 's' * 43;
  @override
  Future<Map> post(String path, {String? session, Map data = const {}}) async {
    paths.add(path);
    if (path == 'google') {
      expect(data, {'token': 'google-proof'});
      expect(session, isNull);
      if (redirect) return {'redirect': true, 'url': 'https://example.invalid/'};
      return {'token': proof};
    }
    expect(session, proof);
    if (expired) throw SessionExpired();
    if (drops-- > 0) throw const SocketException('offline');
    if (path == 'session') return {'email':'test@example.invalid', 'name':'Demo'};
    if (path == 'library') expect(data['action'], 'restore');
    return {'ok':true};
  }
}

class NativeAccount extends Account {
  NativeAccount(FakeSessions service) : super(mobile:service);
  @override
  bool get nativeGoogle => true;
  @override
  Future<String> chooseGoogleAccount() async => 'google-proof';
}

class Counter extends Control {
  int sends = 0;
  @override
  Future<void> send(Appliance d,String command,{int temp=24,int fan=5}) async {
    sends++;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({'library':'local'}));
  test('Google confirms one session, restores on restart and revokes on logout', () async {
    final api = FakeSessions();
    final account = NativeAccount(api);
    await Future.wait([account.google(),account.google()]);
    expect(api.paths, ['google','session']);
    expect(account.email,'test@example.invalid');
    expect(await vault.read(key: Account.sessionKey),'mobile:${api.proof}');
    final next = NativeAccount(api);
    await next.restore();
    expect(next.email,account.email);
    await next.rename('New name');
    expect(next.name,'New name');
    expect(await next.cloud('restore'), {'ok':true});
    await next.exit();
    expect(api.paths.last,'logout');
    expect(next.email,isNull);
    expect(await vault.read(key: Account.sessionKey),isNull);
    expect(await vault.read(key:'library'),'local');
  });
  test('Browser responses never masquerade as completed mobile sessions', () async {
    final account = NativeAccount(FakeSessions()..redirect=true);
    await expectLater(account.google(),throwsA(isA<Failure>()));
    expect(account.email,isNull);
    expect(account.signingIn,isFalse);
    expect(await vault.read(key:Account.sessionKey),isNull);
  });
  test('Network loss preserves the session, explicit expiry clears it', () async {
    final api = FakeSessions()..drops=1;
    final account = NativeAccount(api);
    await account.google();
    expect(api.paths,['google','session','session']);
    api.drops=2;
    await expectLater(account.restore(),throwsA(isA<SocketException>()));
    expect(await vault.read(key:Account.sessionKey),isNotNull);
    api.expired=true;
    await account.restore();
    expect(account.email,isNull);
    expect(await vault.read(key:Account.sessionKey),isNull);
  });
  testWidgets('Preview responds to quick keys without transmitting or editing', (t) async {
    final driver=Counter();
    final device=Appliance(Profile.lg,'TV','Living room',columns:2,shortcuts:['Power']);
    await t.pumpWidget(MaterialApp(home:remoteView(device,driver,Library(preview:true),preview:true)));
    await t.pumpAndSettle();
    expect(find.text('Edit keys'),findsNothing);
    await t.tap(find.text('Power'));
    await t.pumpAndSettle();
    expect(find.text('Preview · Power'), findsOneWidget);
    expect(driver.sends,0);
    expect(device.shortcuts,['Power']);
  });

  testWidgets('A favorite needs an explicit tap, sends once and gives tactile feedback', (t) async {
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final haptics = <String>[];
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') haptics.add(call.arguments);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform,null));
    final driver = Counter();
    final data = Library(preview:true);
    data.devices.add(Appliance(Profile.lg,'TV','Lounge',pinned:true,shortcuts:['Mute']));
    t.view.physicalSize = const Size(390,844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(AirTrol(data,control:driver));
    await t.pumpAndSettle();
    expect(driver.sends,0);
    await t.ensureVisible(find.text('Mute'));
    await t.pumpAndSettle();
    await t.tap(find.text('Mute'));
    await t.pumpAndSettle();
    expect(driver.sends,1);
    expect(haptics,contains('HapticFeedbackType.selectionClick'));
    expect(find.text('Sent by IR · Mute'),findsOneWidget);
  });

  testWidgets('Only a saved Bluetooth host gets one retry, with no replay or background retry', (t) async {
    const channel = MethodChannel('airtrol/pointer');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final calls = <String>[];
    messenger.setMockMethodCallHandler(channel,(call) async {
      if (call.method == 'devices') {
        return [{'id':'other','name':'Other'},{'id':'saved','name':'Studio PC'}];
      }
      if (call.method == 'connect') calls.add(call.arguments);
      if (call.method == 'input') calls.add('input');
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel,null));
    Future<void> state(bool connected) async {
      await messenger.handlePlatformMessage(channel.name,
          const StandardMethodCodec().encodeMethodCall(MethodCall('state',connected)), (_) {});
      await t.pump();
    }
    final device = Appliance(Profile.pointer,'Studio PC','Desk',address:'saved');
    await t.pumpWidget(MaterialApp(home:BluetoothPad(Library(preview:true),existing:device)));
    await t.pumpAndSettle();
    expect(calls,['saved']);
    await state(true);
    await state(false);
    await t.pump(const Duration(milliseconds: 1300));
    await state(false);
    await t.pump(const Duration(seconds: 3));
    expect(calls,['saved','saved']);
    await state(true);
    await state(false);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await t.pump(const Duration(seconds: 3));
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(calls,['saved','saved']);
  });
}
