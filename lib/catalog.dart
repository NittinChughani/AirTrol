import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'package:flutter/services.dart';

class CodeSet {
  CodeSet(List row)
    : id = row[0],
      kind = row[1],
      brand = row[2],
      model = row[3],
      chunk = row[4],
      offset = row[5],
      length = row[6],
      count = row[7];
  final String id, kind, brand, model;
  final int chunk, offset, length, count;
  String get label => '$brand $model';
  static Map<String, dynamic>? _related;
  static Future<List<String>> related(String kind, String brand) async {
    _related ??=
        jsonDecode(await rootBundle.loadString('assets/remotes/related.json'))
            as Map<String, dynamic>;
    return List<String>.from(_related!['$kind|$brand'] ?? const []);
  }

  static final all = <String, CodeSet>{};
  static (List, List) _decode(String local, ByteData pack, String camera) {
    final rows = jsonDecode(local) as List;
    rows.addAll(
      jsonDecode(
            utf8.decode(
              gzip.decode(
                pack.buffer.asUint8List(pack.offsetInBytes, pack.lengthInBytes),
              ),
            ),
          )
          as List,
    );
    return (rows, jsonDecode(camera) as List);
  }

  static Future<void> load({bool background = false}) async {
    if (all.isNotEmpty) return;
    final local = await rootBundle.loadString('assets/remotes/index.json');
    final pack = await rootBundle.load('assets/openir/index.gz');
    final camera = await rootBundle.loadString('assets/cameras.json');
    final (rows, cameras) = background
        ? await Isolate.run(() => _decode(local, pack, camera))
        : _decode(local, pack, camera);
    for (final c in cameras) {
      _cameras[c[0]] = Map<String, String>.from(c.last);
      rows.add([c[0], 'Camera', c[1], c[2], -1, 0, 0, c.last.length]);
    }
    for (final row in rows) {
      final item = CodeSet(row);
      all[item.id] = item;
    }
  }

  // Keep only the active remote decoded. A chunk contains independent gzip members.
  static final _cameras = <String, Map<String, String>>{};
  static String? _active;
  static ByteData? _block;
  static String? _asset;
  static Map<String, String>? _cached;
  Future<Map<String, String>> commands() async {
    if (_active == id) return _cached!;
    if (chunk < 0) return _cameras[id]!;
    final open = id.startsWith('open/');
    final path = 'assets/${open ? 'openir' : 'remotes'}/$chunk.gz';
    final b = _asset == path ? _block! : await rootBundle.load(path);
    _block = b;
    _asset = path;
    final bytes = b.buffer.asUint8List(b.offsetInBytes + offset, length);
    final decoded = jsonDecode(utf8.decode(gzip.decode(bytes))) as Map;
    final result = open
        ? <String, String>{
            for (final e in (decoded['keys'] as Map).entries)
              e.key: pronto(decoded['source'][e.value]),
          }
        : Map<String, String>.from(decoded);
    _cached = result;
    _active = id;
    return result;
  }
}

(int, List<int>) packet(String encoded) {
  if (encoded.startsWith('r')) {
    final data = encoded.substring(1).split(',').map(int.parse).toList();
    return (data.first, data.sublist(1));
  }
  if (!encoded.startsWith('b')) throw const FormatException();
  final b = base64.decode(encoded.substring(1));
  if (b.length < 8 || b[0] != 0x26 || b[1] > 5) throw const FormatException();
  final end = 4 + b[2] + 256 * b[3];
  if (end > b.length) throw const FormatException();
  final v = <int>[];
  int pos = 4;
  while (pos < end) {
    int ticks = b[pos++];
    if (ticks == 0) {
      if (pos + 2 > b.length) throw const FormatException();
      ticks = b[pos++] * 256 + b[pos++];
    }
    v.add((ticks * 8192 / 269).round());
  }
  if (v.length.isEven && v.isNotEmpty) v.removeLast();
  return (
    38000,
    [
      for (int i = 0; i < b[1]; i++) ...[...v, 30000],
      ...v,
    ],
  );
}

String pronto(String hex) {
  final words = hex
      .trim()
      .split(RegExp(r'\s+'))
      .map((s) => int.parse(s, radix: 16))
      .toList();
  // A learned frame can end in a mark with no final idle space.
  final unpaired =
      words.length >= 7 && words[3] == 0 && words.length == 5 + 2 * words[2];
  if (words.length < 7 ||
      words.first != 0 ||
      words[1] == 0 ||
      (!unpaired && words.length != 4 + 2 * (words[2] + words[3]))) {
    throw const FormatException('Invalid Pronto signal');
  }
  final tick = words[1] * .241246;
  final hz = (1000000 / tick).round();
  final frequency = (hz - 38000).abs() < 350 ? 38000 : hz;
  final marks = words
      .sublist(4, unpaired ? words.length : words.length - 1)
      .map((v) => (v * tick).round())
      .join(',');
  return 'r$frequency,$marks';
}
