import 'dart:async';
import 'dart:convert';
import 'package:google_sign_in/google_sign_in.dart';
import 'dart:io';
import 'dart:math' show Random;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'control.dart';
import 'package:flutter/services.dart';
import 'catalog.dart';

const vault = FlutterSecureStorage();

class VerificationRequired implements Exception {
  const VerificationRequired();
}

class SessionExpired implements Exception {}

class MobileSessions {
  static const host =
      'br-late-grass-bisuhryh-mobile.compute.c-5.ap-southeast-1.aws.neon.tech';

  Future<Map> post(String path, {String? session, Map data = const {}}) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 7);
    try {
      final request = await client.postUrl(Uri.https(host, '/$path'));
      request.followRedirects = false;
      request.headers.contentType = ContentType.json;
      if (session != null) {
        request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $session');
      }
      request.add(utf8.encode(jsonEncode(data)));
      final reply = await request.close().timeout(const Duration(seconds: 16));
      if (reply.statusCode == 429) {
        throw const Failure('Too many attempts. Try again later.');
      }
      if (reply.statusCode >= 500) throw const SocketException('Service unavailable');
      final raw = await reply.transform(utf8.decoder).join().timeout(const Duration(seconds: 8));
      final json = jsonDecode(raw);
      if (json is! Map) throw const FormatException();
      if (reply.statusCode == 401 && session != null && json['error'] == 'SESSION') {
        throw SessionExpired();
      }
      if (reply.statusCode != 200) {
        throw Failure(switch (json['error']) {
          'GOOGLE_TOKEN' => 'Google could not verify this sign-in. Choose your account again.',
          'UNVERIFIED' => 'Verify your email with Google before continuing.',
          'INVALID_NAME' => 'Use a name with 1 to 60 characters.',
          _ => 'Could not complete this request. Check the details and try again.',
        });
      }
      return json;
    } finally {
      client.close(force: true);
    }
  }
}

class Account {
  final MobileSessions _mobile;
  Account({MobileSessions? mobile}) : _mobile = mobile ?? MobileSessions();
  static const _prefix = 'mobile:';
  bool _authenticating = false;
  bool get signingIn => _authenticating;

  Future<Map> _profile(String token) async {
    for (var attempt = 0; ; attempt++) {
      try {
        final info = await _mobile.post('session', session: token);
        if (info['email'] is! String || (info['email'] as String).isEmpty ||
            info['name'] is! String) {
          throw const Failure('AirTrol could not confirm your account.');
        }
        return info;
      } catch (e) {
        if (attempt > 0 || (e is! IOException && e is! TimeoutException)) rethrow;
        await Future<void>.delayed(const Duration(milliseconds: 350));
      }
    }
  }

  void _useProfile(Map info) {
    email = info['email'];
    name = info['name'];
    _jwt = null;
  }

  Future<Map> _authorized(String stored, String path, Map data) async {
    final current = _revision;
    try {
      return await _mobile.post(path, session: stored.substring(_prefix.length), data: data);
    } on SessionExpired {
      await _forget(current);
      throw const Failure('Your session expired. Sign in to continue.');
    }
  }

  Future<void> _forget(int current) async {
    if (current != _revision) return;
    _revision++;
    email = name = _jwt = null;
    await vault.delete(key: sessionKey);
  }

  static const origin = 'https://br-late-grass-bisuhryh-google.compute.c-5.ap-southeast-1.aws.neon.tech';
  static const _browser = MethodChannel('airtrol/signin');
  static const _token = '__Secure-neon-auth.session_token';
  static const _challenge = '__Secure-neon-auth.session_challenge';
  static const _legacyChallenge = '__Secure-neon-auth.session_challange';
  int _revision = 0;
  static const endpoint =
      'https://ep-cool-block-bi7jeond.neonauth.c-5.ap-southeast-1.aws.neon.tech/neondb/auth';
  String? email, name, _jwt;
  Future<void> rename(String value) async {
    final cookie = await vault.read(key: sessionKey);
    if (cookie == null) throw const Failure('Sign in again.');
    if (cookie.startsWith(_prefix)) {
      await _authorized(cookie,'name',{'name':value});
    } else {
      await _call('update-user', data: {'name': value}, cookie: cookie);
    }
    name = value;
  }

