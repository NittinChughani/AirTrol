part of 'main.dart';

class Remote extends StatefulWidget {
  final Appliance item;
  final Control control;
  final Library? data;
  final bool preview;
  const Remote(this.item, this.control, {super.key, this.data, this.preview = false});
  @override
  State<Remote> createState() => _RemoteState();
}

class _RemoteState extends State<Remote> {
  bool failed = false;
  String? feedback;
  int degrees = 24, fan = 5;
  bool busy = false;
  Future<void> fire(String command) async {
    if (busy) return;
    HapticFeedback.selectionClick();
    if (widget.preview) {
      setState(() => feedback = 'Preview · $command');
      return;
    }
    setState(() {
      busy = true;
      feedback = 'Sending…';
      failed = false;
    });
    final target = widget.item;
    String status;
    try {
      await widget.control.send(target, command, temp: degrees, fan: fan);
      status = target.profile == Profile.sony
          ? 'TV accepted · $command'
          : 'Sent by IR · ${command == 'Set' ? 'Cool $degrees°C' : command}';
    } catch (e) {
      failed = true;
      if (mounted) HapticFeedback.mediumImpact();
      status = e is Failure
          ? e.message
          : 'Could not send. Check the phone and TV connection.';
    }
    if (mounted) {
      setState(() {
        busy = false;
        feedback = status;
      });
    }
  }

