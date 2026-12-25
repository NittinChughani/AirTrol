part of 'main.dart';

const directions = ['Up', 'Down', 'Left', 'Right'];
bool hasPad(List<String> keys) => directions.every(keys.contains);
String swipeKey(Offset delta) => delta.dx.abs() > delta.dy.abs()
    ? (delta.dx < 0 ? 'Left' : 'Right')
    : (delta.dy < 0 ? 'Up' : 'Down');
Widget padButton(
  BuildContext c,
  Appliance d,
  List<String> keys,
  Control control,
) => IconButton(
  tooltip: 'Swipe pad',
  icon: const Icon(Icons.touch_app_outlined),
  onPressed: () => Navigator.push(
    c,
    MaterialPageRoute(builder: (_) => SwipePad(d, keys, control)),
  ),
);

class SwipePad extends StatefulWidget {
  final Appliance d;
  final List<String> keys;
  final Control control;
  const SwipePad(this.d, this.keys, this.control, {super.key});
  @override
  State<SwipePad> createState() => _SwipePadState();
}

class _SwipePadState extends State<SwipePad> {
  bool busy = false;
  String? status;
  Future<void> press(String k) async {
    if (busy) return;
    HapticFeedback.selectionClick();
    setState(() {
      busy = true;
      status = k;
    });
    try {
      await widget.control.send(widget.d, k);
    } catch (e) {
      status = e is Failure ? e.message : 'Could not send command.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final keys = widget.keys;
    final center = ['OK', 'Enter', 'Select'].where(keys.contains).firstOrNull;
    final camera = widget.d.profile == Profile.ptz;
    return page(context, camera ? 'Camera movement' : 'Swipe pad', [
      Text(widget.d.name, style: heading),
      gap,
      Text(
        camera
            ? 'Swipe to pan or tilt your camera.'
            : center == null
            ? 'Swipe once to move one step.'
            : 'Swipe to move. Tap to select.',
        style: TextStyle(color: context.sub),
      ),
      gap,
      if (camera) CameraViewer(widget.d),
      SurfacePad(
        onMove: (p, _) => press(swipeKey(p)),
        onTap: center == null ? null : () => press(center),
        label: status ?? (camera ? 'Pan and tilt' : 'Swipe to navigate'),
      ),
      gap,
      Wrap(
        spacing: 8,
        runSpacing: 8,
        alignment: WrapAlignment.center,
        children: [
          for (final k in [
            'Back',
            'Home',
            'Menu',
            'Zoom in',
            'Zoom out',
          ].where(keys.contains))
            OutlinedButton(onPressed: () => press(k), child: Text(k)),
        ],
      ),
      if (Platform.isAndroid && !camera)
        TextButton(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const BluetoothPad(null)),
          ),
          child: const Text('Use a paired Bluetooth mouse connection'),
        ),
    ]);
  }
}

class SurfacePad extends StatefulWidget {
  final void Function(Offset, bool) onMove;
  final VoidCallback? onTap;
  final String label;
  final bool pointer;
  const SurfacePad({
    super.key,
    required this.onMove,
    this.onTap,
    required this.label,
    this.pointer = false,
  });
  @override
  State<SurfacePad> createState() => _SurfacePadState();
}

