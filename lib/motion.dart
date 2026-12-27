part of 'main.dart';

Duration motion(BuildContext c, int ms) =>
    Duration(milliseconds: MediaQuery.disableAnimationsOf(c) ? 0 : ms);

class Entrance extends StatelessWidget {
  final Widget child;
  const Entrance({super.key, required this.child});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: motion(context, 260),
    curve: Curves.easeOutCubic,
    child: child,
    builder: (c, t, w) => Opacity(
      opacity: t,
      child: Transform.translate(offset: Offset(0, 12 * (1 - t)), child: w),
    ),
  );
}

class Tactile extends StatefulWidget {
  final Widget child;
  const Tactile({super.key, required this.child});
  @override
  State<Tactile> createState() => _TactileState();
}

class _TactileState extends State<Tactile> {
  bool held = false;
  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) => setState(() => held = true),
    onPointerUp: (_) => setState(() => held = false),
    onPointerCancel: (_) => setState(() => held = false),
    child: AnimatedScale(
      scale: held ? .93 : 1,
      duration: motion(context, held ? 60 : 135),
      curve: Curves.easeOut,
      child: widget.child,
    ),
  );
}

class Skeleton extends StatefulWidget {
  const Skeleton({super.key});
  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton>
    with SingleTickerProviderStateMixin {
  late final controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1250),
  );
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      controller.stop();
    } else {
      controller.repeat();
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget bar(double w, double h) => Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        color: context.fg.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(24),
      ),
    );
    return Semantics(
      label: 'Loading remotes',
      child: AnimatedBuilder(
        animation: controller,
        builder: (c, w) => ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (r) => LinearGradient(
            begin: Alignment(controller.value * 4 - 3, 0),
            end: Alignment(controller.value * 4 - 1, 0),
            colors: [
              Colors.transparent,
              context.fg.withValues(alpha: .12),
              Colors.transparent,
            ],
          ).createShader(r),
          child: w,
        ),
        child: ListView(
          padding: const EdgeInsets.all(28),
          children: [
            Align(alignment: Alignment.centerLeft, child: bar(125, 28)),
            const SizedBox(height: 40),
            Align(alignment: Alignment.centerLeft, child: bar(210, 22)),
            gap,
            bar(300, 175),
            gap,
            bar(300, 52),
            gap,
            bar(300, 48),
          ],
        ),
      ),
    );
  }
}

class Launch extends StatelessWidget {
  final double progress;
  const Launch(this.progress, {super.key});
  @override
  Widget build(BuildContext context) {
    double stage(double a, double b) =>
        Curves.easeOutCubic.transform(((progress - a) / (b - a)).clamp(0, 1));
    final t = stage(.37, .64);
    return ColoredBox(
      color: ink,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CustomPaint(
              size: const Size.square(122),
              painter: BrandMark(red, ivory, progress),
            ),
            gap,
            Opacity(
              opacity: t,
              child: Transform.translate(
                offset: Offset(0, (1 - t) * 9),
                child: const Text(
                  'AirTrol',
                  style: TextStyle(
                    fontFamily: 'Exo 2',
                    fontSize: 40,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1.7,
                    color: ivory,
                  ),
                ),
              ),
            ),
            Opacity(
              opacity: stage(.48, .69),
              child: const Text(
                'Control through the air.',
                style: TextStyle(color: Color(0xffbab8ae), fontSize: 14),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class Boot extends StatefulWidget {
  final Library data;
  final Widget child;
  final VoidCallback onReady;
  const Boot(this.data, this.child, {super.key, required this.onReady});
  @override
  State<Boot> createState() => _BootState();
}

class _BootState extends State<Boot> with SingleTickerProviderStateMixin {
  late final anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1050),
  );
  bool ready = false, failed = false, started = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!started) {
      started = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        unawaited(load());
        // Keep time spent bringing up the native surface out of the animation.
        if (!widget.data.preview) {
          await WidgetsBinding.instance.waitUntilFirstFrameRasterized;
        }
        if (mounted && !MediaQuery.disableAnimationsOf(context)) {
          // Both native launch surfaces supply only the background.
          anim.forward();
        }
      });
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      anim.value = 1;
    }
  }

  Future<void> load() async {
    try {
      await Future.wait([CodeSet.load(background: !widget.data.preview), widget.data.load()]);
      if (mounted) {
        widget.onReady();
        setState(() => ready = true);
      }
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  @override
  void dispose() {
    anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: anim,
    builder: (c, child) {
      final t = anim.value;
      return Scaffold(
        body: Stack(
          fit: StackFit.expand,
          children: [
            if (ready || t >= .79)
              failed
                  ? const Center(
                      child: Text('Unlock your phone and restart AirTrol.'),
                    )
                  : ready
                  ? IgnorePointer(ignoring: t < 1, child: child!)
                  : const SafeArea(child: Skeleton()),
            if (t < 1)
              IgnorePointer(
                child: Opacity(
                  opacity: ((1 - t) / .21).clamp(0, 1),
                  child: Launch(t),
                ),
              ),
          ],
        ),
      );
    },
    child: widget.child,
  );
}

class Dock extends StatelessWidget {
  final int index;
  final ValueChanged<int> onTap;
  const Dock(this.index, this.onTap, {super.key});
  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 10),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(36),
            child: RepaintBoundary(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(36),
                  border: Border.all(color: context.edge),
                  color: context.surface,
                ),
                child: Row(
                  children: [
                    for (final (i, name, symbol) in [
                      (0, 'Home', Icons.home_rounded),
                      (1, 'Devices', Icons.devices_rounded),
                      (2, 'Routines', Icons.play_circle_outline_rounded),
                      (3, 'Profile', Icons.person_rounded),
                    ])
                      Expanded(
                        child: Semantics(
                          selected: i == index,
                          button: true,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => onTap(i),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  AnimatedContainer(
                                    duration: motion(context, 190),
                                    width: i == index ? 55 : 36,
                                    height: 30,
                                    decoration: BoxDecoration(
                                      color: i == index
                                          ? red.withValues(alpha: .17)
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Icon(
                                      symbol,
                                      size: 22,
                                      color: i == index
                                          ? context.accent
                                          : context.sub,
                                    ),
                                  ),
                                  FittedBox(fit: BoxFit.scaleDown, child: Text(
                                    name,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: i == index
                                          ? FontWeight.w600
                                          : FontWeight.w400,
                                      color: i == index
                                          ? context.fg
                                          : context.sub,
                                    ),
                                  )),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

// Keep only one outgoing frame. The new screen stays interactive and the
// transition repaints its overlay without rebuilding the page on every tick.
class ThemeReveal extends CustomPainter {
  final ui.Image frame;
  final Offset center;
  final Animation<double> progress;
  ThemeReveal(this.frame, this.center, this.progress) : super(repaint: progress);

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    final reach = Offset(math.max(center.dx, size.width - center.dx),
        math.max(center.dy, size.height - center.dy)).distance;
    final t = Curves.easeInOutCubic.transform(progress.value);
    final radius = 16 + reach * t;
    final path = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(bounds)
      ..addOval(Rect.fromCircle(center: center, radius: radius));
    canvas.save();
    canvas.clipPath(path);
    canvas.drawImageRect(frame, Rect.fromLTWH(0, 0,
        frame.width.toDouble(), frame.height.toDouble()), bounds, Paint());
    canvas.restore();
    canvas.drawCircle(center, radius, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = red.withValues(alpha: .45 * (1 - t)));
  }

  @override
  bool shouldRepaint(ThemeReveal old) =>
      frame != old.frame || center != old.center || progress != old.progress;
}
