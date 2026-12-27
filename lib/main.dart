import 'dart:math' as math;
import 'dart:ui' as ui show Image;
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart'
    show LicenseRegistry, LicenseEntryWithLineBreaks;
import 'account.dart';
import 'catalog.dart';
import 'dart:io' show Platform;
import 'control.dart';

import 'dart:async';
part 'welcome.dart';
part 'motion.dart';
part 'match.dart';
part 'pad.dart';
part 'features.dart';
part 'remote.dart';
part 'browse.dart';
part 'keypad.dart';
part 'setup.dart';
part 'diagnostics.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'OpenInfrared database',
    ], await rootBundle.loadString('assets/openir/LICENSE.txt'));
    yield LicenseEntryWithLineBreaks([
      'Exo 2',
    ], await rootBundle.loadString('assets/Exo2-OFL.txt'));
    for (final name in ['SmartIR', 'Flipper-IRDB']) {
      yield LicenseEntryWithLineBreaks([
        name,
      ], await rootBundle.loadString('assets/$name-LICENSE'));
    }
  });
  final library = Library();
  runApp(AirTrol(library));
}

const red = Color(0xfff15b3d),
    ivory = Color(0xfff3efe5),
    ink = Color(0xff171714);
const gap = SizedBox(height: 16);
const space = SizedBox(width: 12);

extension ColorsForRoom on BuildContext {
  bool get night => Theme.of(this).brightness == Brightness.dark;
  Color get fg => night ? ivory : ink;
  Color get sub => night ? const Color(0xffb2b1a7) : const Color(0xff625e56);
  Color get surface =>
      night ? const Color(0xff292925) : const Color(0xfff8f5ec);
  Color get accent => night ? red : const Color(0xffa33f2c);
  Color get edge => fg.withValues(alpha: 0.13);
  void say(String message) {
    final host = ScaffoldMessenger.of(this);
    host.clearSnackBars();
    host.showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 3)),
    );
  }
}

class AirTrol extends StatefulWidget {
  final Library data;
  final Control control;
  AirTrol(this.data, {super.key, Control? control})
    : control = control ?? Control();
  @override
  State<AirTrol> createState() => _AirTrolState();
}

class _AirTrolState extends State<AirTrol> with WidgetsBindingObserver {
  Library get data => widget.data;
  @override
  void initState() {
    super.initState();
    if (!data.preview) {
      WidgetsBinding.instance.addObserver(this);
      restore();
    }
  }

  bool restoring = false;
  DateTime? checked;
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !data.account.signingIn &&
        (checked == null || DateTime.now().difference(checked!) > const Duration(minutes: 2))) {
      unawaited(restore());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Widget start(Widget home) => data.preview
      ? home
      : Boot(
          data,
          home,
          onReady: () {
            if (mounted) setState(() {});
          },
        );
  Future<void> restore() async {
    if (restoring) return;
    restoring = true;
    try {
      await data.account.restore();
      checked = DateTime.now();
      if (mounted) setState(() {});
    } catch (_) {
      checked = null; // Retry on resume without blocking offline control.
    } finally {
      restoring = false;
    }
  }

  static final _dark = _palette(false), _light = _palette(true);
  static ThemeData _palette(bool light) => ThemeData(
      useMaterial3: true,
      fontFamily: 'Exo 2',
      brightness: light ? Brightness.light : Brightness.dark,
      scaffoldBackgroundColor: light ? const Color(0xffeae6da) : ink,
      colorScheme: ColorScheme.fromSeed(
        seedColor: red,
        brightness: light ? Brightness.light : Brightness.dark,
        primary: light ? const Color(0xffa33f2c) : red,
        onPrimary: light ? Colors.white : ink,
        surface: light ? const Color(0xfff8f5ec) : const Color(0xff252521),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        scrolledUnderElevation: 0,
        centerTitle: true,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(56, 56),
          textStyle: const TextStyle(
            fontFamily: 'Exo 2',
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
        ),
      ),
    );
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'AirTrol',
      theme: data.light ? _light : _dark,
      themeAnimationDuration: Duration.zero,
      home: start(
        Home(data, widget.control, () async {
          setState(() => data.light = !data.light);
          await data.saveTheme();
        }),
      ),
    );
  }
}