class _SurfacePadState extends State<SurfacePad> {
  Offset delta = Offset.zero;
  bool multi = false, held = false;
  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.label,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onScaleStart: (d) {
        multi = false;
        delta = Offset.zero;
        setState(() => held = true);
      },
      onScaleUpdate: (d) {
        multi |= d.pointerCount > 1;
        delta += d.focalPointDelta;
        if (widget.pointer) widget.onMove(d.focalPointDelta, multi);
      },
      onScaleEnd: (_) {
        setState(() => held = false);
        if (!widget.pointer && delta.distance > 20) widget.onMove(delta, multi);
      },
      child: AnimatedContainer(
        duration: motion(context, 120),
        height: MediaQuery.sizeOf(context).height.clamp(480, 850) * .4,
        decoration: BoxDecoration(
          color: context.surface,
          borderRadius: BorderRadius.circular(34),
          border: Border.all(color: held ? context.accent : context.edge),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _Dots(context.fg.withValues(alpha: .115)),
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  widget.pointer
                      ? Icons.mouse_outlined
                      : Icons.open_with_rounded,
                  size: 42,
                  color: context.accent,
                ),
                gap,
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Text(
                    widget.label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class _Dots extends CustomPainter {
  final Color color;
  _Dots(this.color);
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()..color = color;
    for (double x = 25; x < s.width - 20; x += 16) {
      for (double y = 25; y < s.height - 20; y += 16) {
        if ((x - s.width / 2).abs() > 92 || (y - s.height / 2).abs() > 60) {
          c.drawCircle(Offset(x, y), 1, p);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_Dots old) => old.color != color;
}

(int, int)? usKey(String c) {
  const plain = "abcdefghijklmnopqrstuvwxyz1234567890";
  final i = plain.indexOf(c.toLowerCase());
  if (i >= 0) return (c == c.toLowerCase() ? 0 : 2, i + 4);
  const normal = " -=[]\\;'\u0060,./";
  const shifted = " _+{}|:\"~<>?";
  const indices = [44, 45, 46, 47, 48, 49, 51, 52, 53, 54, 55, 56];
  if (normal.contains(c)) return (0, indices[normal.indexOf(c)]);
  if (shifted.contains(c)) return (2, indices[shifted.indexOf(c)]);
  const symbols = '!@#\$%^&*()';
  if (symbols.contains(c)) return (2, 30 + symbols.indexOf(c));
  return null;
}

class BluetoothPad extends StatefulWidget {
  final Library? data;
  final Appliance? existing;
  const BluetoothPad(this.data, {super.key, this.existing});
  @override
  State<BluetoothPad> createState() => _BluetoothPadState();
}

class _BluetoothPadState extends State<BluetoothPad> {
  static const channel = MethodChannel('airtrol/pointer');
  List<Map> devices = [];
  String? target, label, issue;
  bool connected = false, waiting = false;
  int attempt = 0;
  double speed = 1.6, scroll = 0;
  @override
  void initState() {
    super.initState();
    if ((widget.existing?.address ?? '').isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        await list();
        if (mounted && devices.length == 1 && !waiting && !connected) {
          await connect(devices.single);
        }
      });
    }
    channel.setMethodCallHandler((call) async {
      if (!mounted) return;
      if (call.method == 'state') {
        attempt++;
        setState(() {
          waiting = false;
          connected = call.arguments == true;
          issue = connected
              ? null
              : 'Disconnected. Check mouse support on the paired device.';
        });
      }
    });
  }

  @override
  void dispose() {
    attempt++;
    channel.setMethodCallHandler(null);
    release();
    super.dispose();
  }

  Future<void> release() async {
    try {
      await channel.invokeMethod('close');
    } catch (_) {}
  }

  Future<void> list() async {
    setState(() {
      waiting = true;
      issue = null;
    });
    try {
      final found = (await channel.invokeListMethod<Map>('devices')) ?? [];
      if (!mounted) return;
      final saved = widget.existing?.address;
      devices = found
          .where((d) => saved == null || saved.isEmpty || d['id'] == saved)
          .toList();
      if (devices.isEmpty) {
        issue = 'Pair your device in Bluetooth settings, then refresh.';
      }
    } catch (e) {
      issue = e is PlatformException
          ? e.message
          : 'Bluetooth mouse mode requires a compatible Android 9+ phone.';
    } finally {
      if (mounted) setState(() => waiting = false);
    }
  }

  Future<void> connect(Map device) async {
    final epoch = ++attempt;
    setState(() {
      target = device['id'];
      label = device['name'];
      waiting = true;
      issue = null;
    });
    try {
      await channel.invokeMethod('connect', target);
      await Future<void>.delayed(const Duration(seconds: 12));
      if (mounted && attempt == epoch && waiting) {
        setState(() {
          waiting = false;
          issue = 'Could not connect. Check Bluetooth mouse support.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          waiting = false;
          issue = 'Connection unavailable.';
        });
      }
    }
  }

  Future<void> report(List<int> bytes) async {
    if (!connected || !mounted) return;
    try {
      if (await channel.invokeMethod<bool>('input', bytes) == true) return;
    } catch (_) {}
    if (mounted && connected) {
      setState(() {
        connected = false;
        issue = 'Input unavailable. Reconnect your device.';
      });
    }
  }

  void click(int mask) {
    report([1, mask, 0, 0, 0]);
    report([1, 0, 0, 0, 0]);
  }

  Future<void> stroke(int code, [int modifier = 0]) async {
    await report([2, modifier, 0, code, 0, 0, 0, 0, 0]);
    await report([2, 0, 0, 0, 0, 0, 0, 0, 0]);
  }

  Future<void> type() async {
    final text = await ask(
      context,
      'Type on device · US keyboard',
      '',
      limit: 100,
    );
    if (text == null || !mounted) return;
    if (text.split('').any((c) => usKey(c) == null)) {
      context.say('Use US keyboard characters.');
      return;
    }
    for (final c in text.split('')) {
      if (!mounted || !connected) return;
      final k = usKey(c)!;
      await stroke(k.$2, k.$1);
    }
  }

  void move(Offset d, bool two) {
    if (two) {
      scroll += d.dy;
      if (scroll.abs() >= 12) {
        report([1, 0, 0, 0, scroll < 0 ? 1 : -1]);
        scroll = 0;
      }
      return;
    }
    report([
      1,
      0,
      (d.dx * speed).round().clamp(-127, 127),
      (d.dy * speed).round().clamp(-127, 127),
      0,
    ]);
  }

  Future<void> save() async {
    final data = widget.data!;
    final d =
        widget.existing ??
        Appliance(Profile.pointer, label!, 'Desk', address: target!);
    if (widget.existing == null) {
      await data.add(d);
    } else {
      d.address = target!;
      await data.save();
    }
    if (mounted) Navigator.pop(context, d);
  }

  @override
  Widget build(BuildContext context) => page(context, 'Bluetooth trackpad', [
    Text(label ?? widget.existing?.name ?? 'Choose a device', style: heading),
    gap,
    if (issue != null) Text(issue!, style: TextStyle(color: context.accent)),
    if (!connected) ...[
      const Text(
        'Pair your phone with your computer, TV or box in Bluetooth settings first. Approve the request on both devices. The receiver must support a Bluetooth mouse.',
      ),
      gap,
      if (Platform.isAndroid)
        OutlinedButton.icon(
          icon: const Icon(Icons.bluetooth_searching),
          onPressed: waiting ? null : () => guard(context, () async {
            await Library.launch.invokeMethod<void>('bluetoothSettings');
          }),
          label: const Text('Find and pair in Settings'),
        ),
      FilledButton(
        onPressed: waiting ? null : list,
        child: Text(waiting ? 'Connecting…' : 'Show paired devices'),
      ),
      gap,
      for (final d in devices)
        ListTile(
          leading: const Icon(Icons.bluetooth),
          title: Text(d['name']),
          onTap: waiting ? null : () => connect(d),
        ),
    ] else ...[
      const Text(
        'Move with one finger. Tap to click or use two fingers to scroll.',
      ),
      gap,
      SurfacePad(
        pointer: true,
        onTap: () => click(1),
        onMove: move,
        label: 'Trackpad',
      ),
      gap,
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        children: [
          OutlinedButton(
            onPressed: () => click(1),
            child: const Text('Left click'),
          ),
          OutlinedButton(
            onPressed: () => click(2),
            child: const Text('Right click'),
          ),
          IconButton(
            onPressed: type,
            tooltip: 'Keyboard',
            icon: const Icon(Icons.keyboard),
          ),
        ],
      ),
      const Text('Pointer speed'),
      Slider(
        value: speed,
        min: .5,
        max: 3,
        onChanged: (v) => setState(() => speed = v),
      ),
      Wrap(
        alignment: WrapAlignment.center,
        children: [
          for (final k in [
            ('Previous slide', 75),
            ('Space', 44),
            ('Next slide', 78),
          ])
            TextButton(onPressed: () => stroke(k.$2), child: Text(k.$1)),
        ],
      ),
      if (widget.data != null && (widget.existing?.address ?? '').isEmpty)
        FilledButton(
          onPressed: () => guard(context, save),
          child: const Text('Save trackpad'),
        ),
      TextButton(
        onPressed: () async {
          await release();
          if (context.mounted) Navigator.pop(context);
        },
        child: const Text('Disconnect'),
      ),
    ],
  ]);
}

class CameraViewer extends StatefulWidget {
  final Appliance device;
  const CameraViewer(this.device, {super.key});
  @override
  State<CameraViewer> createState() => _CameraViewerState();
}

class _CameraViewerState extends State<CameraViewer>
    with WidgetsBindingObserver {
  MemoryImage? frame;
  bool active = false, failed = false;
  int generation = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    clear();
    super.dispose();
  }

  void clear() {
    generation++;
    active = false;
    frame?.evict();
    frame = null;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && mounted) setState(clear);
  }

