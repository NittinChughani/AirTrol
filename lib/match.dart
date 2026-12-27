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
  final saved = library.devices.map((v) =>
      v.codeId.isEmpty ? v.profile.name : v.codeId).toSet();
  bool known(Choice v) => saved.contains(v.entry?.id ?? v.profile.name);
  return [...items.where(known), ...items.where((item) => !known(item))];
}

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
  });
  final String kind, brand;
  final List<Choice> items;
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
  final server = TextEditingController(),
      secret = TextEditingController(),
      entity = TextEditingController(),
      room = TextEditingController(text: 'Living room');
  late final name = TextEditingController(
    text: '${widget.brand} ${categoryTitle(widget.kind)}',
  );
  int i = 0, step = 0;
  bool loading = true, sending = false, confirming = false, matched = false;
  String? issue;
  bool get hub => !widget.ir;
  List<String> tests = [], options = [];
  final seen = <String>{};
  final rejected = <String>{};
  Map<String, String>? signals;
  late final candidates = prioritizeSaved(widget.items, widget.library);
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
    prepare();
  }

  @override
  void dispose() {
    for (final t in [server, secret, entity, room, name]) {
      t.dispose();
    }
    super.dispose();
  }

  Future<void> prepare() async {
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
      while (i < widget.items.length) {
        final map = await current.entry?.commands();
        final all = map?.keys.toList() ?? await make().keys();
        if (!mounted) return;
        signals = map;
        final ranked = trialKeys(widget.kind, all);
        final list = ranked.where((key) => !rejected.contains(map?[key])).toList();
        if (ranked.isNotEmpty && list.isEmpty) {
          i++;
          continue;
        }
        if (list.isEmpty && all.isNotEmpty) {
          options = all;
          break;
        }
        if (list.isNotEmpty) {
          final fingerprint = map == null
              ? current.profile.name
              : list.take(2).map((k) => map[k]).join('|');
          if (seen.add(fingerprint)) {
            options = all;
            tests = list.take(2).toList();
            break;
          }
        }
        i++;
      }
    } catch (_) {
      issue = 'This profile could not load. Try another.';
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> chooseTest() async {
    final available = options
        .where((k) => !tests.take(step).contains(k))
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
      if (mounted) setState(() => confirming = true);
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
      i++;
      prepare();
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
    final ready = i < widget.items.length;
    return page(context, categoryTitle(widget.kind), [
      Text(widget.brand, style: heading),
      gap,
      if (!matched && step == 0 && !confirming && !sending)
        ...widget.alternatives,
      if (issue != null) Text(issue!, style: TextStyle(color: context.accent)),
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
      ] else if (widget.items.isNotEmpty) ...[
        if (loading)
          const SizedBox(height: 280, child: Skeleton())
        else if (!ready) ...[
          const Text(
            'No more matching configurations. Check the brand, aim closer or choose a model manually.',
          ),
          gap,
          OutlinedButton(
            onPressed: () {
              seen.clear();
              rejected.clear();
              i = 0;
              prepare();
            },
            child: const Text('Start again'),
          ),
        ] else if (options.isNotEmpty) ...[
          Text(
            'Configuration ${i + 1} of ${widget.items.length}',
            style: TextStyle(color: context.sub),
          ),
          gap,
          LinearProgressIndicator(
            value: (i + 1) / widget.items.length,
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
            child: Text(confirming ? 'No, try another' : 'Skip configuration'),
          ),
        ] else
          TextButton(onPressed: next, child: const Text('Try another')),
        Divider(color: context.edge),
        TextButton(
          onPressed: sending ? null : widget.manual,
          child: const Text('Choose a model manually'),
        ),
      ] else if (widget.alternatives.isEmpty)
        const Text('Direct infrared needs a phone with an IR emitter.'),
    ], onBack: widget.onBack);
  }
}
