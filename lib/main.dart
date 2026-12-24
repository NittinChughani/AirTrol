import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart'
    show LicenseRegistry, LicenseEntryWithLineBreaks;
import 'account.dart';
import 'catalog.dart';
import 'dart:io' show Platform;
import 'control.dart';

part 'remote.dart';
part 'browse.dart';
part 'keypad.dart';
part 'setup.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    for (final name in ['SmartIR', 'Flipper-IRDB']) {
      yield LicenseEntryWithLineBreaks([
        name,
      ], await rootBundle.loadString('assets/$name-LICENSE'));
    }
  });
  await CodeSet.load();
  final library = Library();
  try {
    await library.load();
  } catch (_) {
    runApp(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: Text(
              'Could not open secure storage. Unlock your phone and restart AirTrol.',
            ),
          ),
        ),
      ),
    );
    return;
  }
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

class _AirTrolState extends State<AirTrol> {
  Library get data => widget.data;
  @override
  void initState() {
    super.initState();
    if (!data.preview) restore();
  }

  Future<void> restore() async {
    try {
      await data.account.restore();
      if (mounted) setState(() {});
    } catch (_) {
      /* Offline remotes remain usable. */
    }
  }

  @override
  Widget build(BuildContext context) {
    final light = data.light;
    final theme = ThemeData(
      useMaterial3: true,
      fontFamily: 'Roboto',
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
            fontFamily: 'Roboto',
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
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'AirTrol',
      theme: theme,
      home: Home(data, widget.control, () async {
        setState(() => data.light = !data.light);
        await data.save();
      }),
    );
  }
}

class Home extends StatefulWidget {
  final Library data;
  final Control control;
  final VoidCallback theme;
  const Home(this.data, this.control, this.theme, {super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  Library get data => widget.data;
  String? room;
  int tab = 0;
  void refresh() {
    if (mounted) setState(() {});
  }

  Future<void> account() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => SignIn(data.account)),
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
      open(added);
    }
  }

  Future<void> open(Appliance d) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => d.profile == Profile.catalog
            ? Keypad(d, widget.control, data)
            : Remote(d, widget.control),
      ),
    );
    refresh();
  }

  Future<void> edit(Appliance d) async {
    final selection = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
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
      if (!data.devices.any((v) => v.room == room)) room = null;
    } else {
      d.pinned = !d.pinned;
    }
    refresh();
    await data.save();
  }

  Widget device(Appliance d) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(deviceIcon(d.kind), color: context.fg, size: 30),
    title: Text(
      d.name,
      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
    ),
    subtitle: Text(
      '${d.room} · ${d.profile.link}',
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
    final hero = items.firstOrNull;
    final profile = hero?.profile;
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
              fontWeight: FontWeight.w700,
              fontSize: 24,
              letterSpacing: -1.1,
            ),
          ),
          const Spacer(),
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
      if (tab == 2) ...[
        const Text('Settings', style: heading),
        gap,
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(data.account.email ?? 'Guest'),
          subtitle: Text(
            data.account.email == null
                ? 'Save two devices without an account'
                : 'Devices stay on this phone',
          ),
          leading: const Icon(Icons.person_outline),
          trailing: const Icon(Icons.chevron_right),
          onTap: account,
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: data.light,
          onChanged: (_) => widget.theme(),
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
      ] else if (data.devices.isEmpty) ...[
        const SizedBox(height: 42),
        const SizedBox(
          height: 210,
          child: CustomPaint(painter: Product(false)),
        ),
        gap,
        const Text('Your first remote', style: heading),
        gap,
        Text(
          'Add a TV on your Wi-Fi network or use a compatible Android phone’s infrared emitter.',
          style: TextStyle(fontSize: 17, height: 1.45, color: context.sub),
        ),
        gap,
        FilledButton(onPressed: add, child: const Text('Add a device')),
        TextButton(
          onPressed: account,
          child: Text(data.account.email ?? 'Sign in'),
        ),
      ] else if (tab == 1) ...[
        const Text('Devices', style: heading),
        gap,
        for (final d in data.devices) device(d),
        gap,
        OutlinedButton.icon(
          onPressed: add,
          icon: const Icon(Icons.add),
          label: const Text('Add another device'),
        ),
      ] else if (hero != null) ...[
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final r in <String?>[null, ...rooms])
                Padding(
                  padding: const EdgeInsets.only(right: 22),
                  child: InkWell(
                    onTap: () => setState(() => room = r),
                    child: Container(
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
        const SizedBox(height: 30),
        Row(
          children: [
            Expanded(child: Text(hero.name, style: heading)),
            IconButton(
              tooltip: 'Manage ${hero.name}',
              onPressed: () => edit(hero),
              icon: const Icon(Icons.more_horiz),
            ),
          ],
        ),
        Text(
          '${hero.label}   /   ${profile!.link}',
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
        if (items.length > 1) ...[
          const SizedBox(height: 26),
          Divider(color: context.edge),
          for (final d in items.skip(1)) device(d),
        ],
      ],
      gap,
    ];
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 14, 24, 16),
              children: content,
            ),
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        height: 72,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        indicatorColor: context.accent.withValues(alpha: .18),
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.devices_rounded),
            label: 'Devices',
          ),
          NavigationDestination(
            icon: Icon(Icons.tune_rounded),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}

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
  const BrandMark(this.accent, this.dot);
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
    for (int i = 0; i < 4; i++) {
      c.drawPath(key, Paint()..color = i.isEven ? accent : dot);
      c.rotate(math.pi / 2);
    }
    c.drawCircle(Offset.zero, 3.75, Paint()..color = accent);
  }

  @override
  bool shouldRepaint(BrandMark old) => old.accent != accent || old.dot != dot;
}
