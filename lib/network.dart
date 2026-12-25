part of 'control.dart';

const androidCommands = {
  'Up': 'DPAD_UP',
  'Left': 'DPAD_LEFT',
  'OK': 'DPAD_CENTER',
  'Right': 'DPAD_RIGHT',
  'Down': 'DPAD_DOWN',
  'Back': 'BACK',
  'Home': 'HOME',
  'Volume up': 'VOLUME_UP',
  'Volume down': 'VOLUME_DOWN',
  'Play / pause': 'MEDIA_PLAY_PAUSE',
  'Mute': 'VOLUME_MUTE',
  'Power': 'POWER',
};
const mediaCommands = {
  'Play / pause': 'media_play_pause',
  'Volume up': 'volume_up',
  'Volume down': 'volume_down',
  'Next': 'media_next_track',
  'Previous': 'media_previous_track',
  'Stop': 'media_stop',
  'On': 'turn_on',
  'Off': 'turn_off',
};

Uri homeEndpoint(String address, String service) {
  final uri = Uri.tryParse(address.trim());
  if (uri == null ||
      uri.scheme != 'https' ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty ||
      uri.hasQuery ||
      uri.hasFragment ||
      !['', '/'].contains(uri.path)) {
    throw const Failure(
      'Enter your trusted HTTPS Home Assistant server, including the port if needed.',
    );
  }
  return uri.replace(path: '/api/services/$service');
}

Future<dynamic> requestJson(
  Uri url, {
  String? token,
  Map? payload,
  String method = 'POST',
  int limit = 1048576,
  Duration timeout = const Duration(seconds: 8),
}) async {
  final client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 5)
    ..findProxy = (_) => 'DIRECT';
  try {
    final req = await client.openUrl(method, url).timeout(timeout);
    req.followRedirects = false;
    req.headers.contentType = ContentType.json;
    if (token != null) req.headers.set('Authorization', 'Bearer $token');
    if (payload != null) req.write(jsonEncode(payload));
    final res = await req.close().timeout(timeout);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw const Failure(
        'Request declined. Check the connection, access and settings.',
      );
    }
    int bytes = 0;
    final raw = await res
        .map((b) {
          bytes += b.length;
          if (bytes > limit) throw const Failure('Response too large.');
          return b;
        })
        .transform(utf8.decoder)
        .join()
        .timeout(timeout);
    return raw.isEmpty ? null : jsonDecode(raw);
  } finally {
    client.close(force: true);
  }
}

String broadlink(String signal) {
  if (signal.startsWith('b')) return 'b64:${signal.substring(1)}';
  final (hz, v) = packet(signal);
  if (hz != 38000) {
    throw const Failure('This key requires a different carrier frequency.');
  }
  final bytes = <int>[];
  for (final us in v) {
    final ticks = (us * 269 / 8192).round().clamp(1, 65535);
    if (ticks > 255) {
      bytes.addAll([0, ticks >> 8, ticks & 255]);
    } else {
      bytes.add(ticks);
    }
  }
  bytes.addAll([0, 13, 5]);
  final raw = [38, 0, bytes.length & 255, bytes.length >> 8, ...bytes];
  while ((raw.length + 4) % 16 != 0) {
    raw.add(0);
  }
  return 'b64:${base64.encode(raw)}';
}

