part of 'main.dart';

Future<String?> ask(
  BuildContext c,
  String title,
  String initial, {
  bool hide = false,
  int limit = 40,
}) async {
  String value = initial;
  return showDialog<String>(
    context: c,
    builder: (x) => AlertDialog(
      title: Text(title),
      content: TextFormField(
        initialValue: initial,
        autofocus: true,
        maxLength: limit,
        obscureText: hide,
        autocorrect: false,
        enableSuggestions: false,
        onChanged: (v) => value = v,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(x),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (value.trim().isNotEmpty) Navigator.pop(x, value.trim());
          },
          child: const Text('Continue'),
        ),
      ],
    ),
  );
}

Future<bool> confirm(BuildContext c, String title, String message) async =>
    await showDialog<bool>(
      context: c,
      builder: (x) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(x, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(x, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    ) ??
    false;
Future<void> guard(BuildContext c, Future<void> Function() work) async {
  try {
    await work();
  } catch (e) {
    if (c.mounted) {
      c.say(
        e is Failure
            ? e.message
            : 'Could not complete this request. Check your connection and try again.',
      );
    }
  }
}

Future<String?> pickKey(BuildContext c, Appliance d) async {
  final keys = await d.keys();
  if (!c.mounted) return null;
  return showModalBottomSheet<String>(
    context: c,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => FractionallySizedBox(
      heightFactor: .78,
      child: CommandPicker(keys, title: 'Choose key'),
    ),
  );
}

Future<void> reconnect(
  BuildContext c,
  Appliance d,
  Library data,
  Control driver,
) async {
  final local = [Profile.sony, Profile.wled].contains(d.profile);
  final a = await ask(
    c,
    local ? 'Local IPv4 address' : 'Home Assistant HTTPS URL',
    '',
    limit: 250,
  );
  if (a == null || !c.mounted) return;
  final token = d.profile == Profile.wled
      ? ''
      : await ask(
          c,
          local ? 'TV key · local HTTP' : 'Access token',
          '',
          hide: true,
          limit: 2048,
        );
  if (token == null || !c.mounted) return;
  final entity = local
      ? ''
      : await ask(c, 'Home Assistant entity', '', limit: 120);
  if (entity == null || !c.mounted) return;
  final group = d.profile == Profile.hub
      ? await ask(c, 'Device group', '')
      : '';
  if (group == null || !c.mounted) return;
  final test = await pickKey(c, d);
  if (test == null || !c.mounted) return;
  if (!await confirm(
        c,
        'Test $test?',
        'Only continue on a trusted network with your own device.',
      ) ||
      !c.mounted) {
    return;
  }
  await guard(c, () async {
    final temp = Appliance.read({
      ...d.toJson(),
      'address': a,
      'key': token,
      'entity': entity,
      'group': group,
    });
    await driver.send(temp, test);
    if (!c.mounted ||
        !await confirm(
          c,
          'Did it respond?',
          'Save the connection on this phone.',
        )) {
      return;
    }
    d
      ..address = a
      ..entity = entity
      ..key = token
      ..group = group;
    await data.save();
  });
}

Future<void> shareRemote(BuildContext c, Appliance d, Library data) async {
  if (!await confirm(
        c,
        'Share ${d.name}?',
        'A signed-in household member can import a copy with the code. Includes room and custom keys. Network credentials stay here. Imported copies cannot be recalled.',
      ) ||
      !c.mounted) {
    return;
  }
  await guard(c, () async {
    final result = await data.account.cloud('share', payload: portable(d));
    if (!c.mounted) return;
    final code = result['code'] as String;
    await showDialog(
      context: c,
      builder: (x) => AlertDialog(
        title: const Text('One-time code'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SelectableText(code),
            gap,
            const Text('Expires in 24 hours. Share privately with one person.'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(x),
            child: const Text('Done'),
          ),
          FilledButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: code));
              Navigator.pop(x);
            },
            child: const Text('Copy code'),
          ),
        ],
      ),
    );
  });
}

