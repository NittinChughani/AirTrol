import 'dart:convert';
import 'dart:io';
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
  static final all = <String, CodeSet>{};
  static Future<void> load() async {
    if (all.isNotEmpty) return;
    final rows =
        jsonDecode(await rootBundle.loadString('assets/remotes/index.json'))
            as List;
    for (final row in rows) {
      final item = CodeSet(row);
      all[item.id] = item;
    }
  }

  // Keep only the active remote decoded. A chunk contains independent gzip members.
  static String? _active;
  static Map<String, String>? _cached;
  Future<Map<String, String>> commands() async {
    if (_active == id) return _cached!;
    final b = await rootBundle.load('assets/remotes/$chunk.gz');
    final bytes = b.buffer.asUint8List(b.offsetInBytes + offset, length);
    final result = Map<String, String>.from(
      jsonDecode(utf8.decode(gzip.decode(bytes))),
    );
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
