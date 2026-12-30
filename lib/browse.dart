part of 'main.dart';

IconData deviceIcon(String kind) => switch (kind) {
  'Computer' => Icons.computer,
  'Camera' => Icons.photo_camera_outlined,
  'Streaming box' => Icons.cast_connected,
  'Set-top box' => Icons.settings_input_hdmi,
  'Satellite receiver' => Icons.satellite_alt,
  'Media player' => Icons.play_circle_outline,
  'IR hub' => Icons.router_outlined,
  'TV' => Icons.tv_rounded,
  'Air conditioner' => Icons.ac_unit_rounded,
  'Fan' => Icons.wind_power_outlined,
  'Projector' => Icons.videocam_outlined,
  'Soundbar' => Icons.surround_sound_outlined,
  'Speaker' || 'Receiver' || 'Other audio' => Icons.speaker_outlined,
  'Lighting' => Icons.lightbulb_outline,
  'Monitor' => Icons.desktop_windows_outlined,
  'Air purifier' || 'Humidifier' => Icons.air,
  'Clock' => Icons.schedule,
  'DVD player' || 'CD player' || 'Blu-ray' => Icons.album_outlined,
  'Vacuum' => Icons.cleaning_services_outlined,
  'Photo frame' => Icons.photo_outlined,
  _ => Icons.settings_remote_outlined,
};

class Choice {
  const Choice(this.profile, this.brand, this.detail, [this.entry]);
  final Profile profile;
  final String brand, detail;
  final CodeSet? entry;
  String get kind => entry?.kind ?? profile.kind;
  String get title => entry?.model ?? profile.label;
  String get info =>
      entry == null ? detail : 'Infrared · ${entry!.count} commands';
}

const categories = <String, String>{
  'TV': 'TV',
  'Air conditioner': 'Air conditioner',
  'Fan': 'Fan',
  'Projector': 'Projector',
  'Streaming box': 'Smart box',
  'Set-top box': 'Set-top box',
  'Satellite receiver': 'Satellite receiver',
  'Receiver': 'A/V receiver',
  'DVD player': 'DVD player',
  'Camera': 'Camera',
  'Computer': 'Computer / PC',
  'Lighting': 'Smart lighting',
};
String categoryTitle(String k) => categories[k] ?? k;
final choices = [
  const Choice(Profile.sony, 'Sony', 'Wi-Fi · Pre-shared key'),
  const Choice(Profile.wled, 'WLED', 'Local Wi-Fi'),
  const Choice(Profile.light, 'Home Assistant', 'Light entity'),
  const Choice(
    Profile.androidTv,
    'Android TV',
    'Home Assistant · paired remote',
  ),
  const Choice(Profile.ptz, 'ONVIF', 'Home Assistant · pan, tilt and zoom'),
  const Choice(Profile.pc, 'Home Assistant', 'Media player entity'),
  const Choice(Profile.lg, 'LG', 'Infrared · NEC 04 FB'),
  const Choice(Profile.ac, 'LG', 'Infrared · 28-bit cooling'),
  const Choice(Profile.fan, 'Atomberg', 'Infrared · 00 F3'),
  const Choice(Profile.projector, 'BenQ', 'Infrared · W1070'),
  for (final e in CodeSet.all.values)
    if (categories.containsKey(e.kind)) Choice(Profile.catalog, e.brand, '', e),
];
String normalized(String s) =>
    s.toLowerCase().replaceAll(RegExp(r'[\s.\-_/]+'), '');
bool matches(String s, String query) {
  final target = normalized(s);
  return query
      .trim()
      .split(RegExp(r'\s+'))
      .every((word) => target.contains(normalized(word)));
}

class Browser extends StatefulWidget {
  const Browser(
    this.ir,
    this.choose,
    this.library,
    this.control,
    this.finish,
    this.closeForm, {
    super.key,
  });
  final bool ir;
  final Library library;
  final Control control;
  final ValueChanged<Appliance> finish;
  final VoidCallback? closeForm;
  final void Function(Choice, String) choose;
  @override
  State<Browser> createState() => _BrowserState();
}

class _BrowserState extends State<Browser> {
  String? kind, brand;
  final search = TextEditingController();
  final scroll = ScrollController();
  List<String> found = [];
  bool scanning = false, manual = false;
  bool get top => kind == null;
  @override
  void initState() {
    super.initState();
  }

  Future<void> scan() async {
    if (scanning) return;
    setState(() => scanning = true);
    try {
      found = await nearbySony();
    } catch (_) {
      found = [];
    }
    if (mounted) setState(() => scanning = false);
  }

  @override
  void dispose() {
    search.dispose();
    scroll.dispose();
    super.dispose();
  }