class SyncPage extends StatefulWidget {
  final Library data;
  const SyncPage(this.data, {super.key});
  @override
  State<SyncPage> createState() => _SyncPageState();
}

class _SyncPageState extends State<SyncPage> {
  bool busy = false;
  Future<void> sync(String op) async {
    if (busy) return;
    setState(() => busy = true);
    final data = widget.data;
    await guard(context, () async {
      String? code;
      if (op == 'join') {
        code = await ask(context, 'One-time code', '');
        if (code == null) return;
      } else {
        final msg = switch (op) {
          'save' =>
            'Replace the cloud copy with this phone’s devices and routines?',
          'restore' =>
            'Merge saved remotes and routines into this phone? Matching layouts and routines will be updated.',
          _ =>
            'Remove your cloud backup and any unused codes? Local devices stay on this phone.',
        };
        if (!await confirm(context, 'Continue?', msg)) return;
      }
      final result = await data.account.cloud(
        op,
        payload: op == 'save' ? data.backup() : null,
        invitation: code,
      );
      if (op == 'restore') {
        if (result['devices'] == null) {
          throw const Failure('No cloud backup found.');
        }
        await data.merge(result);
      } else if (op == 'join') {
        final d = importRemote(result);
        if (!mounted ||
            !await confirm(
              context,
              'Add ${d.name}?',
              '${d.label} · ${d.room}. This code is now used.',
            )) {
          return;
        }
        await data.merge({
          'devices': [result],
        }, shared: true);
      }
      if (mounted) {
        context.say(switch (op) {
          'save' => 'Backup saved.',
          'clear' => 'Cloud data cleared.',
          'restore' => 'Remotes restored.',
          'join' => 'Remote added.',
          _ => 'Done.',
        });
      }
    });
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => page(context, 'Sync and sharing', [
    const Text('Your remotes', style: heading),
    gap,
    const Text(
      'Back up manually to your Neon account. Network addresses, passwords and tokens stay on this phone. Reconnect Wi-Fi devices after restoring.',
    ),
    gap,
    if (busy) const LinearProgressIndicator(),
    for (final (op, label, icon) in [
      ('save', 'Back up now', Icons.cloud_upload_outlined),
      ('restore', 'Restore and merge', Icons.cloud_download_outlined),
      ('join', 'Enter sharing code', Icons.group_add_outlined),
      ('clear', 'Delete backup and unused codes', Icons.delete_outline),
    ])
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(icon),
        title: Text(label),
        onTap: busy ? null : () => sync(op),
      ),
    gap,
    const Text(
      'To share one remote, open its device menu and choose Share a copy.',
    ),
  ]);
}

class Editor extends StatefulWidget {
  final Library data;
  final Appliance d;
  const Editor(this.data, this.d, {super.key});
  @override
  State<Editor> createState() => _EditorState();
}

class _EditorState extends State<Editor> {
  Appliance get d => widget.d;
  late final order = [...d.shortcuts], aliases = {...d.aliases};
  late int cols = d.columns;
  late String name = d.name, room = d.room;

  Iterable<LayoutTemplate> get layouts =>
      widget.data.layouts.where((layout) => layout.kind == d.kind);

  void preview() {
    final draft = Appliance.read(d.toJson())
      ..name = name
      ..room = room
      ..columns = cols;
    draft.shortcuts..clear()..addAll(order);
    draft.aliases..clear()..addAll(aliases);
    Navigator.push(context, MaterialPageRoute(
      builder: (_) => remoteView(draft, Control(), Library(preview:true), preview:true),
    ));
  }

  Future<void> saveTemplate() async {
    final title = await ask(context, 'Layout name', '', limit: 28);
    if (title == null || !mounted) return;
    if (layouts.any((v) => v.name.toLowerCase() == title.toLowerCase()) &&
        !await confirm(context, 'Replace layout?', title)) {
      return;
    }
    if (!mounted) return;
    await widget.data.updateLayout(LayoutTemplate(title, d.kind, cols, order, aliases));
    if (mounted) setState(() {});
  }

