part of 'main.dart';

class CommandPicker extends StatefulWidget {
  final List<String> commands;
  final String title;
  const CommandPicker(this.commands, {super.key, this.title = "Test command"});
  @override
  State<CommandPicker> createState() => _CommandPickerState();
}

class _CommandPickerState extends State<CommandPicker> {
  String q = '';
  @override
  Widget build(BuildContext context) {
    final options = widget.commands.where((c) => matches(c, q)).toList();
    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        20,
        24,
        MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: Text(widget.title, style: heading)),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          gap,
          TextField(
            onChanged: (s) => setState(() => q = s),
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Search commands',
            ),
          ),
          gap,
          if (options.isEmpty) const Text('No matching commands.'),
          Expanded(
            child: ListView.builder(
              key: ValueKey(q),
              itemCount: options.length,
              itemBuilder: (c, i) => ListTile(
                title: Text(options[i]),
                onTap: () => Navigator.pop(context, options[i]),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String transmission(Appliance d, String key) =>
    d.online ? 'Sent via ${d.link} · $key' : 'Sent by IR · $key';

class Keypad extends StatefulWidget {
  final bool preview;
  final Appliance item;
  final Control control;
  final Library data;
  const Keypad(this.item, this.control, this.data, {super.key, this.preview = false});
  @override
  State<Keypad> createState() => _KeypadState();
}

class _KeypadState extends State<Keypad> {
  Appliance get d => widget.item;
  late final loaded = d.keys();
  final search = TextEditingController();
  bool failed = false;
  String? status, mode;
  bool busy = false, editing = false;
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<void> press(String key) async {
    if (busy) return;
    HapticFeedback.selectionClick();
    if (widget.preview) {
      setState(() => status = 'Preview · $key');
      return;
    }
    if (editing) {
      final previous = [...d.shortcuts];
      setState(() {
        busy = true;
        if (!d.shortcuts.remove(key)) d.shortcuts.add(key);
      });
      try {
        await widget.data.save();
      } catch (_) {
        d.shortcuts
          ..clear()
          ..addAll(previous);
        if (mounted) context.say('Could not save your shortcuts.');
      } finally {
        if (mounted) setState(() => busy = false);
      }
      return;
    }
    setState(() {
      busy = true;
      status = 'Sending…';
      failed = false;
    });
    try {
      await widget.control.send(d, key);
      status = transmission(d,key);
    } catch (e) {
      failed = true;
      if (mounted) HapticFeedback.mediumImpact();
      status = e is Failure ? e.message : 'Could not transmit this command.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.preview ? 'Layout preview' : d.name),
      actions: widget.preview ? null : [
        if (!editing)
          FutureBuilder<List<String>>(
            future: loaded,
            builder: (c, s) => s.hasData && hasPad(s.data!)
                ? padButton(c, d, s.data!, widget.control)
                : const SizedBox.shrink(),
          ),
        TextButton(
          onPressed: busy
              ? null
              : () => setState(() {
                  editing = !editing;
                  status = null;
                  mode = null;
                  search.clear();
                }),
          child: Text(editing ? 'Done' : 'Edit keys'),
        ),
      ],
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: FutureBuilder<List<String>>(
            future: loaded,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const Text('Profile unavailable. Add a new remote.');
              }
              if (!snapshot.hasData) {
                return const Skeleton();
              }
              final keys = snapshot.data!;
              final groups = keys
                  .where((k) => k.contains(' · '))
                  .map((k) => k.split(' · ').first)
                  .toSet();
              final filtered = keys
                  .where(
                    (k) =>
                        matches(k, search.text) &&
                        (mode == null || k.startsWith('$mode · ')),
                  )
                  .toList();
              final pins = d.shortcuts.where(filtered.contains).toList();
              if (!editing) {
                filtered.removeWhere(pins.contains);
                filtered.insertAll(0, pins);
              }
              final large =
                  keys.any((e) => e.length > 12) ||
                  MediaQuery.textScalerOf(context).scale(16) > 19;
              const arrows = {
                'Up': Icons.keyboard_arrow_up_rounded,
                'Left': Icons.keyboard_arrow_left_rounded,
                'Right': Icons.keyboard_arrow_right_rounded,
                'Down': Icons.keyboard_arrow_down_rounded,
              };
              final center = filtered
                  .where((k) => k == 'Enter' || k == 'OK')
                  .firstOrNull;
              final pad =
                  d.columns == 0 &&
                  !large &&
                  !editing &&
                  center != null &&
                  arrows.keys.every(filtered.contains) &&
                  filtered.length >= 9 &&
                  pins.every((k) => !arrows.containsKey(k) && k != center) &&
                  pins.length <= 3;
              if (pad) {
                filtered.removeWhere(
                  (k) => arrows.containsKey(k) || k == center,
                );
                filtered.insert(1, 'Up');
                filtered.insertAll(3, ['Left', center, 'Right']);
                filtered.insert(7, 'Down');
              }
              final compact =
                  MediaQuery.sizeOf(context).height -
                      MediaQuery.viewInsetsOf(context).bottom <
                  480;
              return Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!compact)
                      Text(
                        d.label,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 20,
                          letterSpacing: -.6,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    const SizedBox(height: 6),
                    if (failed && !editing)
                      TextButton(onPressed: () => diagnoseRemote(context, d,
                        widget.control, widget.data), child: const Text('Check connection')),
                    if (!compact || editing || failed || status != null || widget.preview)
                      Semantics(liveRegion: true, child: Text(
                        editing
                            ? 'Tap keys to pin or unpin them. No signal will be sent.'
                            : widget.preview ? (status ?? 'Preview only · No signal will be sent.') : status ??
                                  '${d.room} · ${d.link} · ${keys.length} keys',
                        style: TextStyle(
                          color: editing || status != null
                              ? context.accent
                              : context.sub,
                        ),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      )),
                    gap,
                    TextField(
                      controller: search,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search),
                        hintText: 'Find a command',
                        suffixIcon: search.text.isEmpty
                            ? null
                            : IconButton(
                                onPressed: () => setState(search.clear),
                                icon: const Icon(Icons.close),
                              ),
                      ),
                    ),
                    if (!compact && groups.length > 1)
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final group in <String?>[null, ...groups])
                              Padding(
                                padding: const EdgeInsets.only(
                                  right: 8,
                                  top: 10,
                                ),
                                child: ChoiceChip(
                                  label: Text(group ?? 'All'),
                                  selected: mode == group,
                                  onSelected: (_) =>
                                      setState(() => mode = group),
                                ),
                              ),
                          ],
                        ),
                      ),
                    gap,
                    if (filtered.isEmpty) const Text('No matching commands.'),
                    Expanded(
                      child: GridView.builder(
                        key: ValueKey((mode, search.text, editing)),
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        itemCount: filtered.length,
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: MediaQuery.textScalerOf(context).scale(16) > 23 ? 2 : d.columns == 0
                              ? (large ? 2 : 3)
                              : d.columns,
                          mainAxisExtent: large ? math.max(86.0, MediaQuery.textScalerOf(context).scale(36) + 34) : 72,
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                        ),
                        itemBuilder: (context, i) {
                          final k = filtered[i], starred = pins.contains(k);
                          final mid = pad && k == center;
                          final power =
                              k.toLowerCase() == 'power' ||
                              k.toLowerCase() == 'off';
                          return Tactile(
                            child: Tooltip(
                              message: k == 'Back' ? 'Remote back' : k,
                              child: FilledButton(
                                style: FilledButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(
                                      mid ? 40 : 20,
                                    ),
                                  ),
                                  side: BorderSide(
                                    color: starred
                                        ? context.accent
                                        : context.edge,
                                  ),
                                  backgroundColor: mid
                                      ? context.accent
                                      : starred
                                      ? context.accent.withValues(alpha: .11)
                                      : context.surface,
                                  foregroundColor: mid
                                      ? (context.night ? ink : ivory)
                                      : power || starred
                                      ? context.accent
                                      : context.fg,
                                ),
                                onPressed: () => press(k),
                                child: pad && arrows.containsKey(k)
                                    ? Icon(arrows[k], size: 36, semanticLabel: k)
                                    : Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          if (editing || starred || power)
                                            Icon(
                                              editing || starred
                                                  ? starred
                                                        ? Icons.star
                                                        : Icons.star_outline
                                                  : Icons.power_settings_new,
                                              size: 18,
                                            ),
                                          Flexible(
                                            child: Text(
                                              d.aliases[k] ?? k,
                                              textAlign: TextAlign.center,
                                              maxLines: 3,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: large ? 14 : 15,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    ),
  );
}