  void change(String? type, String? maker) {
    if (type == 'TV' && maker == 'Sony' && Platform.isAndroid) scan();
    search.clear();
    FocusScope.of(context).unfocus();
    if (scroll.hasClients) scroll.jumpTo(0);
    setState(() {
      kind = type;
      brand = maker;
    });
  }

  String brandCount(String type) {
    final count = choices
        .where((c) => c.kind == type)
        .map((c) => c.brand)
        .toSet()
        .length;
    return count == 1 ? '1 brand' : '$count brands';
  }

  void back() {
    if (manual) {
      search.clear();
      setState(() => manual = false);
      return;
    }
    if (top) {
      Navigator.pop(context);
      return;
    }
    change(brand == null ? null : kind, null);
  }

  @override
  Widget build(BuildContext context) {
    final q = search.text.trim();
    final filtered = choices
        .where(
          (c) =>
              (top || c.kind == kind) &&
              (brand == null || brand == '' || c.brand == brand),
        )
        .toList();
    final brands = filtered.map((c) => c.brand).toSet().toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    final kinds = categories.keys;
    if (brand != null && !manual) {
      final irChoices = filtered
          .where(
            (v) =>
                v.profile.link == 'Infrared' && (widget.ir || v.entry != null),
          )
          .toList();
      return PopScope<Appliance>(
        canPop: false,
        onPopInvokedWithResult: (ok, r) {
          if (!ok) (widget.closeForm ?? back)();
        },
        child: MatchView(
          key: ValueKey((kind, brand)),
          brand: brand!,
          learn: () => widget.choose(
            const Choice(Profile.hub, 'Broadlink', 'Learn IR keys'),
            '',
          ),
          wider: choices
              .where(
                (v) =>
                    v.kind == kind &&
                    v.profile.link == 'Infrared' &&
                    (widget.ir || v.entry != null) &&
                    v.brand != brand,
              )
              .toList(),
          kind: kind!,
          items: irChoices,
          ir: widget.ir,
          control: widget.control,
          library: widget.library,
          onBack: back,
          manual: () => setState(() => manual = true),
          finish: widget.finish,
          alternatives: [
            for (final c in filtered.where(
              (e) => brand != '' && e.profile.link != 'Infrared',
            ))
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.wifi),
                title: Text(c.title),
                subtitle: Text(c.detail),
                onTap: () => widget.choose(c, ''),
              ),
            if (brand == 'Sony' && kind == 'TV' && Platform.isAndroid) ...[
              ListTile(
                title: Text(scanning ? 'Searching…' : 'Find nearby BRAVIA TVs'),
                onTap: scan,
              ),
              for (final ip in found)
                ListTile(
                  title: Text(ip),
                  onTap: () => widget.choose(choices.first, ip),
                ),
            ],
          ],
        ),
      );
    }
    final rows = <Widget>[];
    Widget row(
      String title,
      String subtitle,
      IconData icon,
      VoidCallback? tap, {
      bool active = false,
    }) => ListTile(
      contentPadding: EdgeInsets.zero,
      minVerticalPadding: 12,
      leading: Icon(icon, color: active ? context.accent : context.sub),
      title: Text(
        title,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 17),
      ),
      subtitle: subtitle.isEmpty
          ? null
          : Text(subtitle, style: TextStyle(color: context.sub)),
      trailing: Icon(
        tap == null ? Icons.info_outline : Icons.chevron_right,
        color: context.sub,
        size: 21,
      ),
      onTap: tap,
      enabled: tap != null,
    );
    if (top && q.isEmpty) {
      rows.addAll([
        gap,
        for (final k in kinds)
          row(
            categoryTitle(k),
            k == 'Computer'
                ? (Platform.isAndroid
                      ? 'Trackpad or media controls'
                      : 'Media controls via Home Assistant')
                : k == 'Satellite receiver'
                ? 'Chinese and other satellite boxes'
                : brandCount(k),
            deviceIcon(k),
            () => change(k, null),
          ),
      ]);
    } else if (!top && brand == null) {
      if (q.isEmpty) {
        if ([
              'Computer',
              'TV',
              'Streaming box',
              'Set-top box',
              'Projector',
              'Satellite receiver',
            ].contains(kind) &&
            Platform.isAndroid) {
          rows.add(
            row(
              'Bluetooth trackpad',
              'For paired devices with mouse support',
              Icons.touch_app,
              () async {
                final result = await Navigator.push<Appliance>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => BluetoothPad(widget.library),
                  ),
                );
                if (result != null && mounted) widget.finish(result);
              },
            ),
          );
        }
        if (kind == 'TV') {
          rows.add(
            row(
              'Android TV',
              'Paired via Home Assistant',
              Icons.wifi,
              () => widget.choose(
                choices.firstWhere((e) => e.profile == Profile.androidTv),
                '',
              ),
            ),
          );
        }
        if (kind != 'Computer') {
          rows.add(
            row(
              'Learn from a remote',
              'Broadlink via Home Assistant',
              Icons.settings_remote,
              () => widget.choose(
                const Choice(Profile.hub, 'Broadlink', 'Learn IR keys'),
                '',
              ),
            ),
          );
        }
      }
      if (kind != 'Computer' &&
          (q.isEmpty || !brands.any((b) => matches(b, q)))) {
        rows.add(
          row(
            'Try universal codes',
            'Test this category without a brand',
            Icons.settings_input_antenna,
            () => change(kind, ''),
          ),
        );
      }
      String initial = '';
      for (final b in brands.where((b) => matches(b, q))) {
        final letter = b[0].toUpperCase();
        if (initial != letter) {
          initial = letter;
          rows.add(
            Padding(
              padding: const EdgeInsets.only(top: 18, bottom: 5),
              child: Text(
                letter,
                style: TextStyle(
                  color: context.accent,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          );
        }
        final count = filtered.where((c) => c.brand == b).length;
        rows.add(
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              b,
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w500),
            ),
            trailing: Text(
              '$count  ›',
              style: TextStyle(color: context.sub, fontSize: 17),
            ),
            onTap: () => change(kind, b),
          ),
        );
        rows.add(Divider(height: 1, color: context.edge));
      }
    } else {
      if (brand == 'Sony' && kind == 'TV' && Platform.isAndroid) {
        rows.add(
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.wifi),
            title: Text(
              scanning ? 'Searching local Wi-Fi…' : 'Find nearby BRAVIA TVs',
            ),
            onTap: scan,
          ),
        );
        for (final ip in found) {
          rows.add(
            row(
              'BRAVIA candidate',
              ip,
              Icons.wifi,
              () => widget.choose(choices.first, ip),
              active: true,
            ),
          );
        }
      }
      for (final c in filtered.where(
        (c) => matches('${c.brand} ${c.title} ${c.kind} ${c.detail}', q),
      )) {
        final ok = widget.ir || c.profile.link != 'Infrared' || c.entry != null;
        rows.add(
          row(
            (brand == null || brand == '') && c.entry != null
                ? c.entry!.label
                : c.title,
            !widget.ir && c.entry != null
                ? 'Broadlink hub required · ${c.entry!.count} keys'
                : '${c.kind} · ${c.info}',
            deviceIcon(c.kind),
            ok ? () => widget.choose(c, '') : null,
          ),
        );
        rows.add(Divider(height: 1, color: context.edge));
      }
      if (rows.isEmpty) {
        rows.add(
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 28),
            child: Text(
              'No matching remotes. Try a shorter model number or a brand.',
            ),
          ),
        );
      }
    }
    return PopScope<Appliance>(
      canPop: top && widget.closeForm == null,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) (widget.closeForm ?? back)();
      },
      child: Entrance(
        key: ValueKey((kind, brand)),
        child: Scaffold(
          appBar: AppBar(
            leading: BackButton(onPressed: back),
            title: Text(
              top
                  ? 'Add device'
                  : brand == null
                  ? categoryTitle(kind!)
                  : '$kind · Models',
            ),
          ),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: ListView.builder(
                  controller: scroll,
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
                  itemCount: rows.length + 1,
                  itemBuilder: (c, i) => i == 0
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              brand == ''
                                  ? 'All brands'
                                  : brand ??
                                        (top
                                            ? 'Find your remote'
                                            : 'Choose a brand'),
                              style: heading,
                            ),
                            const SizedBox(height: 7),
                            Text(
                              brand == null
                                  ? top
                                        ? 'Choose a device to get started.'
                                        : '${brands.length} brands · ${filtered.length} profiles'
                                  : 'Match the model on your device or remote.',
                              style: TextStyle(
                                color: context.sub,
                                fontSize: 16,
                              ),
                            ),
                            gap,
                            if (!top)
                              TextField(
                                controller: search,
                                onChanged: (_) => setState(() {}),
                                decoration: InputDecoration(
                                  prefixIcon: const Icon(Icons.search),
                                  hintText: brand == null
                                      ? kind == 'Set-top box'
                                            ? 'Search provider or brand'
                                            : 'Search brands'
                                      : 'Model number',
                                  suffixIcon: q.isEmpty
                                      ? null
                                      : IconButton(
                                          tooltip: 'Clear search',
                                          icon: const Icon(Icons.close),
                                          onPressed: () =>
                                              setState(search.clear),
                                        ),
                                ),
                              ),
                            if (!widget.ir && top) ...[
                              gap,
                              Text(
                                'No infrared emitter detected. Use Wi-Fi or a Broadlink hub through Home Assistant.',
                                style: TextStyle(color: context.sub),
                              ),
                            ],
                            if (!top) gap,
                            if (rows.isEmpty) const Text('No matching brands.'),
                          ],
                        )
                      : rows[i - 1],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