  Widget key(
    String label,
    IconData icon, {
    double size = 58,
    bool primary = false,
  }) => Tactile(
    child: SizedBox.square(
      dimension: size,
      child: IconButton.filled(
        tooltip: label == 'Back' ? 'TV back' : label,
        style: IconButton.styleFrom(
          backgroundColor: primary ? context.accent : context.surface,
          foregroundColor: primary ? (context.night ? ink : ivory) : context.fg,
          side: BorderSide(color: context.edge),
        ),
        onPressed: () => fire(label),
        icon: Icon(icon, size: 26),
      ),
    ),
  );
  Widget rocker(String name) => Container(
    width: 80,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(44),
      color: context.surface,
      border: Border.all(color: context.edge),
    ),
    child: Column(
      children: [
        IconButton(
          tooltip: '$name up',
          onPressed: () => fire('$name up'),
          icon: Icon(
            name == 'Volume' ? Icons.add : Icons.keyboard_arrow_up,
            size: 28,
          ),
        ),
        Text(
          name == 'Volume' ? 'VOL' : 'CH',
          style: TextStyle(
            fontWeight: FontWeight.w600,
            letterSpacing: 1.6,
            fontSize: 11,
            color: context.sub,
          ),
        ),
        IconButton(
          tooltip: '$name down',
          onPressed: () => fire('$name down'),
          icon: Icon(
            name == 'Volume' ? Icons.remove : Icons.keyboard_arrow_down,
            size: 28,
          ),
        ),
      ],
    ),
  );
  Widget dial(bool ac) => LayoutBuilder(
    builder: (context, space) {
      final size = math.min(space.maxWidth, 302.0);
      return Center(
        child: SizedBox.square(
          dimension: size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: (degrees - 16) / 14),
                  duration: motion(context, 230),
                  builder: (c, t, w) =>
                      CustomPaint(painter: Dial(context.night, ac ? t : null)),
                ),
              ),
              if (ac) ...[
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.ac_unit_rounded,
                      color: context.accent,
                      size: 30,
                    ),
                    const SizedBox(height: 4),
                    AnimatedSwitcher(
                      duration: motion(context, 180),
                      child: Text(
                        '$degrees°',
                        key: ValueKey(degrees),
                        style: TextStyle(
                          fontSize: size * .265,
                          height: 1.05,
                          letterSpacing: -4,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      'COOL   /   °C',
                      style: TextStyle(
                        fontSize: 12,
                        letterSpacing: 1.7,
                        color: context.sub,
                      ),
                    ),
                  ],
                ),
              ] else ...[
                for (final (name, icon, angle) in [
                  ('Up', Icons.keyboard_arrow_up, 0),
                  ('Right', Icons.keyboard_arrow_right, 1),
                  ('Down', Icons.keyboard_arrow_down, 2),
                  ('Left', Icons.keyboard_arrow_left, 3),
                ])
                  Transform.translate(
                    offset: Offset.fromDirection(
                      (angle - 1) * math.pi / 2,
                      size * .316,
                    ),
                    child: SizedBox.square(
                      dimension: size * .24,
                      child: IconButton(
                        tooltip: name,
                        onPressed: () => fire(name),
                        icon: Icon(icon, size: 32),
                      ),
                    ),
                  ),
                SizedBox.square(
                  dimension: size * .35,
                  child: Tactile(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        padding: EdgeInsets.zero,
                        shape: const CircleBorder(),
                      ),
                      onPressed: () => fire('OK'),
                      child: const Text(
                        'OK',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    },
  );
  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final ac = item.profile == Profile.ac;
    final isFan = item.profile == Profile.fan;
    final projector = item.profile == Profile.projector;
    Widget group(List<String> actions) => Wrap(
      spacing: 10,
      runSpacing: 14,
      alignment: WrapAlignment.center,
      children: [
        for (final a in actions)
          OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: const Size(78, 54)),
            onPressed: () => fire(a),
            child: Text(a),
          ),
      ],
    );
    return Scaffold(
      appBar: AppBar(
        actions: [
          if (!widget.preview && !ac && !isFan)
            padButton(context, item, [
              ...directions,
              'OK',
              if (projector) 'Menu' else ...['Back', 'Home'],
            ], widget.control),
        ],
        title: Text(
          widget.preview ? 'Layout preview · No signal' : item.room,
          style: TextStyle(fontSize: 15, color: context.sub),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(27, 10, 27, 28),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(item.name, style: heading),
                          const SizedBox(height: 5),
                          Text(
                            '${item.profile.label}   /   ${item.profile.link}',
                            style: TextStyle(fontSize: 14, color: context.sub),
                          ),
                        ],
                      ),
                    ),
                    space,
                    if (!projector)
                      key(
                        ac ? 'Off' : 'Power',
                        Icons.power_settings_new_rounded,
                      ),
                  ],
                ),
                const SizedBox(height: 26),
                if (!isFan) dial(ac),
                gap,
                if (isFan) ...[
                  Icon(
                    Icons.wind_power_outlined,
                    color: context.accent,
                    size: 126,
                  ),
                  gap,
                  Center(
                    child: Text(
                      'Fan speed',
                      style: TextStyle(color: context.sub),
                    ),
                  ),
                  gap,
                  group(['1', '2', '3', '4', '5', 'Boost']),
                  gap,
                  Divider(color: context.edge),
                  gap,
                  group(['Light', 'Timer', 'Sleep']),
                ] else if (projector) ...[
                  group(['Menu', 'Source', 'Aspect']),
                  gap,
                  group(['HDMI 1', 'HDMI 2']),
                  gap,
                  group(['On', 'Off']),
                ] else if (ac) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton.filledTonal(
                        tooltip: 'Cooler',
                        onPressed: degrees > 16 && !busy
                            ? () { HapticFeedback.selectionClick(); setState(() => degrees--); }
                            : null,
                        icon: const Icon(Icons.remove),
                      ),
                      const Text('Set temperature'),
                      IconButton.filledTonal(
                        tooltip: 'Warmer',
                        onPressed: degrees < 30 && !busy
                            ? () { HapticFeedback.selectionClick(); setState(() => degrees++); }
                            : null,
                        icon: const Icon(Icons.add),
                      ),
                    ],
                  ),
                  gap,
                  Text('Fan speed', style: TextStyle(color: context.sub)),
                  const SizedBox(height: 8),
                  SegmentedButton<int>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: 0, label: Text('Low')),
                      ButtonSegment(value: 2, label: Text('Mid')),
                      ButtonSegment(value: 4, label: Text('High')),
                      ButtonSegment(value: 5, label: Text('Auto')),
                    ],
                    selected: {fan},
                    onSelectionChanged: busy
                        ? null
                        : (f) { HapticFeedback.selectionClick(); setState(() => fan = f.first); },
                  ),
                  gap,
                  FilledButton(
                    onPressed: busy ? null : () => fire('Set'),
                    child: Text('Send $degrees°C · Cool'),
                  ),
                ] else ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      key('Back', Icons.undo_rounded),
                      key('Home', Icons.home_outlined),
                      key('Options', Icons.more_horiz),
                    ],
                  ),
                  const SizedBox(height: 22),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      rocker('Volume'),
                      Column(
                        children: [
                          key('Mute', Icons.volume_off_outlined, size: 52),
                          gap,
                          key('Input', Icons.input_rounded, size: 52),
                        ],
                      ),
                      rocker('Channel'),
                    ],
                  ),
                ],
                const SizedBox(height: 22),
                if (failed)
                  TextButton(onPressed: () => diagnoseRemote(context, item,
                    widget.control, widget.data), child: const Text('Check connection')),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    feedback ??
                        (item.profile == Profile.sony
                            ? 'Local Wi-Fi   /   IRCC-IP'
                            : 'Point the top of your phone at the ${item.profile.kind}.'),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 14, color: context.sub),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class Dial extends CustomPainter {
  final bool night;
  final double? value;
  const Dial(this.night, this.value);
  @override
  void paint(Canvas c, Size s) {
    final center = s.center(Offset.zero);
    final radius = s.width / 2;
    final fg = night ? ivory : ink;
    final rect = Offset.zero & s;
    final color = night ? red : const Color(0xffa33f2c);
    c.drawCircle(
      center,
      radius * .87,
      Paint()
        ..color = Colors.black38
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    c.drawCircle(
      center,
      radius * .855,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: night
              ? [const Color(0xff41413b), const Color(0xff22221f)]
              : [Colors.white, const Color(0xffd8d3c7)],
        ).createShader(rect),
    );
    c.drawCircle(
      center,
      radius * .855,
      Paint()
        ..color = fg.withValues(alpha: .18)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    if (value == null) {
      c.drawCircle(
        center,
        radius * .405,
        Paint()..color = night ? ink : const Color(0xffaaa599),
      );
      for (var i = 0; i < 4; i++) {
        final a = math.pi * (.25 + i / 2);
        c.drawLine(
          center + Offset.fromDirection(a, radius * .41),
          center + Offset.fromDirection(a, radius * .85),
          Paint()
            ..color = Colors.black26
            ..strokeWidth = 1.5,
        );
      }
    }
    for (int i = 0; i <= 100; i++) {
      final a = value == null
          ? -math.pi / 2 + i * math.pi / 50
          : math.pi * (.75 + 1.5 * i / 100);
      final hot = value == null ? i % 25 == 0 : i <= 100 * value!;
      c.drawLine(
        center + Offset.fromDirection(a, radius * .90),
        center + Offset.fromDirection(a, radius * (i % 5 == 0 ? .993 : .952)),
        Paint()
          ..color = hot ? color : fg.withValues(alpha: .36)
          ..strokeWidth = hot ? 2.6 : 1.2,
      );
    }
  }

  @override
  bool shouldRepaint(Dial old) => old.night != night || old.value != value;
}