Future<void> networkCommand(
  Appliance d,
  String key, {
  bool learn = false,
}) async {
  if (d.profile == Profile.wled) {
    if (!privateHost(d.address) || !(await d.keys()).contains(key)) {
      throw const Failure('Use your controller’s private IPv4 address.');
    }
    final result = await requestJson(
      Uri.http(d.address, '/json/state'),
      payload: {
        'on': key != 'Off',
        if (key.endsWith('%'))
          'bri': (int.parse(key.split('%').first) * 255 / 100).round(),
      },
    );
    if (result is! Map || result['success'] != true) {
      throw const Failure('WLED did not confirm this setting.');
    }
    return;
  }
  final domain = domainFor(d.profile);
  if (!RegExp('^$domain[.][a-z0-9_]+\$').hasMatch(d.entity) ||
      d.key.trim().isEmpty) {
    throw Failure('Enter a $domain entity and access token.');
  }
  final payload = <String, dynamic>{'entity_id': d.entity};
  late String service;
  if (d.profile == Profile.ptz) {
    if (!(await d.keys()).contains(key)) {
      throw const Failure('Unknown camera action.');
    }
    payload['move_mode'] = 'RelativeMove';
    payload['distance'] = .08;
    if (key.startsWith('Zoom')) {
      payload['zoom'] = key == 'Zoom in' ? 'ZOOM_IN' : 'ZOOM_OUT';
    } else {
      payload[['Left', 'Right'].contains(key) ? 'pan' : 'tilt'] = key
          .toUpperCase();
    }
    await requestJson(
      homeEndpoint(d.address, 'onvif/ptz'),
      token: d.key,
      payload: payload,
    );
    return;
  } else if (d.profile == Profile.androidTv) {
    service = 'send_command';
    payload['command'] =
        androidCommands[key] ?? (throw const Failure('Unknown button.'));
  } else if (domain == 'remote') {
    service = learn ? 'learn_command' : 'send_command';
    if (d.profile == Profile.catalog) {
      final data = (await d.codes?.commands())?[key];
      if (data == null) throw const Failure('Unavailable key.');
      payload['command'] = broadlink(data);
    } else {
      if (d.group.isEmpty || !validLearned(key)) {
        throw const Failure('Use a device group and a short command name.');
      }
      payload.addAll({
        'device': d.group,
        'command': key,
        if (learn) 'command_type': 'ir',
      });
    }
  } else if (domain == 'light') {
    service = key == 'Off' ? 'turn_off' : 'turn_on';
    if (key.endsWith('%')) {
      payload['brightness_pct'] = int.parse(key.split('%').first);
    }
  } else {
    service =
        mediaCommands[key] ?? (throw const Failure('Unknown media command.'));
  }
  await requestJson(
    homeEndpoint(d.address, '$domain/$service'),
    token: d.key,
    payload: payload,
    timeout: Duration(seconds: learn ? 45 : 8),
  );
}

bool validLearned(String v) => RegExp(r'^[a-zA-Z0-9 _-]{1,40}$').hasMatch(v);

String domainFor(Profile p) => switch (p) {
  Profile.light => 'light',
  Profile.media || Profile.pc => 'media_player',
  Profile.ptz => 'camera',
  _ => 'remote',
};

Future<Map<String, String>> nearbyEntities(
  Profile p,
  String address,
  String token,
) async {
  if (token.isEmpty) {
    throw const Failure('Enter your Home Assistant access token first.');
  }
  final uri = homeEndpoint(address, '').replace(path: '/api/states');
  final result = await requestJson(
    uri,
    method: 'GET',
    token: token,
    limit: 8388608,
  );
  if (result is! List) {
    throw const Failure('Unexpected response from Home Assistant.');
  }
  final names = <String, String>{};
  for (final device in result.whereType<Map>()) {
    final id = device['entity_id'];
    if (id is! String ||
        !id.startsWith('${domainFor(p)}.') ||
        device['state'] == 'unavailable') {
      continue;
    }
    final name = device['attributes']?['friendly_name'];
    names[id] = name is String ? name : id;
  }
  if (names.isEmpty) throw const Failure('No available devices of this type.');
  return names;
}

// No redirects, persistent image cache or camera credentials in URLs.
Future<Uint8List> cameraFrame(Appliance d) async {
  if (d.profile != Profile.ptz ||
      d.key.isEmpty ||
      !RegExp(r'^camera\.[a-z0-9_]+$').hasMatch(d.entity)) {
    throw const Failure('Check your camera and connection.');
  }
  final uri = homeEndpoint(
    d.address,
    '',
  ).replace(path: '/api/camera_proxy/${d.entity}');
  final client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 4)
    ..findProxy = (_) => 'DIRECT';
  try {
    final req = await client.getUrl(uri);
    req.followRedirects = false;
    req.headers.set('Authorization', 'Bearer ${d.key}');
    final response = await req.close().timeout(const Duration(seconds: 6));
    if (response.statusCode != 200 ||
        ![
          'image/jpeg',
          'image/png',
          'image/webp',
        ].contains(response.headers.contentType?.mimeType)) {
      throw const Failure('Camera preview unavailable.');
    }
    final sink = BytesBuilder(copy: false);
    await for (final bytes in response.timeout(const Duration(seconds: 6))) {
      if (sink.length + bytes.length > 6291456) {
        throw const Failure('Camera image too large.');
      }
      sink.add(bytes);
    }
    return sink.takeBytes();
  } finally {
    client.close(force: true);
  }
}
