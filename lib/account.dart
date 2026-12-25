import 'dart:convert';
import 'dart:io';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'control.dart';
import 'package:flutter/services.dart';
import 'catalog.dart';

const vault = FlutterSecureStorage();

class Account {
  static const endpoint =
      'https://ep-cool-block-bi7jeond.neonauth.c-5.ap-southeast-1.aws.neon.tech/neondb/auth';
  String? email, name, _jwt;
  Future<void> rename(String value) async {
    final cookie = await vault.read(key: sessionKey);
    if (cookie == null) throw const Failure('Sign in again.');
    await _call('update-user', data: {'name': value}, cookie: cookie);
    name = value;
  }

  Future<Map> cloud(String action, {Map? payload, String? invitation}) async {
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
  Future<Map?> _call(String path, {Map? data, String? cookie}) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
    try {
      final request = await client.openUrl(
        data == null ? 'GET' : 'POST',
        Uri.parse('$endpoint/$path'),
      );
      request.followRedirects = false;
      // Use the managed auth service origin for native JSON requests.
      request.headers.set('Origin', Uri.parse(endpoint).origin);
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
        throw Failure(
          path == 'sign-up/email'
              ? 'Could not create account. Check the email or try signing in.'
              : 'Check your email and password. Verify your email if requested.',
        );
      }
      if (path == 'get-session') _jwt = response.headers.value('set-auth-jwt');
      if (path == 'sign-out' || path == 'update-user') return null;
      final body = jsonDecode(raw) as Map?;
      if (path == 'sign-up/email' || path == 'sign-in/email') {
        final values = response.cookies.where(
          (c) => c.name.contains('session_token') && c.value.isNotEmpty,
        );
        if (values.isNotEmpty) {
          await vault.write(
            key: sessionKey,
            value: values.map((c) => '${c.name}=${c.value}').join('; '),
          );
        }
      }
      return body;
    } finally {
      client.close(force: true);
    }
  }

  Future<void> restore() async {
    final cookie = await vault.read(key: sessionKey);
    if (cookie == null) return;
    final result = await _call('get-session', cookie: cookie);
    email = result?['user']?['email'];
    name = result?['user']?['name'];
    if (email == null) await vault.delete(key: sessionKey);
  }

  Future<void> enter(String address, String password, bool create) async {
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(address) ||
        password.length < 8) {
      throw const Failure(
        'Enter an email and a password with at least 8 characters.',
      );
    }
    await _call(
      create ? 'sign-up/email' : 'sign-in/email',
      data: {
        'email': address,
        'password': password,
        if (create) 'name': address.split('@').first,
      },
    );
    await restore();
    if (email == null) {
      throw const Failure('Check your email for verification, then sign in.');
    }
  }

  Future<void> exit() async {
    final cookie = await vault.read(key: sessionKey);
    await vault.delete(key: sessionKey);
    email = null;
    _jwt = null;
    name = null;
    if (cookie != null) {
      try {
        await _call('sign-out', data: {}, cookie: cookie);
      } catch (_) {
        /* This phone has already discarded the token. */
      }
    }
  }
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