  Future<void> applyTemplate(LayoutTemplate source) async {
    final next = source.compatible(await d.keys());
    if (!mounted) return;
    final missing = source.keys.length - next.keys.length;
    if (source.keys.isNotEmpty && next.keys.isEmpty) {
      throw const Failure('This remote has none of those keys.');
    }
    if (missing > 0 && !await confirm(context, 'Use matching keys?',
        '$missing unavailable. Apply the ${next.keys.length} supported keys?')) {
      return;
    }
    if (!mounted) return;
    setState(() {
      order..clear()..addAll(next.keys);
      aliases..clear()..addAll(next.aliases);
      cols = next.columns;
    });
    context.say('Layout applied. Save to keep your changes.');
  }
  @override
  Widget build(BuildContext context) => page(context, 'Customize remote', [
    TextFormField(
      initialValue: name,
      maxLength: 38,
      decoration: const InputDecoration(labelText: 'Device name'),
      onChanged: (v) => name = v.trim(),
    ),
    gap,
    TextFormField(
      initialValue: room,
      maxLength: 30,
      decoration: const InputDecoration(labelText: 'Room'),
      onChanged: (v) => room = v.trim(),
    ),
    gap,
    const Text('Layout'),
    gap,
    SegmentedButton<int>(
      showSelectedIcon: false,
      segments: const [
        ButtonSegment(value: 0, label: Text('Original')),
        ButtonSegment(value: 2, label: Text('2 wide')),
        ButtonSegment(value: 3, label: Text('3 wide')),
      ],
      selected: {cols},
      onSelectionChanged: (v) {
        HapticFeedback.selectionClick();
        setState(() => cols = v.first);
      },
    ),
    if (d.profile != Profile.pointer && (cols != 0 || d.profile != Profile.ptz))
      TextButton.icon(
        icon: const Icon(Icons.visibility_outlined),
        onPressed: preview,
        label: const Text('Preview layout'),
    ),
    gap,
    ExpansionTile(
      key: PageStorageKey('layouts-${d.id}'),
      tilePadding: EdgeInsets.zero,
      title: const Text('Saved layouts'),
      subtitle: Text('Reuse a layout on another ${d.kind.toLowerCase()} remote.'),
      children: [
        for (final layout in layouts)
          ListTile(
            title: Text(layout.name),
            subtitle: Text('${layout.keys.length} quick keys'),
            onTap: () => guard(context, () => applyTemplate(layout)),
            trailing: IconButton(
              tooltip: 'Delete layout',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => guard(context, () async {
                if (!await confirm(context, 'Delete layout?', layout.name) || !mounted) return;
                await widget.data.updateLayout(layout, remove: true);
                if (mounted) setState(() {});
              }),
            ),
          ),
        TextButton.icon(onPressed: () => guard(context, saveTemplate),
          icon: const Icon(Icons.add), label: const Text('Save as template')),
      ],
    ),
    gap,
    const Text(
      'Quick keys',
      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
    ),
    const Text('Choose a key to rename it. Use the arrows to move it.'),
    for (final (i, k) in order.indexed)
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(aliases[k] ?? k),
        subtitle: aliases[k] == null ? null : Text(k),
        onTap: () async {
          final value = await ask(
            context,
            'Button label',
            aliases[k] ?? k,
            limit: 18,
          );
          if (value != null && mounted) setState(() => aliases[k] = value);
        },
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final delta in [-1, 1])
              IconButton(
                tooltip: delta < 0 ? 'Move up' : 'Move down',
                onPressed: i + delta < 0 || i + delta >= order.length
                    ? null
                    : () => setState(() {
                        order.removeAt(i);
                        order.insert(i + delta, k);
                      }),
                icon: Icon(
                  delta < 0
                      ? Icons.keyboard_arrow_up
                      : Icons.keyboard_arrow_down,
                ),
              ),
            IconButton(
              tooltip: 'Unpin',
              onPressed: () => setState(() {
                order.removeAt(i);
                aliases.remove(k);
              }),
              icon: const Icon(Icons.remove_circle_outline),
            ),
          ],
        ),
      ),
    gap,
    OutlinedButton(
      onPressed: () async {
        final k = await pickKey(context, d);
        if (k != null && mounted && !order.contains(k)) {
          setState(() {
            order.add(k);
            if (cols == 0) cols = 2;
          });
        }
      },
      child: const Text('Add quick key'),
    ),
    if (d.profile == Profile.hub)
      OutlinedButton(
        onPressed: () async {
          final k = await ask(context, 'Learn new IR command', '');
          if (k == null || !context.mounted) return;
          if (!await confirm(
                context,
                'Ready to learn?',
                'Aim the original remote at your hub and press the button after confirming.',
              ) ||
              !context.mounted) {
            return;
          }
          await guard(context, () async {
            await networkCommand(d, k, learn: true);
            if (!d.learned.contains(k)) d.learned.add(k);
            await widget.data.save();
            if (mounted) setState(() {});
          });
        },
        child: const Text('Learn infrared key'),
      ),
    gap,
    FilledButton(
      onPressed: () => guard(context, () async {
        if (name.isEmpty ||
            room.isEmpty ||
            widget.data.devices.any(
              (v) =>
                  v != d &&
                  v.room.toLowerCase() == room.toLowerCase() &&
                  v.name.toLowerCase() == name.toLowerCase(),
            )) {
          throw const Failure('Use a unique device name within this room.');
        }
        final old = Appliance.read(d.toJson());
        d.name = name;
        d.room = room;
        d.columns = cols;
        d.shortcuts
          ..clear()
          ..addAll(order);
        d.aliases
          ..clear()
          ..addAll(aliases);
        try {
          await widget.data.save();
          if (mounted) HapticFeedback.lightImpact();
        } catch (_) {
          d.name = old.name;
          d.room = old.room;
          d.columns = old.columns;
          d.shortcuts
            ..clear()
            ..addAll(old.shortcuts);
          d.aliases
            ..clear()
            ..addAll(old.aliases);
          rethrow;
        }
        if (context.mounted) Navigator.pop(context);
      }),
      child: const Text('Save layout'),
    ),
  ]);
}

