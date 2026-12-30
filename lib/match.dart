part of 'main.dart';

List<String> trialKeys(String kind, List<String> keys) {
  final available = {for (final k in keys) k.toLowerCase().trim(): k};
  final ranked = <String>[
    if (kind == 'TV' || kind == 'Receiver') ...[
      'Volume up',
      'Mute',
      'Vol+',
      'Vol up',
      'Volume+',
      'Volume down',
    ],
    if (kind == 'Camera') ...[
      'Menu',
      'Zoom in',
      'Snapshot',
      'Shutter',
      'Capture',
      'Photo',
      'Zoomout',
      'Zoom out',
      'Zoomin',
      'Zoomdown',
      'Zoomup',
      'Zoom up',
      'Zoom down',
      'W',
      'T',
      'Zoom+',
      'Up',
      'Play',
    ],
    if (kind == 'Fan') ...['Light', 'Speed', 'Fan', '1'],
    if (kind == 'Air conditioner') ...[
      'Cool 24°C',
      'Cool · auto · 24',
      'Temp up',
      'Temp+',
      'Mode',
      'Fan',
    ],
    if (kind == 'Lighting') ...['On', 'White', 'Brightness up'],
    'Menu',
    'Home',
    'Info',
    'Display',
    'Up',
    'Down',
    'Right',
    'Left',
    'Back',
    'Exit',
    'Play',
    'Pause',
    'Guide',
    'Return',
    'Brightness',
    'Brightness +',
    'Speed up',
    'Oscillate',
    'Swing',
    'Fan speed',
    'Red',
    'Blue',
    'Green',
    'White',
    'Dim',
    'Vol up',
    'Volume up',
    'Mute',
    'TV',
    'HDMI 1',
    'Channel up',
    'Ch+',
    'Ch up',
    'Input',
    'Source',
    'Power',
    'On',
    'Off',
    'Power on',
    'Power off',
    '1',
    '2',
  ];
  final candidates = <String>{
    for (final name in ranked)
      if (available[name.toLowerCase()] != null) available[name.toLowerCase()]!,
  };
  if (kind == 'Air conditioner') {
    final cooling = keys
        .where((k) => k.toLowerCase().startsWith('cool') && k.endsWith('24'))
        .firstOrNull;
    if (cooling != null) {
      return [cooling, ...candidates.where((s) => s != cooling)];
    }
  }
  return candidates.toList();
}

List<Choice> prioritizeSaved(List<Choice> items, Library library) {
  final saved = library.devices
      .map((v) => v.codeId.isEmpty ? v.profile.name : v.codeId)
      .toSet();
  bool known(Choice v) => saved.contains(v.entry?.id ?? v.profile.name);
  final rest = items.where((v) => !known(v)).toList();
  // Preserve the order of built-ins, then favor more complete button sets.
  final catalog = rest.where((v) => v.entry != null).toList()
    ..sort((a, b) {
      final bySize = b.entry!.count.compareTo(a.entry!.count);
      return bySize != 0 ? bySize : a.entry!.id.compareTo(b.entry!.id);
    });
  return [
    ...items.where(known),
    ...rest.where((v) => v.entry == null),
    ...catalog,
  ];
}

// First try one remote per brand, then revisit each brand's other models.
List<Choice> spreadBrands(List<Choice> ranked) {
  final rounds = <List<Choice>>[];
  final counts = <String, int>{};
  for (final item in ranked) {
    final round = counts[item.brand] ?? 0;
    if (round == rounds.length) rounds.add([]);
    rounds[round].add(item);
    counts[item.brand] = round + 1;
  }
  return rounds.expand((row) => row).toList();
}

enum _Range { brand, related, universal }

class MatchView extends StatefulWidget {
  const MatchView({
    super.key,
    required this.kind,
    required this.brand,
    required this.items,
    required this.ir,
    required this.control,
    required this.library,
    required this.onBack,
    required this.manual,
    required this.finish,
    required this.alternatives,
    this.learn,
    this.wider = const [],
  });
  final String kind, brand;
  final List<Choice> items, wider;
  final VoidCallback? learn;
  final bool ir;
  final Control control;
  final Library library;
  final VoidCallback onBack, manual;
  final ValueChanged<Appliance> finish;
  final List<Widget> alternatives;
  @override
  State<MatchView> createState() => _MatchViewState();
}