Widget remoteView(Appliance device, Control control, Library data, {bool preview = false}) {
  const grids = [Profile.catalog, Profile.hub, Profile.light, Profile.media,
    Profile.ptz, Profile.pc, Profile.androidTv, Profile.wled];
  return grids.contains(device.profile) || device.columns != 0
      ? Keypad(device, control, data, preview: preview)
      : Remote(device, control, data: data, preview: preview);
}

class Home extends StatefulWidget {
  final Library data;
  final Control control;
  final VoidCallback theme;
  const Home(this.data, this.control, this.theme, {super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with SingleTickerProviderStateMixin {
  final canvasKey = GlobalKey(), switchKey = GlobalKey();
  late final reveal = AnimationController(
    vsync: this, duration: const Duration(milliseconds: 360),
  )..addStatusListener((status) {
    if (status == AnimationStatus.completed && mounted) clearFrame();
  });
  ui.Image? oldFrame;
  Offset origin = Offset.zero;

  void clearFrame() {
    final previous = oldFrame;
    if (previous == null) return;
    setState(() => oldFrame = null);
    WidgetsBinding.instance.addPostFrameCallback((_) => previous.dispose());
  }

  bool switching = false;
  void changeAppearance() {
    if (switching) return;
    HapticFeedback.selectionClick();
    if (oldFrame != null || MediaQuery.disableAnimationsOf(context)) {
      reveal.stop();
      clearFrame();
      widget.theme();
      return;
    }
    // Let the switch finish its input frame before capturing the old palette.
    switching = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      switching = false;
      startReveal();
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  void startReveal() {
    final canvas = canvasKey.currentContext?.findRenderObject();
    final tile = switchKey.currentContext?.findRenderObject();
    if (tab == 3 && canvas is RenderRepaintBoundary &&
        tile is RenderBox && tile.attached && tile.hasSize) {
      final rtl = Directionality.of(context) == TextDirection.rtl;
      origin = tile.localToGlobal(
        Offset(rtl ? 26 : tile.size.width - 26, tile.size.height / 2),
        ancestor: canvas,
      );
      try {
        oldFrame = canvas.toImageSync(
          pixelRatio: math.min(2.0, MediaQuery.devicePixelRatioOf(context)),
        );
        reveal.forward(from: 0);
      } catch (error) {
        assert(() {
          debugPrint('Theme frame unavailable: $error');
          return true;
        }());
        oldFrame?.dispose();
        oldFrame = null;
      }
    }
    widget.theme();
  }

  Library get data => widget.data;
  String? room;
  int tab = 0;
  void refresh() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    if (!data.preview) {
      Library.launch.setMethodCallHandler((call) async {
        if (call.method == 'open') route(call.arguments);
      });
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        try {
          final id = await Library.launch.invokeMethod<String>('initial');
          if (id != null && mounted) route(id);
          await data.publish();
        } catch (_) {}
      });
    }
  }

  void route(String id) {
    if (!mounted) return;
    final d = data.devices
        .where((v) => id == 'favorite' ? v.pinned : v.id == id)
        .firstOrNull;
    if (d == null && id == 'favorite') {
      context.say('Add a device to favorites from its menu.');
    }
    if (d != null) {
      Navigator.popUntil(context, (r) => r.isFirst);
      open(d);
    }
  }

  @override
  void dispose() {
    reveal.dispose();
    oldFrame?.dispose();
    if (!data.preview) Library.launch.setMethodCallHandler(null);
    super.dispose();
  }

  Future<void> account([bool create = true]) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => SignIn(data.account, create: create)),
    );
    refresh();
  }

  Future<void> add() async {
    if (data.full) {
      await account();
      if (!mounted || data.full) return;
    }
    if (!mounted) return;
    final added = await Navigator.push<Appliance>(
      context,
      MaterialPageRoute(builder: (_) => Setup(data, widget.control)),
    );
    if (added != null && mounted) {
      setState(() {
        room = added.room;
        tab = 0;
      });
      if (added.profile != Profile.pointer) open(added);
    }
  }

  Future<void> open(Appliance d) async {
    if (!d.reconnect) {
      unawaited(data.remember(d));
      refresh();
    }
    if (d.profile == Profile.pointer) {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => BluetoothPad(data, existing: d)),
      );
      return;
    }
    if (d.reconnect) {
      await reconnect(context, d, data, widget.control);
      refresh();
      return;
    }
    if (d.profile == Profile.ptz && d.columns == 0) {
      final keys = await d.keys();
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => SwipePad(d, keys, widget.control)),
      );
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => remoteView(d,widget.control,data),
      ),
    );
    refresh();
  }

  Future<void> edit(Appliance d) async {
    final selection = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              title: Text(d.name),
              subtitle: Text('${d.label} · ${d.room}'),
            ),
            ListTile(
              leading: const Icon(Icons.star_outline_rounded),
              title: Text(
                d.pinned ? 'Remove from favorites' : 'Add to favorites',
              ),
              onTap: () => Navigator.pop(c, 1),
            ),
            if (d.profile != Profile.pointer)
              ListTile(
                leading: const Icon(Icons.tune),
                title: const Text('Customize remote'),
                onTap: () => Navigator.pop(c, 3),
              ),
            ListTile(
              leading: const Icon(Icons.monitor_heart_outlined),
              title: const Text('Connection check'),
              onTap: () => Navigator.pop(c, 6),
            ),
            if (d.online && d.profile != Profile.pointer)
              ListTile(
                leading: const Icon(Icons.wifi),
                title: const Text('Reconnect'),
                onTap: () => Navigator.pop(c, 5),
              ),
            if (data.account.email != null && d.profile != Profile.pointer)
              ListTile(
                leading: const Icon(Icons.group_add_outlined),
                title: const Text('Share a copy'),
                onTap: () => Navigator.pop(c, 4),
              ),
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: const Text('Remove device'),
              onTap: () => Navigator.pop(c, 2),
            ),
            gap,
          ],
        ),
      ),
    );
    if (selection == null || !mounted) return;
    if (selection == 6) {
      await diagnoseRemote(context, d, widget.control, data);
      refresh();
      return;
    }
    if (selection == 5) {
      await reconnect(context, d, data, widget.control);
      refresh();
      return;
    }
    if (selection == 3) {
      final previousRoom = d.room;
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => Editor(data, d)),
      );
      if (room == previousRoom) room = d.room;
      refresh();
      return;
    }
    if (selection == 4) {
      await shareRemote(context, d, data);
      return;
    }
    if (selection == 2) {
      final yes = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text('Remove ${d.name}?'),
          content: const Text(
            'This deletes the remote and its connection details on this phone.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Remove'),
            ),
          ],
        ),
      );
      if (yes != true || !mounted) return;
      data.devices.remove(d);
      data.history.remove(d.id);
      if (!data.devices.any((v) => v.room == room)) room = null;
    } else {
      HapticFeedback.selectionClick();
      d.pinned = !d.pinned;
    }
    refresh();
    await data.save();
  }

  bool sending = false;
  Future<void> quickSend(Appliance d, String key) async {
    if (sending || d.reconnect) return;
    HapticFeedback.selectionClick();
    setState(() => sending = true);
    try {
      if (!(await d.keys()).contains(key)) throw const Failure('Choose another quick key.');
      if (!mounted || !data.devices.contains(d)) return;
      await widget.control.send(d,key);
      if (mounted) context.say(transmission(d,key));
    } catch (e) {
      if (mounted) {
        HapticFeedback.mediumImpact();
        context.say(e is Failure ? e.message : 'Could not send that command.');
      }
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  Widget quickKeys(Appliance d) {
    if (!d.pinned || d.reconnect || d.shortcuts.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(spacing: 8, runSpacing: 4, children: [
        for (final key in d.shortcuts.take(3))
          OutlinedButton(
            onPressed: sending ? null : () => quickSend(d,key),
            child: Text(d.aliases.containsKey(key) ? '${d.aliases[key]} · $key' : key,
                semanticsLabel: '${d.name}, $key'),
          ),
      ]),
    );
  }

  Widget device(Appliance d) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(deviceIcon(d.kind), color: context.fg, size: 30),
    title: Text(
      d.name,
      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
    ),
    subtitle: Text(
      '${d.room} · ${d.reconnect ? 'Reconnect' : d.link}',
      style: TextStyle(color: context.sub),
    ),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (d.pinned) Icon(Icons.star_rounded, size: 18, color: context.accent),
        IconButton(
          tooltip: 'Manage ${d.name}',
          icon: const Icon(Icons.more_horiz),
          onPressed: () => edit(d),
        ),
      ],
    ),
    onTap: () => open(d),
  );
  @override
  Widget build(BuildContext context) {
    final rooms = data.devices.map((d) => d.room).toSet();
    final items = [
      for (final pinned in [true, false])
        ...data.devices.where(
          (d) => d.pinned == pinned && (room == null || room == d.room),
        ),
    ];
    final recent = data.recent;
    final hero = recent.firstOrNull ?? data.devices.firstOrNull;
    final favorites = data.devices.where((d) => d.pinned && d != hero);
    final other = recent.where((d) => d != hero && !d.pinned).take(3);
    Widget shortcut(Appliance d) => ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(deviceIcon(d.kind), color: context.accent),
      title: Text(d.name), subtitle: Text(d.room),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: () => open(d),
    );

    final content = <Widget>[
      Row(
        children: [
          CustomPaint(
            size: const Size.square(30),
            painter: BrandMark(red, context.fg),
          ),
          const SizedBox(width: 5),
          const Text(
            'AirTrol',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 26,
              letterSpacing: -1.1,
            ),
          ),
          const Spacer(),
          if (tab == 1 && data.devices.isNotEmpty)
            IconButton.filledTonal(
              tooltip: 'Add device',
              onPressed: add,
              style: IconButton.styleFrom(
                backgroundColor: context.surface,
                foregroundColor: context.fg,
              ),
              icon: const Icon(Icons.add),
            ),
        ],
      ),
      const SizedBox(height: 22),
      if (tab == 3) ...[
        Text(
          data.account.email == null
              ? 'Guest'
              : data.account.name ?? 'Your profile',
          style: heading,
        ),
        gap,
        if (data.account.email == null) ...[
          Text(
            'Keep two remotes on this phone. Create a free account for more devices, backup and sharing.',
            style: TextStyle(fontSize: 16, height: 1.5, color: context.sub),
          ),
          gap,
          FilledButton(onPressed: account, child: const Text('Create account')),
          TextButton(
            onPressed: () => account(false),
            child: const Text('Sign in'),
          ),
        ] else ...[
          Text(data.account.email!, style: TextStyle(color: context.sub)),
          gap,
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.person_outline),
            title: const Text('Edit display name'),
            onTap: () async {
              final v = await ask(
                context,
                'Display name',
                data.account.name ?? '',
              );
              if (v == null || !context.mounted) return;
              await guard(context, () async {
                await data.account.rename(v);
                refresh();
              });
            },
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.cloud_outlined),
            title: const Text('Sync and sharing'),
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => SyncPage(data)),
              );
              room = null;
              refresh();
            },
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.logout),
            title: const Text('Sign out'),
            onTap: account,
          ),
        ],
        gap,
        Divider(color: context.edge),
        SwitchListTile(
          key: switchKey,
          contentPadding: EdgeInsets.zero,
          value: data.light,
          onChanged: (_) => changeAppearance(),
          title: const Text('Ceramic light theme'),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Open source licenses'),
          leading: const Icon(Icons.description_outlined),
          onTap: () =>
              showLicensePage(context: context, applicationName: 'AirTrol'),
        ),
        const Divider(),
        gap,
        Text('Control through the air.', style: TextStyle(color: context.sub)),
      ] else if (tab == 2) ...[
        const Text('Routines', style: heading),
        gap,
        Routines(data, widget.control, addDevice: add),
      ] else if (tab == 1) ...[
        const Text('Devices', style: heading),
        gap,
        if (data.devices.isEmpty)
          Text('Saved remotes will appear here, grouped by room.',
              style: TextStyle(color: context.sub)),
        if (rooms.length > 1)
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final r in <String?>[null, ...rooms])
                Padding(
                  padding: const EdgeInsets.only(right: 22),
                  child: InkWell(
                    onTap: () => setState(() => room = r),
                    child: AnimatedContainer(
                      duration: motion(context, 180),
                      alignment: Alignment.center,
                      height: 48,
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(
                            width: 2,
                            color: room == r
                                ? context.accent
                                : Colors.transparent,
                          ),
                        ),
                      ),
                      child: Text(
                        r ?? 'All rooms',
                        style: TextStyle(
                          color: room == r ? context.fg : context.sub,
                          fontWeight: FontWeight.w500,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        for (final r in rooms.where((v) => room == null || v == room)) ...[
          gap,
          Text(r,style: TextStyle(color: context.sub, fontWeight: FontWeight.w600)),
          Divider(color: context.edge),
          for (final d in items.where((v) => v.room == r)) device(d),
          if (data.inRoom(r).isNotEmpty)
            ExpansionTile(
              key: PageStorageKey('room-routines-$r'),
              tilePadding: EdgeInsets.zero,
              title: const Text('Room routines'),
              leading: const Icon(Icons.playlist_play_rounded),
              children: [Routines(data, widget.control, compact: true,
                room: r, addDevice: add)],
            ),
        ],
        gap,
        if (data.devices.isEmpty)
          FilledButton.icon(onPressed: add, icon: const Icon(Icons.add),
            label: const Text('Add a device')),
      ] else if (hero == null) ...[
        WelcomeRemote(loop: !data.preview),
        const Text('Your first remote', textAlign: TextAlign.center, style: heading),
        const SizedBox(height: 10),
        Text('Add a device to get started.', textAlign: TextAlign.center,
          style: TextStyle(color: context.sub, fontSize: 17)),
        const SizedBox(height: 28),
        FilledButton.icon(onPressed: add, icon: const Icon(Icons.add),
          label: const Text('Add a device')),
        if (data.account.email == null)
          TextButton(onPressed: () => account(false), child: const Text('Sign in')),
      ] else ...[
        Text(recent.isEmpty ? hero.room : 'Last used  ·  ${hero.room}',
          style: TextStyle(fontSize: 15, color: context.sub, fontWeight: FontWeight.w500)),
        const SizedBox(height: 3),
        Row(
          children: [
            Expanded(child: Text(hero.name, style: heading)),
            if (hero.pinned) Icon(Icons.star_rounded, color: context.accent),
            IconButton(
              tooltip: 'Manage ${hero.name}',
              onPressed: () => edit(hero),
              icon: const Icon(Icons.more_horiz),
            ),
          ],
        ),
        Text(
          '${hero.label}   /   ${hero.reconnect ? 'Reconnect' : hero.link}',
          style: TextStyle(color: context.sub, fontSize: 15),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 10),
        AspectRatio(
          aspectRatio: 1.58,
          child: hero.kind != "Air conditioner" && hero.kind != "TV"
              ? Icon(deviceIcon(hero.kind), size: 148, color: context.accent)
              : CustomPaint(painter: Product(hero.kind == "Air conditioner")),
        ),
        gap,
        FilledButton.icon(
          onPressed: () => open(hero),
          icon: const Icon(Icons.settings_remote_outlined),
          label: const Text('Open remote'),
        ),
        quickKeys(hero),
        if (favorites.isNotEmpty) ...[
          gap, const Text('Favorites', style: sectionTitle),
          for (final d in favorites) ...[shortcut(d), quickKeys(d)],
        ],
        if (data.routines.isNotEmpty) ...[
          gap, const Text('Quick actions', style: sectionTitle),
          Routines(data, widget.control, compact: true, addDevice: add),
        ],
        if (other.isNotEmpty) ...[
          gap, const Text('Recent remotes', style: sectionTitle),
          for (final d in other) shortcut(d),
        ],
      ],
      gap,
    ];
    final screen = Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: Entrance(
              key: ValueKey(tab),
              child: ListView(
                key: PageStorageKey('dock-$tab'),
                padding: const EdgeInsets.fromLTRB(24, 14, 24, 110),
                children: content,
              ),
            ),
          ),
        ),
      ),
      extendBody: true,
      bottomNavigationBar: Dock(tab, (i) {
        if (tab != i) {
          HapticFeedback.selectionClick();
          setState(() => tab = i);
        }
      }),
    );
    return Stack(fit: StackFit.expand, children: [
      RepaintBoundary(key: canvasKey, child: screen),
      if (oldFrame != null)
        IgnorePointer(child: CustomPaint(
          key: const ValueKey('theme-reveal'),
          painter: ThemeReveal(oldFrame!, origin, reveal),
        )),
    ]);
  }
}