class Routines extends StatefulWidget {
  final Library data;
  final Control driver;
  final bool compact;
  final VoidCallback addDevice;
  final String? room;
  const Routines(this.data, this.driver, {super.key, required this.addDevice,
      this.compact = false, this.room});
  @override
  State<Routines> createState() => _RoutinesState();
}

class _RoutinesState extends State<Routines> {
  Routine? running;
  bool stop = false;
  Future<void> run(Routine r) async {
    if (running != null) return;
    if (!await confirm(context, 'Run ${r.name}?', describe(r)) ||
        !mounted ||
        running != null) {
      return;
    }
    setState(() {
      running = r;
      stop = false;
    });
    await guard(context, () async {
      await r.run(widget.data, widget.driver, () => !mounted || stop);
      if (mounted && !stop) HapticFeedback.lightImpact();
      if (mounted) context.say(stop ? 'Routine stopped.' : 'Commands sent.');
    });
    if (mounted) setState(() => running = null);
  }

  String describe(Routine r) => r.steps
      .map(
        (s) =>
            '${widget.data.devices.where((d) => d.id == s.id).firstOrNull?.name ?? "Missing device"} · ${s.key}',
      )
      .join('\n');
  Future<void> edit([Routine? original]) async {
    final steps = [...?original?.steps];
    String name = original?.name ?? '';
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (c) => StatefulBuilder(
          builder: (c, update) => page(c, 'Edit routine', [
            TextFormField(
              initialValue: name,
              maxLength: 32,
              decoration: const InputDecoration(labelText: 'Routine name'),
              onChanged: (v) => name = v.trim(),
            ),
            gap,
            for (final (i, s) in steps.indexed)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  widget.data.devices
                          .where((d) => d.id == s.id)
                          .firstOrNull
                          ?.name ??
                      'Missing device',
                ),
                subtitle: Text(s.key),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButton<int>(
                      value: s.pause,
                      items: [
                        for (int j = 0; j <= 10; j++)
                          DropdownMenuItem(value: j, child: Text('${j}s')),
                      ],
                      onChanged: (delay) => update(
                        () => steps[i] = (id: s.id, key: s.key, pause: delay!),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Remove step',
                      onPressed: () => update(() => steps.removeAt(i)),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
            if (steps.length < 20) ...[
              gap,
              const Text(
                'Choose a device to add an action. The delay applies before the next action.',
              ),
              for (final d in widget.data.devices)
                ListTile(
                  leading: Icon(deviceIcon(d.kind)),
                  title: Text(d.name),
                  subtitle: Text(d.room),
                  enabled: !d.reconnect && d.profile != Profile.pointer,
                  onTap: () async {
                    final k = await pickKey(c, d);
                    if (k != null && c.mounted) {
                      update(() => steps.add((id: d.id, key: k, pause: 1)));
                    }
                  },
                ),
            ],
            gap,
            FilledButton(
              onPressed: () {
                if (name.isEmpty ||
                    steps.isEmpty ||
                    widget.data.routines.any(
                      (r) => r != original && r.name == name,
                    )) {
                  c.say('Use a unique name and at least one action.');
                  return;
                }
                Navigator.pop(c, true);
              },
              child: const Text('Save routine'),
            ),
          ]),
        ),
      ),
    );
    if (saved == true && mounted) {
      setState(() {
        widget.data.routines.remove(original);
        widget.data.routines.add(Routine(name, steps));
      });
      await widget.data.save();
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
    if (!widget.compact) ...[
      if (widget.data.routines.isEmpty) ...[
        Icon(Icons.playlist_play_rounded, size: 70, color: context.accent),
        gap,
        const Text('Build a sequence', style: sectionTitle),
        const SizedBox(height: 8),
        const Text('For movie night, turn on the TV, wait a moment, then switch inputs.'),
      ] else
        const Text('Keep this screen open and point your phone at any infrared devices.'),
      gap,
    ],
    for (final r in widget.room != null
        ? widget.data.inRoom(widget.room!)
        : widget.compact ? widget.data.routines.take(3) : widget.data.routines) ...[
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(r.name),
        subtitle: Text(widget.compact ? '${r.steps.length} actions' : describe(r)),
        onTap: running == null ? () => widget.compact ? run(r) : edit(r) : null,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!widget.compact) IconButton(
              tooltip: 'Delete routine',
              icon: const Icon(Icons.delete_outline),
              onPressed: running != null
                  ? null
                  : () async {
                      if (await confirm(context, 'Delete routine?', r.name) &&
                          mounted) {
                        setState(() => widget.data.routines.remove(r));
                        await widget.data.save();
                      }
                    },
            ),
            IconButton.filled(
              tooltip: running == r ? 'Stop routine' : 'Run routine',
              icon: Icon(running == r ? Icons.stop : Icons.play_arrow),
              onPressed: running == null
                  ? () => run(r)
                  : running == r
                  ? () => setState(() => stop = true)
                  : null,
            ),
          ],
        ),
      ),
      Divider(color: context.edge),
    ],
    if (!widget.compact) ...[
      gap,
      if (widget.data.devices.any((d) => !d.reconnect && d.profile != Profile.pointer))
        FilledButton.icon(onPressed: running == null ? () => edit() : null,
          icon: const Icon(Icons.add), label: const Text('New routine'))
      else
        OutlinedButton.icon(onPressed: widget.addDevice, icon: const Icon(Icons.settings_remote_outlined),
          label: const Text('Add a device')),
    ],
  ]);
}
