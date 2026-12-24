import 'dart:convert';
import 'dart:io';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'control.dart';

const vault = FlutterSecureStorage();

class Account {
  static const endpoint =
      'https://ep-cool-block-bi7jeond.neonauth.c-5.ap-southeast-1.aws.neon.tech/neondb/auth';
  String? email;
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
      if (path == 'sign-out') return null;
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
  bool get full => account.email == null && devices.length >= 2;
  Future<void> save() async {
    if (!preview) {
      await vault.write(
        key: 'library',
        value: jsonEncode({'light': light, 'devices': devices}),
      );
    }
  }

  Future<void> load() async {
    final saved = await vault.read(key: 'library');
    if (saved == null) return;
    final obj = jsonDecode(saved);
    light = obj['light'];
    devices.addAll((obj['devices'] as List).map((e) => Appliance.read(e)));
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