const sectionTitle = TextStyle(fontSize: 20, fontWeight: FontWeight.w600);
const heading = TextStyle(
  fontSize: 32,
  letterSpacing: -1.2,
  fontWeight: FontWeight.w600,
  height: 1.12,
);

class Product extends CustomPainter {
  final bool ac;
  const Product(this.ac);
  @override
  void paint(Canvas c, Size s) {
    final k = math.min(s.width / 340, s.height / 205);
    c.translate((s.width - 340 * k) / 2, (s.height - 205 * k) / 2);
    c.scale(k);
    void panel(Rect r, double radius, List<Color> colors) {
      c.drawRRect(
        RRect.fromRectAndRadius(r, Radius.circular(radius)),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: colors,
          ).createShader(r),
      );
    }

    c.drawOval(
      Rect.fromCenter(
        center: Offset(170, ac ? 162 : 195),
        width: 290,
        height: 10,
      ),
      Paint()
        ..color = Colors.black54
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
    );
    if (ac) {
      panel(const Rect.fromLTWH(10, 46, 320, 106), 14, [
        Colors.white,
        const Color(0xffbdbcb4),
        const Color(0xff64645d),
      ]);
      panel(const Rect.fromLTWH(24, 126, 292, 20), 5, [
        Colors.black,
        Colors.black54,
      ]);
      panel(const Rect.fromLTWH(23, 132, 294, 10), 3, [ivory, Colors.grey]);
      return;
    }
    for (final x in [57.0, 283.0]) {
      c.drawLine(
        Offset(x, 179),
        Offset(x < 170 ? x - 25 : x + 25, 194),
        Paint()
          ..color = const Color(0xff807f77)
          ..strokeWidth = 4,
      );
    }
    panel(const Rect.fromLTWH(8, 4, 324, 181), 5, [
      const Color(0xffa8a8a2),
      Colors.black,
      const Color(0xff484945),
    ]);
    const screen = Rect.fromLTWH(11, 7, 318, 173);
    c.clipRect(screen);
    panel(screen, 0, [
      const Color(0xff291614),
      const Color(0xfff95c32),
      const Color(0xffffb569),
    ]);
    c.drawCircle(
      const Offset(220, 85),
      32,
      Paint()..color = const Color(0xffffdb9b),
    );
    for (int i = 0; i < 6; i++) {
      final y = 85.0 + i * 16;
      final path = Path()
        ..moveTo(0, y)
        ..cubicTo(
          100,
          y + math.sin(i) * 65,
          187,
          y - 42,
          340,
          y + math.cos(i) * 43,
        )
        ..lineTo(340, 190)
        ..lineTo(0, 190)
        ..close();
      final base = Color.lerp(
        const Color(0xffff5823),
        const Color(0xff1c0e12),
        i / 5,
      )!;
      c.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [base, Color.lerp(base, Colors.black, .75)!],
          ).createShader(path.getBounds()),
      );
    }
  }

  @override
  bool shouldRepaint(Product old) => old.ac != ac;
}