  Future<Map> cloud(String action, {Map? payload, String? invitation}) async {
    final saved = await vault.read(key: sessionKey);
    if (saved != null && saved.startsWith(_prefix)) {
      return _authorized(saved,'library',{
        'action': action, 'payload': ?payload, 'invitation': ?invitation,
      });
    }
    _jwt = null;
    await restore();
    if (email == null || _jwt == null) {
      throw const Failure('Sign in again to sync.');
    }
    final result = await requestJson(
      Uri.parse(
        'https://ep-cool-block-bi7jeond.apirest.c-5.ap-southeast-1.aws.neon.tech/neondb/rest/v1/rpc/airtrol_library',
      ),
      token: _jwt,
      payload: {
        'action': action,
        'payload': ?payload,
        'invitation': ?invitation,
      },
      timeout: const Duration(seconds: 16),
    );
    if (result is! Map) {
      throw const Failure('Check your account and try again.');
    }
    return result;
  }

  static const sessionKey = 'session';
  Future<Map?> _call(String path, {Map? data, String? cookie,
      String? verifier, void Function(List<Cookie>)? capture}) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
    try {
      final request = await client.openUrl(
        data == null ? 'GET' : 'POST',
        Uri.parse('$endpoint/$path').replace(queryParameters: verifier == null
          ? null : {'neon_auth_session_verifier': verifier}),
      );
      request.followRedirects = false;
      request.headers.set('Origin', origin);
      if (cookie != null) request.headers.set(HttpHeaders.cookieHeader, cookie);
      if (data != null) {
        request.headers.contentType = ContentType.json;
        request.write(jsonEncode(data));
      }
      final response = await request.close().timeout(
        const Duration(seconds: 12),
      );
      final raw = await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 6));
      if (response.statusCode == 429) {
        throw const Failure('Too many attempts. Try again later.');
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        if (path == 'get-session' && response.statusCode == 401) return null;
        final info = _errorCode(raw);
        if (path == 'sign-in/email' && info == 'EMAIL_NOT_VERIFIED') {
          throw const VerificationRequired();
        }
        if (path.startsWith('email-otp/')) {
          throw Failure(path.endsWith('verify-email')
            ? 'That code is invalid or expired. Try again or request a new code.'
            : 'Could not send a new code. Try again later.');
        }
        if (path == 'sign-in/social' || verifier != null) {
          throw const Failure('Google sign-in expired. Please start again.');
        }
        throw Failure(path == 'sign-up/email'
          ? 'Could not create account. Check the email or try signing in.'
          : 'Check your email and password.');
      }
      capture?.call(response.cookies);
      if (path == 'sign-out' || path == 'update-user') return null;
      final body = raw.isEmpty ? null : jsonDecode(raw) as Map?;
      if (path == 'get-session') {
        return {...?body, '_jwt':response.headers.value('set-auth-jwt')};
      }
      return body;
    } finally {
      client.close(force: true);
    }
  }

  String? _errorCode(String raw) {
    try { return jsonDecode(raw)['code'] as String?; } catch (_) { return null; }
  }
  static bool verified(Map? session) =>
    session?['user']?['emailVerified'] == true && session?['user']?['email'] is String;

  void _apply(Map session) {
    email = session['user']['email'];
    name = session['user']['name'];
    _jwt = session['_jwt'];
  }

  Future<void> restore() async {
    final current = _revision;
    final cookie = await vault.read(key: sessionKey);
    if (cookie == null || current != _revision) return;
    if (cookie.startsWith(_prefix)) {
      try {
        final info = await _profile(cookie.substring(_prefix.length));
        if (current == _revision) _useProfile(info);
      } on SessionExpired {
        await _forget(current);
      }
      return;
    }
    final result = await _call('get-session', cookie: cookie);
    if (current != _revision) return;
    if (verified(result)) {
      _apply(result!);
    } else {
      await _forget(current);
    }
  }

  static String _join(List<Cookie> cookies, Set<String> names) =>
    cookies.where((c) => names.contains(c.name) && c.value.isNotEmpty)
      .map((c) => '${c.name}=${c.value}').join('; ');

  Future<void> _accept(List<Cookie> cookies) async {
    final session = _join(cookies, {_token});
    if (session.isEmpty) throw const Failure('The sign-in service did not return a session. Try again later.');
    final user = await _call('get-session', cookie:session);
    if (!verified(user)) throw const Failure('Verify your email before signing in.');
    _revision++;
    await vault.write(key:sessionKey,value:session);
    _apply(user!);
  }

  Future<void> enter(String address, String password, bool create) async {
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(address) ||
        password.length < 8) {
      throw const Failure('Enter an email and a password with at least 8 characters.');
    }
    final cookies = <Cookie>[];
    await _call(create ? 'sign-up/email' : 'sign-in/email',data:{
      'email':address,'password':password,
      if (create) 'name':address.split('@').first,
    },capture:cookies.addAll);
    if (create) throw const VerificationRequired();
    await _accept(cookies);
  }

  Future<void> resend(String address) async {
    await _call('email-otp/send-verification-otp',
      data:{'email':address,'type':'email-verification'});
  }

  Future<void> verify(String address,String code,String password) async {
    if (!RegExp(r'^\d{6}$').hasMatch(code)) throw const Failure('Enter all six digits.');
    final cookies=<Cookie>[];
    await _call('email-otp/verify-email',data:{'email':address,'otp':code},
      capture:cookies.addAll);
    if (_join(cookies,{_token}).isEmpty) {
      await enter(address,password,false);
    } else {
      await _accept(cookies);
    }
  }

  static String checkReturn(String? url,String state) {
    final back = Uri.tryParse(url ?? '');
    if (back == null || back.scheme != 'com.nittinchughani.airtrol' ||
        back.authority != 'auth' || back.path != '/return' ||
        back.queryParameters['state'] != state ||
        (back.queryParameters['verifier'] ?? '').isEmpty) {
      throw const Failure('Google sign-in cancelled or expired.');
    }
    return back.queryParameters['verifier']!;
  }

  static const serverClient = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');
  static const iosClient = String.fromEnvironment('GOOGLE_IOS_CLIENT_ID');
  static Future<void>? _initializing;
  bool get nativeGoogle => serverClient.isNotEmpty &&
      (Platform.isAndroid || (Platform.isIOS && iosClient.isNotEmpty));

  Future<void> google() async {
    if (!nativeGoogle) return googleBrowser();
    if (_authenticating) return;
    _authenticating = true;
    final current = ++_revision;
    try {
      final token = await chooseGoogleAccount();
      if (current != _revision) return;
      final issued = await _mobile.post('google', data: {'token': token});
      final session = issued['token'];
      if (session is! String || !RegExp(r'^[A-Za-z0-9_-]{43}$').hasMatch(session)) {
        throw const Failure('AirTrol could not create a secure session.');
      }
      final profile = await _profile(session);
      if (current != _revision) return;
      await vault.write(key: sessionKey, value: '$_prefix$session');
      if (current == _revision) _useProfile(profile);
    } on SessionExpired {
      throw const Failure('AirTrol could not confirm this session. Try again.');
    } finally {
      _authenticating = false;
    }
  }

  Future<String> chooseGoogleAccount() async {
    final sdk = GoogleSignIn.instance;
    try {
      await (_initializing ??= sdk.initialize(
        serverClientId: serverClient,
        clientId: Platform.isIOS ? iosClient : null,
      ));
    } catch (_) {
      _initializing = null;
      throw const Failure('Google sign-in is unavailable on this phone.');
    }
    try {
      final identity = await sdk.authenticate();
      final token = identity.authentication.idToken;
      if (token == null || token.isEmpty) {
        throw const Failure('Google could not verify this account.');
      }
      return token;
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled) {
        throw const Failure('Google sign-in cancelled.');
      }
      throw const Failure('Google could not complete sign-in on this phone.');
    }
  }

  Future<void> googleBrowser() async {
    final random=Random.secure();
    final state=List.generate(24,(_)=>random.nextInt(256).toRadixString(16).padLeft(2,'0')).join();
    final challengeCookies=<Cookie>[];
    final body=await _call('sign-in/social',data:{
      'provider':'google','callbackURL':'$origin/return?state=$state','disableRedirect':true,
    },capture:challengeCookies.addAll);
    final challenge=_join(challengeCookies,{_challenge,_legacyChallenge});
    final url=Uri.tryParse(body?['url'] ?? '');
    if (challenge.isEmpty || url == null || url.scheme!='https' ||
        url.origin != Uri.parse(endpoint).origin) {
      throw const Failure('Google sign-in is unavailable. Try email instead.');
    }
    final back=await _browser.invokeMethod<String>('open',url.toString())
        .timeout(const Duration(minutes:5),onTimeout:()=>null);
    final verifier=checkReturn(back,state);
    final cookies=<Cookie>[];
    await _call('get-session',cookie:challenge,verifier:verifier,capture:cookies.addAll);
    await _accept(cookies);
  }

  Future<void> exit() async {
    _revision++;
    final cookie = await vault.read(key: sessionKey);
    await vault.delete(key: sessionKey);
    email = null;
    _jwt = null;
    name = null;
    if (nativeGoogle && _initializing != null) {
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {
        // Session removal must also finish if Play services is unavailable.
      }
    }
    if (cookie != null) {
      try {
        if (cookie.startsWith(_prefix)) {
          await _mobile.post('logout',session:cookie.substring(_prefix.length))
              .timeout(const Duration(seconds: 4));
        } else {
          await _call('sign-out', data: {}, cookie: cookie);
        }
      } catch (_) {
        /* This phone has already discarded the token. */
      }
    }
  }
}

