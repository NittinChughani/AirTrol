import 'dart:typed_data' show BytesBuilder;
import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';

import 'dart:math' show Random;
import 'catalog.dart';
part 'network.dart';

String localId() =>
    base64Url.encode(List.generate(15, (_) => _random.nextInt(256)));
final _random = Random.secure();

enum Profile {
  pointer('Bluetooth trackpad', 'Computer', 'Bluetooth'),
  androidTv('Android TV', 'Streaming box', 'Home Assistant'),
  ptz('ONVIF camera', 'Camera', 'Home Assistant'),
  pc('Computer media', 'Computer', 'Home Assistant'),
  wled('WLED', 'Lighting', 'Wi-Fi'),
  hub('Broadlink', 'IR hub', 'Home Assistant'),
  media('Home Assistant', 'Media player', 'Wi-Fi'),
  light('Home Assistant', 'Lighting', 'Wi-Fi'),
  catalog('Saved remote', 'Device', 'Infrared'),
  sony('Sony BRAVIA', 'TV', 'Wi-Fi'),
  lg('LG TV', 'TV', 'Infrared'),
  ac('LG AC', 'Air conditioner', 'Infrared'),
  fan('Atomberg fan', 'Fan', 'Infrared'),
  projector('BenQ W1070', 'Projector', 'Infrared');

  final String label, kind, link;
  const Profile(this.label, this.kind, this.link);
}

class Appliance {
  Appliance(
    this.profile,
    this.name,
    this.room, {
    this.address = '',
    this.key = '',
    this.pinned = false,
    String? id,
    this.entity = '',
    this.group = '',
    this.columns = 0,
    List<String>? learned,
    Map<String, String>? aliases,
    this.codeId = '',
    List<String>? shortcuts,
  }) : id = id ?? localId(),
       learned = learned ?? [],
       aliases = aliases ?? {},
       shortcuts = shortcuts ?? [];
  final String codeId, id;
  String entity, group, address, key;
  int columns;
  final List<String> learned;
  final Map<String, String> aliases;
  bool get online => profile.link != 'Infrared' || entity.isNotEmpty;
  String get link =>
      profile == Profile.catalog && entity.isNotEmpty ? 'IR hub' : profile.link;
  bool get reconnect => online && address.isEmpty;
  Future<List<String>> keys() async => switch (profile) {
    Profile.catalog => (await codes?.commands())?.keys.toList() ?? [],
    Profile.lg => _lg.keys.toList(),
    Profile.sony => _sony.keys.toList(),
    Profile.ac => ['Off', for (int i = 16; i <= 30; i++) 'Cool $i°C'],
    Profile.fan => _atomberg.keys.toList(),
    Profile.projector => _benq.keys.toList(),
    Profile.hub => [...learned],
    Profile.media || Profile.pc => mediaCommands.keys.toList(),
    Profile.androidTv => androidCommands.keys.toList(),
    Profile.ptz => ['Left', 'Right', 'Up', 'Down', 'Zoom in', 'Zoom out'],
    Profile.pointer => [],
    _ => ['On', 'Off', '25%', '50%', '75%', '100%'],
  };
  final List<String> shortcuts;
  CodeSet? get codes => CodeSet.all[codeId];
  String get label => codes?.label ?? profile.label;
  String get kind => codes?.kind ?? profile.kind;

  final Profile profile;
  String name, room;
  bool pinned;
  Map<String, dynamic> toJson() => {
    'id': id,
    'entity': entity,
    'group': group,
    'learned': learned,
    'aliases': aliases,
    'columns': columns,
    'profile': profile.name,
    'codeId': codeId,
    'shortcuts': shortcuts,
    'name': name,
    'room': room,
    'address': address,
    'key': key,
    'pinned': pinned,
  };
  factory Appliance.read(Map m) => Appliance(
    Profile.values.byName(m['profile']),
    m['name'],
    m['room'],
    id: m['id'],
    entity: m['entity'] ?? '',
    group: m['group'] ?? '',
    columns: m['columns'] ?? 0,
    learned: List<String>.from(m['learned'] ?? []),
    aliases: Map<String, String>.from(m['aliases'] ?? {}),
    address: m['address'],
    key: m['key'],
    pinned: m['pinned'],
    codeId: m['codeId'] ?? '',
    shortcuts: List<String>.from(m['shortcuts'] ?? []),
  );
}

bool privateHost(String host) {
  final ip = InternetAddress.tryParse(host);
  if (ip == null || ip.type != InternetAddressType.IPv4 || host != ip.address) {
    return false;
  }
  final b = ip.rawAddress;
  return b[0] == 10 ||
      (b[0] == 172 && b[1] >= 16 && b[1] <= 31) ||
      (b[0] == 192 && b[1] == 168);
}