class BrandMark extends CustomPainter {
  final Color accent, dot;
  final double t;
  const BrandMark(this.accent, this.dot, [this.t = 1]);
  @override
  void paint(Canvas c, Size size) {
    c.translate(size.width / 2, size.height / 2);
    c.scale(size.shortestSide / 30);
    final key = Path()
      ..moveTo(-1.35, -14.25)
      ..quadraticBezierTo(0, -15.65, 1.35, -14.25)
      ..lineTo(5.7, -9.75)
      ..cubicTo(6.85, -8.5, 6.15, -7.1, 4.65, -7.1)
      ..lineTo(-4.65, -7.1)
      ..cubicTo(-6.15, -7.1, -6.85, -8.5, -5.7, -9.75)
      ..close();
    double progress(double start, double end) => Curves.easeOutCubic.transform(
      ((t - start) / (end - start)).clamp(0, 1),
    );
    for (int i = 0; i < 4; i++) {
      final v = i.isEven ? progress(.01, .42) : progress(.09, .47);
      c.save();
      c.translate(0, -17 * (1 - v));
      c.drawPath(
        key,
        Paint()..color = (i.isEven ? accent : dot).withValues(alpha: v),
      );
      c.restore();
      c.rotate(math.pi / 2);
    }
    final ripple = progress(.41, .84);
    if (ripple > 0 && ripple < 1) {
      c.drawCircle(
        Offset.zero,
        3 + 21 * ripple,
        Paint()
          ..color = accent.withValues(alpha: .7 * (1 - ripple))
          ..style = PaintingStyle.stroke
          ..strokeWidth = .32,
      );
    }
    c.drawCircle(
      Offset.zero,
      3.75 * Curves.easeOutBack.transform(((t - .29) / .23).clamp(0, 1)),
      Paint()..color = accent,
    );
  }

  @override
  bool shouldRepaint(BrandMark old) =>
      old.accent != accent || old.dot != dot || old.t != t;
}