class LayoutTemplate {
  final String name, kind;
  final int columns;
  final List<String> keys;
  final Map<String, String> aliases;

  LayoutTemplate(this.name, this.kind, this.columns, List<String> keys,
      Map<String, String> aliases)
      : keys = List.unmodifiable(keys),
        aliases = Map.unmodifiable({
          for (final key in keys)
            if (aliases.containsKey(key)) key: aliases[key]!,
        });

  Map<String, dynamic> toJson() => {
    'name': name, 'kind': kind, 'columns': columns, 'keys': keys, 'aliases': aliases,
  };

  factory LayoutTemplate.read(Map source) => LayoutTemplate(
    source['name'], source['kind'], source['columns'],
    List<String>.from(source['keys']), Map<String, String>.from(source['aliases']),
  );

  LayoutTemplate compatible(List<String> available) => LayoutTemplate(
    name, kind, columns, keys.where(available.contains).toList(), aliases,
  );
}

class Library {
  Library({this.preview = false});
  final bool preview;
  final devices = <Appliance>[];
  final account = Account();
  bool light = false;
  final history = <String>[];
  List<Appliance> get recent => [
    for (final id in history)
      ...devices.where((d) => d.id == id),
  ];
  Future<void> remember(Appliance device) async {
    history.remove(device.id);
    history.insert(0,device.id);
    if (history.length > 8) history.removeLast();
    if (!preview) {
      try {
        await vault.write(key:'recent', value: jsonEncode(history));
      } catch (_) { /* A shortcut must never block control. */ }
    }
  }
  Future<void> saveTheme() async {
    if (!preview) {
      try {
        await vault.write(key:'appearance',value:light ? 'light' : 'dark');
      } catch (_) { /* Retain the current appearance in memory. */ }
    }
  }
  final routines = <Routine>[];
  final layouts = <LayoutTemplate>[];