  Future<void> start() async {
    final session = ++generation;
    final until = DateTime.now().add(const Duration(minutes: 1));
    setState(() {
      active = true;
      failed = false;
    });
    try {
      while (mounted &&
          active &&
          session == generation &&
          DateTime.now().isBefore(until) &&
          ModalRoute.of(context)?.isCurrent == true) {
        final data = await cameraFrame(widget.device);
        if (!mounted || session != generation) return;
        frame?.evict();
        setState(() => frame = MemoryImage(data));
        await Future<void>.delayed(const Duration(seconds: 1));
      }
    } catch (_) {
      if (session == generation) failed = true;
    } finally {
      if (mounted && session == generation) setState(clear);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      if (failed)
        const Text('Could not load the camera preview. Check camera access.'),
      if (active)
        AspectRatio(
          aspectRatio: 16 / 9,
          child: frame == null
              ? const Skeleton()
              : Image(
                  image: frame!,
                  gaplessPlayback: true,
                  fit: BoxFit.contain,
                  errorBuilder: (_, e, s) =>
                      const Center(child: Text('Image unavailable.')),
                ),
        ),
      TextButton.icon(
        onPressed: active ? () => setState(clear) : start,
        icon: Icon(active ? Icons.visibility_off : Icons.videocam_outlined),
        label: Text(active ? 'Stop preview' : 'View camera · 60 seconds'),
      ),
    ],
  );
}
