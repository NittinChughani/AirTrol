import 'package:airtrol/account.dart';
import 'package:airtrol/control.dart';
import 'package:airtrol/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class DemoAccount extends Account {
  int attempts=0;
  @override
  Future<void> enter(String address,String password,bool create) async {
    throw const VerificationRequired();
  }
  @override
  Future<void> verify(String address,String code,String password) async {
    attempts++;
    if(code!='123456') throw const Failure('Incorrect code');
    email=address;
  }
}

void main() {
  test('Only verified email sessions can unlock an account',(){
    expect(Account.verified(null),isFalse);
    expect(Account.verified({'user':{'email':'demo@example.invalid'}}),isFalse);
    expect(Account.verified({'user':{'emailVerified':false,'email':'demo@example.invalid'}}),isFalse);
    expect(Account.verified({'user':{'emailVerified':true,'email':'demo@example.invalid'}}),isTrue);
  });
  test('Google callbacks are bound to the current attempt',(){
    const back='com.nittinchughani.airtrol://auth/return?state=abc&verifier=ok';
    expect(Account.checkReturn(back,'abc'),'ok');
    for(final link in [null,back.replaceAll('abc','wrong'),back.replaceAll('auth','other'),back.replaceFirst('return','favorite'),back.split('&').first]) {
      expect(()=>Account.checkReturn(link,'abc'),throwsA(isA<Failure>()));
    }
  });
  testWidgets('Code paste, retry and verified account return', (t) async {
    final account=DemoAccount();
    await t.pumpWidget(MaterialApp(home:Builder(builder:(c)=>TextButton(
      onPressed:()=> Navigator.push(c,MaterialPageRoute(builder:(_)=>SignIn(account))),
      child:const Text('Start')))));
    await t.tap(find.text('Start'));
    await t.pumpAndSettle();
    expect(find.text('Continue with Google'),findsOneWidget);
    await t.enterText(find.byType(TextField).first,'demo@example.invalid');
    await t.enterText(find.byType(TextField).last,'password');
    await t.ensureVisible(find.text('Create free account'));
    await t.tap(find.text('Create free account'));
    await t.pumpAndSettle();
    expect(account.email,isNull);
    expect(find.text('Check your email'),findsOneWidget);
    await t.enterText(find.byType(TextField),'54321');
    expect(account.attempts,0);
    await t.enterText(find.byType(TextField),'543210');
    await t.pumpAndSettle();
    expect(find.text('Incorrect code'),findsOneWidget);
    expect(account.email,isNull);
    await t.enterText(find.byType(TextField),'123 456');
    await t.pumpAndSettle();
    expect(account.email,'demo@example.invalid');
    expect(find.text('Start'),findsOneWidget);
    expect(account.attempts,2);
  });
  testWidgets('Empty Home, room library and routines are different screens', (t) async {
    final library=Library(preview:true);
    await t.pumpWidget(AirTrol(library));
    await t.pumpAndSettle();
    expect(find.byType(WelcomeRemote),findsOneWidget);
    expect(find.text('AirTrol'),findsOneWidget);
    await t.tap(find.text('Devices'));
    await t.pumpAndSettle();
    expect(find.byType(WelcomeRemote),findsNothing);
    expect(find.textContaining('grouped by room'),findsOneWidget);
    await t.tap(find.text('Routines'));
    await t.pumpAndSettle();
    expect(find.text('Build a sequence'),findsOneWidget);
    await t.tap(find.text('Profile'));
    await t.pumpAndSettle();
    expect(find.byTooltip('Add device'), findsNothing);
    await t.tap(find.text('Ceramic light theme'));
    await t.pump();
    await t.pump();
    await t.pump(const Duration(milliseconds: 135));
    expect(find.byKey(const ValueKey('theme-reveal')), findsOneWidget);
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('theme-reveal')), findsNothing);
    expect(library.light,isTrue);
    expect(find.text('Guest'),findsOneWidget);
    await t.tap(find.text('Home'));
    await t.pumpAndSettle();
    expect(find.byType(WelcomeRemote),findsOneWidget);
    expect(Theme.of(t.element(find.byType(WelcomeRemote))).brightness,Brightness.light);
  });
  test('Last used order is independent of favorites and excludes removed devices',() async {
    final library=Library(preview:true);
    final a=Appliance(Profile.lg,'Lounge','Room',pinned:true);
    final b=Appliance(Profile.fan,'Fan','Room');
    library.devices.addAll([a,b]);
    await library.remember(b);
    await library.remember(a);
    await library.remember(b);
    expect(library.recent,[b,a]);
    library.devices.remove(b);
    expect(library.recent,[a]);
  });
}