  Future<void> updateLayout(LayoutTemplate layout, {bool remove = false}) async {
    final previous = [...layouts];
    layouts.removeWhere((v) => v.kind == layout.kind &&
        v.name.toLowerCase() == layout.name.toLowerCase());
    if (!remove) layouts.add(layout);
    try {
      await save();
    } catch (_) {
      layouts..clear()..addAll(previous);
      rethrow;
    }
  }

  List<Routine> inRoom(String room) {
    final ids = devices.where((d) => d.room == room && !d.reconnect).map((d) => d.id).toSet();
    return routines.where((r) => r.steps.isNotEmpty &&
        r.steps.every((step) => ids.contains(step.id))).toList();
  }
  static const launch = MethodChannel('airtrol/quick');
  Future<void> publish() async {
    if (preview) return;
    try {
      await launch.invokeMethod('publish', [
        for (final d in devices.where((d) => d.pinned).take(4))
          {'id': d.id, 'name': d.name},
      ]);
    } catch (_) {
      /* Launcher support varies. */
    }
  }

  Map<String, dynamic> backup() => {
    'devices': devices.map(portable).toList(),
    'routines': routines.map((r) => r.json()).toList(),
  };
  Future<void> merge(Map body, {bool shared = false}) async {
    final incoming = (body['devices'] as List).map(importRemote).toList();
    if (shared) {
      if (incoming.length != 1) throw const Failure('Invalid remote.');
      // A sender should not be able to disguise the action of a key.
      incoming.single.aliases.clear();
      incoming.single.pinned = false;
    }
    final next = [...devices];
    for (final d in incoming) {
      final existing = next.indexWhere((e) => e.id == d.id);
      if (existing >= 0) {
        if (shared) throw const Failure('Remote already saved.');
        final old = next[existing];
        if (old.profile != d.profile || old.codeId != d.codeId) {
          throw const Failure('Conflicting remote in backup.');
        }
        if (old.online) {
          d.address = old.address;
          d.key = old.key;
          d.entity = old.entity;
          d.group = old.group;
        }
        next[existing] = d;
      } else {
        if (next.any((e) => d.name == e.name && d.room == e.room)) {
          throw const Failure(
            'A remote with this name already exists in this room.',
          );
        }
        next.add(d);
      }
    }
    final plans = shared
        ? <Routine>[]
        : (body['routines'] as List).map((m) => Routine.read(m)).toList();
    final prior = [...devices], before = [...routines];
    devices
      ..clear()
      ..addAll(next);
    routines
      ..removeWhere((p) => plans.any((v) => v.name == p.name))
      ..addAll(plans);
    try {
      await save();
    } catch (_) {
      devices
        ..clear()
        ..addAll(prior);
      routines
        ..clear()
        ..addAll(before);
      rethrow;
    }
  }