class _MatchViewState extends State<MatchView> {
  final scroll = ScrollController(keepScrollOffset: false);
  final server = TextEditingController(),
      secret = TextEditingController(),
      entity = TextEditingController(),
      room = TextEditingController(text: 'Living room');
  late final name = TextEditingController(
    text: '${widget.brand} ${categoryTitle(widget.kind)}'.trim(),
  );
  int i = 0, step = 0;
  bool loading = true, sending = false, confirming = false, matched = false;
  String? issue;
  bool get hub => !widget.ir;
  List<String> tests = [], options = [];
  final attempted = <Choice>{};
  final outcomes = <bool>{};
  bool reporting = false;
  bool transmitted = false;
  late _Range range;
  late List<Choice> candidates;
  List<Choice> related = [];
  List<Choice> get wider =>
      widget.wider.where((c) => !attempted.contains(c)).toList();
  String get displayBrand =>
      widget.brand.isEmpty ? 'Universal codes' : widget.brand;
  String get status => switch (range) {
    _Range.brand => 'Untested',
    _Range.related => 'Shared signals',
    _Range.universal => 'Universal search',
  };
  void start(_Range selection) {
    range = selection;
    if (range == _Range.brand || widget.brand.isEmpty) {
      rejected.clear();
      attempted.clear();
      transmitted = false;
      candidates = prioritizeSaved(widget.items, widget.library);
      if (widget.brand.isEmpty) candidates = spreadBrands(candidates);
    } else if (range == _Range.related) {
      candidates = related.where((c) => !attempted.contains(c)).toList();
    } else {
      candidates = spreadBrands(prioritizeSaved(wider, widget.library));
    }
    i = 0;
    prepare();
  }

  Future<void> findRelated() async {
    if (widget.wider.isEmpty || widget.brand.isEmpty) return;
    final byId = {
      for (final c in widget.wider)
        if (c.entry != null) c.entry!.id: c,
    };
    try {
      final ids = await CodeSet.related(widget.kind, widget.brand);
      if (mounted) {
        setState(
          () => related = [
            for (final id in ids)
              if (byId[id] != null) byId[id]!,
          ],
        );
      }
    } catch (_) {
      // The full category remains usable without the optional ranking index.
    }
  }

  final rejected = <String>{};
  Map<String, String>? signals;

  Choice get current => candidates[i];
  Appliance make() => Appliance(
    current.profile,
    name.text.trim(),
    room.text.trim(),
    codeId: current.entry?.id ?? '',
    address: hub ? server.text.trim() : '',
    key: hub ? secret.text.trim() : '',
    entity: hub ? entity.text.trim() : '',
  );
  @override
  void initState() {
    super.initState();
    start(widget.brand.isEmpty ? _Range.universal : _Range.brand);
    findRelated();
  }

  @override
  void dispose() {
    for (final t in [server, secret, entity, room, name]) {
      t.dispose();
    }
    scroll.dispose();
    super.dispose();
  }