const _lg = {
  'Power': 8,
  'Input': 11,
  'Volume up': 2,
  'Volume down': 3,
  'Mute': 9,
  'Channel up': 0,
  'Channel down': 1,
  'Up': 64,
  'Down': 65,
  'Left': 7,
  'Right': 6,
  'OK': 68,
  'Back': 40,
  'Home': 124,
  'Options': 67,
};
// NEC extended bytes from CC0 Flipper-IRDB captures linked in README.
const _atomberg = {
  'Power': 0x91,
  '1': 0x8b,
  '2': 0x90,
  '3': 0x8a,
  '4': 0x93,
  '5': 0x88,
  'Boost': 0x8f,
  'Light': 0x97,
  'Sleep': 0x8e,
  'Timer': 0x96,
};
const _benq = {
  'On': 0x4f,
  'Off': 0x4e,
  'Source': 4,
  'Menu': 15,
  'Up': 11,
  'Down': 12,
  'Left': 13,
  'Right': 14,
  'OK': 16,
  'HDMI 1': 0x58,
  'HDMI 2': 0x59,
  'Aspect': 0x13,
};
const _sony = {
  'Power': 'AQAAAAEAAAAV',
  'Input': 'AQAAAAEAAAAl',
  'Volume up': 'AQAAAAEAAAAS',
  'Volume down': 'AQAAAAEAAAAT',
  'Mute': 'AQAAAAEAAAAU',
  'Channel up': 'AQAAAAEAAAAQ',
  'Channel down': 'AQAAAAEAAAAR',
  'Up': 'AQAAAAEAAAB0',
  'Down': 'AQAAAAEAAAB1',
  'Left': 'AQAAAAEAAAA0',
  'Right': 'AQAAAAEAAAAz',
  'OK': 'AQAAAAEAAABl',
  'Back': 'AgAAAJcAAAAj',
  'Home': 'AQAAAAEAAABg',
  'Options': 'AgAAAJcAAAA2',
};

int climateFrame(int temp, int fan) {
  RangeError.checkValueInInterval(temp, 16, 30);
  if (![0, 2, 4, 5].contains(fan)) throw ArgumentError('Fan speed');
  final t = temp - 15;
  return 0x8800000 | (t << 8) | (fan << 4) | ((t + fan) & 15);
}

List<int> waveform(
  Profile profile,
  String command, {
  int temp = 24,
  int fan = 5,
}) {
  if (profile != Profile.ac) {
    final (address, keys) = switch (profile) {
      Profile.lg => ([4, 251], _lg),
      Profile.fan => ([0, 0xf3], _atomberg),
      Profile.projector => ([0, 0x30], _benq),
      _ => throw ArgumentError(profile),
    };
    final code = keys[command];
    if (code == null) throw ArgumentError(command);
    // Send bytes in wire order, least significant bit first.
    return [
      9000,
      4500,
      for (final byte in [...address, code, 255 - code])
        for (int bit = 0; bit < 8; bit++) ...[
          560,
          byte & (1 << bit) == 0 ? 560 : 1690,
        ],
      560,
    ];
  }
  if (profile != Profile.ac || !['Off', 'Set'].contains(command)) {
    throw ArgumentError(command);
  }
  final word = command == 'Off' ? 0x88C0051 : climateFrame(temp, fan);
  return [
    8500,
    4250,
    for (int bit = 27; bit >= 0; bit--) ...[
      550,
      word & (1 << bit) == 0 ? 550 : 1600,
    ],
    550,
  ];
}

class Control {
  static const ir = MethodChannel('airtrol/infrared');
  Future<bool> emitter() async =>
      Platform.isAndroid && (await ir.invokeMethod<bool>('available') ?? false);
  Future<String> diagnose(Appliance d) async {
    if (d.profile == Profile.pointer) {
      return 'Open the trackpad to check the saved Bluetooth pairing.';
    }
    if (d.reconnect) throw const Failure('Reconnect this remote on this phone.');
    if (!d.online) {
      if (!await emitter()) {
        throw const Failure('No infrared emitter detected. Use a compatible hub.');
      }
      return 'Emitter detected. Aim at the device. Infrared cannot confirm reception.';
    }
    if (d.profile == Profile.sony || d.profile == Profile.wled) {
      if (!privateHost(d.address)) throw const Failure('Check the local IPv4 address.');
      if (d.profile == Profile.sony) {
        final socket = await Socket.connect(InternetAddress(d.address), 80,
            timeout: const Duration(seconds: 4));
        socket.destroy();
        return 'TV address reachable. A command is needed to verify the TV key.';
      }
      final state = await requestJson(Uri.http(d.address, '/json/state'),
          method: 'GET', limit: 65536);
      if (state is! Map || state['on'] is! bool) {
        throw const Failure('Unexpected response. Check the WLED address.');
      }
      return state['on'] ? 'WLED connected · On' : 'WLED connected · Off';
    }
    if (d.key.isEmpty || !RegExp(r'^[a-z_]+\.[a-z0-9_]+$').hasMatch(d.entity) ||
        !d.entity.startsWith('${domainFor(d.profile)}.')) {
      throw const Failure('Reconnect to confirm your entity and access token.');
    }
    final state = await requestJson(
        homeEndpoint(d.address, '').replace(path: '/api/states/${d.entity}'),
        method: 'GET', token: d.key);
    if (state is! Map || state['entity_id'] != d.entity ||
        state['state'] is! String || ['unavailable', 'unknown'].contains(state['state'])) {
      throw const Failure('Home Assistant responded but the device is unavailable.');
    }
    return 'Home Assistant confirmed the connection to this entity.';
  }