  bool get full => account.email == null && devices.length >= 2;
  Future<void> save() async {
    if (!preview) {
      await vault.write(
        key: 'library',
        value: jsonEncode({
          'light': light,
          'layouts': layouts,
          'devices': devices,
          'routines': routines.map((r) => r.json()).toList(),
        }),
      );
      await publish();
    }
  }

  Future<void> load() async {
    final values = await Future.wait([
      for (final key in ['library','appearance','recent']) vault.read(key: key),
    ]);
    final saved = values.first;
    light = values[1] == 'light';
    if (values[2] != null) {
      try {
        history.addAll((jsonDecode(values[2]!) as List).whereType<String>().toSet().take(8));
      } catch (_) { /* Ignore stale history. */ }
    }
    if (saved == null) return;
    final obj = jsonDecode(saved);
    if (values[1] == null) light = obj['light'] == true;
    if (obj['layouts'] is List) {
      for (final item in obj['layouts']) {
        try {
          final layout = LayoutTemplate.read(item);
          if ([0, 2, 3].contains(layout.columns)) layouts.add(layout);
        } catch (_) { /* A bad template must not hide the remotes. */ }
      }
    }
    routines.addAll(
      (obj['routines'] as List? ?? []).map((e) => Routine.read(e)),
    );
    final stored = obj['devices'] as List;
    devices.addAll(stored.map((e) => Appliance.read(e)));
    if (stored.any((e) => e['id'] == null)) await save();
  }