  Future<void> prepare() async {
    if (scroll.hasClients) scroll.jumpTo(0);
    setState(() {
      loading = true;
      confirming = false;
      matched = false;
      step = 0;
      issue = null;
      tests = [];
      options = [];
    });
    try {
      while (i < candidates.length) {
        final map = await current.entry?.commands();
        final all = map?.keys.toList() ?? await make().keys();
        if (!mounted) return;
        signals = map;
        final distinct = <String>{};
        final ranked = trialKeys(widget.kind, all);
        // Only reject a signal after an explicit negative result. Two identical
        // first keys do not mean that the remaining controls are identical.
        final list = ranked.where((key) {
          final value = map?[key] ?? key;
          return !rejected.contains(value) && distinct.add(value);
        }).toList();
        if (list.isNotEmpty ||
            all.any((key) => !rejected.contains(map?[key]))) {
          options = all.where((key) => !rejected.contains(map?[key])).toList();
          tests = list.take(2).toList();
          break;
        }
        attempted.add(current);
        i++;
      }
    } catch (_) {
      issue = 'This profile could not load. Try another.';
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> chooseTest() async {
    final available = options
        .where(
          (k) => !tests
              .take(step)
              .any(
                (used) =>
                    k == used ||
                    (signals != null && signals![k] == signals![used]),
              ),
        )
        .toList();
    final key = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => FractionallySizedBox(
        heightFactor: .8,
        child: CommandPicker(available, title: 'Test a button'),
      ),
    );
    if (!mounted || key == null) return;
    setState(() {
      if (tests.isEmpty) {
        tests = [key];
      } else {
        final other = tests.indexOf(key);
        if (other > step) tests[other] = tests[step];
        tests[step] = key;
        if (step == 0 &&
            tests.length > 1 &&
            signals != null &&
            signals![tests.last] == signals![key]) {
          final replacement = available
              .where((v) => signals![v] != signals![key])
              .firstOrNull;
          if (replacement == null) {
            tests.removeLast();
          } else {
            tests[1] = replacement;
          }
        }
      }
      issue = null;
    });
  }

  Future<void> send() async {
    if (sending || loading || tests.isEmpty) return;
    setState(() {
      sending = true;
      issue = null;
    });
    try {
      if (hub && entity.text.trim().isEmpty) {
        throw const Failure('Enter your Broadlink remote entity.');
      }
      HapticFeedback.selectionClick();
      await widget.control.send(make(), tests[step]);
      if (mounted) {
        setState(() {
          confirming = true;
          transmitted = true;
        });
      }
    } catch (e) {
      issue = e is Failure
          ? e.message
          : 'Could not send. Check the connection or try another profile.';
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  Future<void> save() async {
    if (sending) return;
    setState(() {
      sending = true;
      issue = null;
    });
    try {
      final d = make();
      if (d.name.isEmpty ||
          d.room.isEmpty ||
          d.name.length > 50 ||
          d.room.length > 40) {
        throw const Failure('Enter a shorter name and room.');
      }
      await widget.library.add(d);
      if (mounted) HapticFeedback.lightImpact();
      if (mounted) widget.finish(d);
    } catch (e) {
      if (mounted) {
        setState(() {
          sending = false;
          issue = e is Failure ? e.message : 'Could not save. Try again.';
        });
      }
    }
  }

  void next() {
    if (!loading && !sending) {
      final signal = confirming ? (signals?[tests[step]]) : null;
      if (signal != null) rejected.add(signal);
      attempted.add(current);
      i++;
      prepare();
    }
  }

  Future<void> checkEmitter() async {
    String message;
    try {
      final ok = await widget.control.emitter();
      message = ok
          ? 'Emitter detected. Infrared has no return signal. Try a different button with the device switched on.'
          : 'No IR emitter detected. Choose Wi-Fi where available or connect a Broadlink hub.';
      if (ok &&
          i < candidates.length &&
          tests.isNotEmpty &&
          Platform.isAndroid) {
        final data = signals?[tests.first];
        final hz = data == null ? 38000 : packet(data).$1;
        final supported = await Control.ir.invokeMethod<bool>('supports', hz);
        if (supported == false) {
          message =
              'This phone cannot send the selected ${hz / 1000} kHz signal. Try another configuration.';
        }
      }
    } catch (_) {
      message =
          'Android could not check the transmitter. Try again or use a hub.';
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('IR transmitter'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  Widget reportButton(bool worked) => TextButton(
    onPressed: sending || reporting || outcomes.contains(worked)
        ? null
        : () => report(worked),
    child: Text(
      outcomes.contains(worked)
          ? 'Report sent'
          : worked
          ? 'Report a working match'
          : 'Report a compatibility issue',
    ),
  );

  Future<void> report(bool worked) async {
    final brand = widget.brand.isEmpty ? 'Unknown' : widget.brand;
    final route = hub ? 'Hub' : 'Phone';
    final outcome = worked ? 'Worked' : 'No match';
    final consent = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Share this result?'),
        content: Text(
          '${categoryTitle(widget.kind)} · $brand · $route · $outcome\n\nAirTrol counts these results to improve device support. No sign-in, room names, connection details or device IDs are included.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Send report'),
          ),
        ],
      ),
    );
    if (!mounted || consent != true) return;
    setState(() => reporting = true);
    try {
      final response = await requestJson(
        Uri.https(
          'br-late-grass-bisuhryh-compatibility.compute.c-5.ap-southeast-1.aws.neon.tech',
          '/report',
        ),
        method: 'POST',
        payload: {
          'kind': widget.kind,
          'brand': brand,
          'route': route,
          'result': outcome,
        },
      );
      if (response is! Map || response['ok'] != true) {
        throw const FormatException();
      }
      if (mounted) setState(() => outcomes.add(worked));
    } catch (_) {
      if (mounted) {
        context.say('Report could not be sent. You can keep testing offline.');
      }
    } finally {
      if (mounted) setState(() => reporting = false);
    }
  }

  Widget field(
    TextEditingController t,
    String label, {
    bool hide = false,
    int? limit,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: TextField(
      controller: t,
      enabled: !sending,
      obscureText: hide,
      enableSuggestions: false,
      autocorrect: false,
      maxLength: limit,
      decoration: InputDecoration(labelText: label),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final key = tests.isEmpty ? '' : tests[step];
    final ready = i < candidates.length;
    return page(
      context,
      categoryTitle(widget.kind),
      [
        Text(displayBrand, style: heading),
        gap,
        if (!matched && step == 0 && !confirming && !sending)
          ...widget.alternatives,
        if (issue != null)
          Text(issue!, style: TextStyle(color: context.accent)),
        if (matched) ...[
          Icon(Icons.check_circle_rounded, size: 64, color: context.accent),
          gap,
          const Center(
            child: Text(
              'Remote matched',
              style: TextStyle(fontSize: 23, fontWeight: FontWeight.w600),
            ),
          ),
          gap,
          Text(
            'You confirmed ${tests.length} ${tests.length == 1 ? 'button' : 'buttons'} on ${current.entry?.label ?? current.title}. Other buttons are untested.',
            textAlign: TextAlign.center,
          ),
          gap,
          field(name, 'Device name', limit: 50),
          field(room, 'Room', limit: 40),
          FilledButton(
            onPressed: sending ? null : save,
            child: const Text('Save remote'),
          ),
          TextButton(
            onPressed: sending ? null : next,
            child: const Text('Try another'),
          ),
          reportButton(true),
        ] else if (widget.items.isNotEmpty) ...[
          if (loading)
            const SizedBox(height: 280, child: Skeleton())
          else if (!ready) ...[
            Icon(Icons.settings_input_antenna, size: 48, color: context.accent),
            gap,
            const Text(
              'No match yet',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
            ),
            gap,
            Text(
              hub
                  ? 'Check that your hub faces the device and is available in Home Assistant.'
                  : 'Turn the device on. Aim the top of the phone at its receiver from close range.',
            ),
            gap,
            if (range == _Range.brand && related.isNotEmpty)
              FilledButton(
                onPressed: () => start(_Range.related),
                child: Text('Try shared codes (${related.length})'),
              ),
            if (widget.brand.isNotEmpty && wider.isNotEmpty)
              OutlinedButton(
                onPressed: () => start(_Range.universal),
                child: const Text('Try universal codes'),
              ),
            if (widget.learn != null)
              TextButton(
                onPressed: widget.learn,
                child: const Text('Learn with a Broadlink hub'),
              ),
            OutlinedButton(
              onPressed: () =>
                  start(widget.brand.isEmpty ? _Range.universal : _Range.brand),
              child: const Text('Start again'),
            ),
            if (transmitted) reportButton(false),
          ] else if (options.isNotEmpty) ...[
            Text(
              '$status · ${current.entry?.label ?? current.title}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              'Configuration ${i + 1} of ${candidates.length}',
              style: TextStyle(color: context.sub),
            ),
            gap,
            LinearProgressIndicator(
              value: (i + 1) / candidates.length,
              minHeight: 3,
              borderRadius: BorderRadius.circular(4),
            ),
            gap,
            if (hub && step == 0 && !confirming) ...[
              const Text(
                'This phone needs a compatible Broadlink hub. Use your own Home Assistant server.',
              ),
              gap,
              field(server, 'HTTPS server URL'),
              field(secret, 'Access token', hide: true),
              EntityPicker(Profile.hub, server, secret, entity, () {}),
              field(entity, 'remote.broadlink'),
            ],
            if (tests.isEmpty) ...[
              const Text(
                'Choose a button you recognize. You can test it before saving the remote.',
              ),
              gap,
              FilledButton(
                onPressed: chooseTest,
                child: const Text('Choose a test button'),
              ),
            ] else
              Entrance(
                key: ValueKey((i, step, confirming)),
                child: Column(
                  children: [
                    const SizedBox(height: 12),
                    Text(
                      confirming
                          ? 'Did it respond?'
                          : step == 1
                          ? 'Check one more key'
                          : hub
                          ? 'Test with the hub'
                          : 'Point at your device',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 23,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    gap,
                    Text(
                      confirming
                          ? 'Did “$key” work as expected?'
                          : widget.kind == 'Camera'
                          ? 'Use your own camera in remote mode. A shutter test takes a photo.'
                          : 'Tap the button once and watch for a response.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: context.sub),
                    ),
                    const SizedBox(height: 26),
                    Tactile(
                      child: SizedBox.square(
                        dimension: 150,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            shape: const CircleBorder(),
                            padding: const EdgeInsets.all(14),
                          ),
                          onPressed: sending ? null : send,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(switch (key) {
                                'Volume up' => Icons.volume_up_rounded,
                                'Mute' => Icons.volume_off,
                                'Power' => Icons.power_settings_new,
                                _ => deviceIcon(widget.kind),
                              }, size: 35),
                              const SizedBox(height: 8),
                              Text(
                                sending ? 'Sending…' : key,
                                textAlign: TextAlign.center,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            if (!confirming && tests.isNotEmpty && options.length > 1)
              TextButton(
                onPressed: sending ? null : chooseTest,
                child: const Text('Test a different button'),
              ),
            if (confirming)
              FilledButton(
                onPressed: sending
                    ? null
                    : () => setState(() {
                        confirming = false;
                        if (step + 1 < tests.length) {
                          step++;
                        } else {
                          HapticFeedback.lightImpact();
                          matched = true;
                        }
                      }),
                child: const Text('Yes, it worked'),
              ),
            TextButton(
              onPressed: sending ? null : next,
              child: Text(
                confirming ? 'No, try another' : 'Skip configuration',
              ),
            ),
          ] else
            TextButton(onPressed: next, child: const Text('Try another')),
          Divider(color: context.edge),
          if (!loading && !confirming && !hub && step == 0)
            TextButton(
              onPressed: sending ? null : checkEmitter,
              child: const Text('Check IR transmitter'),
            ),
          if (ready &&
              !loading &&
              !confirming &&
              step == 0 &&
              widget.brand.isNotEmpty &&
              wider.isNotEmpty &&
              range != _Range.universal)
            TextButton(
              onPressed: sending ? null : () => start(_Range.universal),
              child: const Text('Try universal codes'),
            ),
          if (ready && !loading && !confirming && transmitted && step == 0)
            reportButton(false),
          TextButton(
            onPressed: sending ? null : widget.manual,
            child: const Text('Choose a model manually'),
          ),
        ] else if (widget.alternatives.isEmpty)
          const Text('Direct infrared needs a phone with an IR emitter.'),
      ],
      onBack: widget.onBack,
      controller: scroll,
    );
  }
}