  Future<void> send(
    Appliance d,
    String command, {
    int temp = 24,
    int fan = 5,
  }) async {
    if (d.profile == Profile.pointer) {
      throw const Failure('Open the trackpad to connect.');
    }
    if (d.reconnect) {
      throw const Failure('Connect this remote on this phone first.');
    }
    if (d.profile == Profile.ac && command.startsWith('Cool ')) {
      temp = int.parse(command.substring(5, command.length - 2));
      command = 'Set';
    }
    if (d.online && d.profile != Profile.sony) {
      await networkCommand(d, command);
      return;
    }
    if (d.profile != Profile.sony) {
      if (!await emitter()) {
        throw const Failure('This phone has no supported infrared emitter.');
      }
      if (d.profile == Profile.catalog) {
        final commands = await d.codes?.commands();
        final data = commands?[command];
        if (data == null) {
          throw const Failure('Remote unavailable. Choose another model.');
        }
        final (hz, times) = packet(data);
        try {
          await ir.invokeMethod('sendProfile', {'hz': hz, 'times': times});
        } on PlatformException {
          throw Failure(
            'Cannot send this signal at ${hz / 1000} kHz. Check your emitter.',
          );
        }
        return;
      }
      await ir.invokeMethod(
        'send',
        waveform(d.profile, command, temp: temp, fan: fan),
      );
      return;
    }
    final code = _sony[command];
    if (code == null || !privateHost(d.address) || d.key.isEmpty) {
      throw const Failure('Check your TV address and key.');
    }
    final client = HttpClient();
    client.connectionTimeout = const Duration(seconds: 3);
    client.findProxy = (_) => 'DIRECT';
    try {
      final req = await client.postUrl(Uri.http(d.address, '/sony/IRCC'));
      req.followRedirects = false;
      req.headers.set('X-Auth-PSK', d.key);
      req.headers.set(
        'SOAPACTION',
        '"urn:schemas-sony-com:service:IRCC:1#X_SendIRCC"',
      );
      req.headers.contentType = ContentType('text', 'xml', charset: 'utf-8');
      req.write(
        '<s:Envelope xmlns:s="http://schemas.xmlsoap.org/soap/envelope/" s:encodingStyle="http://schemas.xmlsoap.org/soap/encoding/"><s:Body><u:X_SendIRCC xmlns:u="urn:schemas-sony-com:service:IRCC:1"><IRCCCode>AAAA${code}Aw==</IRCCCode></u:X_SendIRCC></s:Body></s:Envelope>',
      );
      final response = await req.close().timeout(const Duration(seconds: 4));
      if (response.statusCode == 403 || response.statusCode == 401) {
        throw const Failure(
          'Check the TV pre-shared key and IP control setting.',
        );
      }
      int length = 0;
      final body = await response
          .map((chunk) {
            length += chunk.length;
            if (length > 65536) {
              throw const Failure('Unexpected TV response. Check the address.');
            }
            return chunk;
          })
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 3));
      if (response.statusCode != 200 || !body.contains('X_SendIRCCResponse')) {
        throw const Failure(
          'TV did not accept this command. Check IRCC-IP support.',
        );
      }
    } finally {
      client.close(force: true);
    }
  }
}

class Failure implements Exception {
  final String message;
  const Failure(this.message);
}

// Only accept replies for the requested service. Never follow LOCATION URLs.
const sonyService = 'urn:schemas-sony-com:service:IRCC:1';
bool isSonyReply(String ip, String reply) =>
    privateHost(ip) &&
    reply.startsWith('HTTP/1.1 200 ') &&
    reply
        .split('\r\n')
        .any(
          (line) =>
              line.toLowerCase().startsWith('st:') &&
              line.substring(3).trim().toLowerCase() ==
                  sonyService.toLowerCase(),
        );

Future<List<String>> nearbySony() async {
  if (!Platform.isAndroid) return [];
  final socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
  final found = <String>{};
  try {
    socket.multicastHops = 1;
    socket.listen((event) {
      if (event != RawSocketEvent.read) return;
      final msg = socket.receive();
      if (msg == null || msg.data.length > 8192 || found.length >= 16) return;
      if (isSonyReply(msg.address.address, latin1.decode(msg.data))) {
        found.add(msg.address.address);
      }
    }, onError: (Object _) {});
    socket.send(
      ascii.encode(
        'M-SEARCH * HTTP/1.1\r\nHOST: 239.255.255.250:1900\r\nMAN: "ssdp:discover"\r\nMX: 2\r\nST: $sonyService\r\n\r\n',
      ),
      InternetAddress('239.255.255.250'),
      1900,
    );
    await Future<void>.delayed(const Duration(milliseconds: 2400));
    return found.toList()..sort();
  } finally {
    socket.close();
  }
}