  Future<void> add(Appliance item) async {
    if (full) throw const Failure('Sign in to add a third device.');
    if (devices.any(
      (d) =>
          d.name.toLowerCase() == item.name.toLowerCase() &&
              d.room.toLowerCase() == item.room.toLowerCase() ||
          (item.profile == Profile.sony && d.address == item.address),
    )) {
      throw const Failure(
        'Already added. Use a different name or check the TV address.',
      );
    }
    devices.add(item);
    try {
      await save();
    } catch (_) {
      devices.remove(item);
      rethrow;
    }
  }
}

Map<String, dynamic> portable(Appliance d) => {
  'profile': d.profile.name,
  'id': d.id,
  'name': d.name,
  'room': d.room,
  'pinned': d.pinned,
  'columns': d.columns,
  'codeId': d.codeId,
  'shortcuts': d.shortcuts,
  'aliases': d.aliases,
  'learned': d.learned,
  'bridge': d.profile == Profile.catalog && d.entity.isNotEmpty,
};

Appliance importRemote(dynamic m) {
  final d = Appliance.read({
    ...m as Map,
    'address': '',
    'key': '',
    'entity': m['bridge'] == true ? 'pending' : '',
    'group': '',
  });
  if (d.name.trim().isEmpty ||
      d.name.length > 50 ||
      d.room.length > 40 ||
      d.room.trim().isEmpty ||
      !RegExp(r'^[\w-]{20}$').hasMatch(d.id) ||
      ![0, 2, 3].contains(d.columns) ||
      d.shortcuts.toSet().length != d.shortcuts.length ||
      d.learned.toSet().length != d.learned.length ||
      d.aliases.values.any((s) => s.isEmpty || s.length > 60) ||
      d.learned.any((s) => !validLearned(s)) ||
      d.profile == Profile.catalog && !CodeSet.all.containsKey(d.codeId)) {
    throw const Failure('Invalid remote.');
  }
  return d;
}

class Routine {
  Routine(this.name, this.steps);
  final String name;
  final List<({String id, String key, int pause})> steps;
  Map json() => {
    'name': name,
    'steps': [
      for (final s in steps) {'id': s.id, 'command': s.key, 'pause': s.pause},
    ],
  };
  factory Routine.read(Map m) {
    final steps = m['steps'] as List;
    if (steps.isEmpty ||
        steps.length > 20 ||
        steps.any(
          (s) => s['pause'] is! int || s['pause'] < 0 || s['pause'] > 10,
        )) {
      throw const Failure('Invalid routine.');
    }
    return Routine(m['name'], [
      for (final s in steps)
        (
          id: s['id'] as String,
          key: (s['command'] ?? s['key']) as String,
          pause: s['pause'] as int,
        ),
    ]);
  }
  Future<void> run(
    Library data,
    Control driver,
    bool Function() cancelled,
  ) async {
    if (steps.isEmpty || steps.length > 20) {
      throw const Failure('Choose 1–20 actions.');
    }
    final targets = <Appliance>[];
    for (final s in steps) {
      final d = data.devices.where((v) => v.id == s.id).firstOrNull;
      if (d == null ||
          d.reconnect ||
          !(await d.keys()).contains(s.key) ||
          s.pause < 0 ||
          s.pause > 10) {
        throw const Failure(
          'Edit the routine and check the connected remotes.',
        );
      }
      targets.add(d);
    }
    for (final (i, s) in steps.indexed) {
      if (cancelled()) return;
      await driver.send(targets[i], s.key);
      if (i < steps.length - 1) {
        await Future<void>.delayed(
          Duration(milliseconds: s.pause * 1000 + 220),
        );
      }
    }
  }
}
