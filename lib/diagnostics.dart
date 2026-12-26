part of 'main.dart';

Future<void> diagnoseRemote(BuildContext context, Appliance device,
    Control control, Library? data) => Navigator.push<void>(context,
  MaterialPageRoute(builder: (_) => ConnectionCheck(device, control, data)),
);

class ConnectionCheck extends StatefulWidget {
  final Appliance device;
  final Control control;
  final Library? data;
  const ConnectionCheck(this.device, this.control, this.data, {super.key});

  @override
  State<ConnectionCheck> createState() => _ConnectionCheckState();
}

class _ConnectionCheckState extends State<ConnectionCheck> {
  Appliance get d => widget.device;
  bool checking = false, failed = false;
  String? report;
  int? count;

  Future<void> check() async {
    if (checking) return;
    setState(() {
      checking = true;
      failed = false;
      count = null;
      report = null;
    });
    try {
      if (d.profile != Profile.pointer) {
        count = (await d.keys()).length;
        if (count == 0) throw const Failure('No commands found. Check the remote profile.');
      }
      report = await widget.control.diagnose(d).timeout(const Duration(seconds: 10));
    } catch (e) {
      failed = true;
      report = e is Failure ? e.message :
          'Could not reach the device. Check power and Wi-Fi, then try again.';
    } finally {
      if (mounted) setState(() => checking = false);
    }
  }

  @override
  Widget build(BuildContext context) => page(context, 'Connection check', [
    Text(d.name, style: heading),
    gap,
    Text('${d.room} · ${d.link}', style: TextStyle(color: context.sub)),
    gap,
    if (d.profile == Profile.pointer) ...[
      const Text('Check that Bluetooth is on and your computer is paired.'),
      gap,
      FilledButton(onPressed: () => Navigator.push(context, MaterialPageRoute(
        builder: (_) => BluetoothPad(widget.data, existing: d))),
        child: const Text('Open trackpad')),
    ] else ...[
      ListTile(contentPadding: EdgeInsets.zero, leading: Icon(deviceIcon(d.kind)),
        title: Text(d.label),
        subtitle: Text(count == null ? 'Remote profile' : '$count commands available')),
      Divider(color: context.edge),
      gap,
      if (checking) const LinearProgressIndicator()
      else Semantics(liveRegion: true, child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(report == null ? Icons.info_outline :
              failed ? Icons.error_outline : Icons.check_circle_outline, color: context.accent),
          const SizedBox(width: 12),
          Expanded(child: Text(report ?? (d.online
            ? 'Check the saved connection without sending a remote command.'
            : 'Check the infrared emitter and buttons without transmitting a signal.'),
            style: const TextStyle(height: 1.45))),
        ])),
      const SizedBox(height: 28),
      FilledButton(onPressed: checking ? null : check,
        child: Text(checking ? 'Checking…' : report == null ? 'Run check' : 'Check again')),
      if (widget.data != null && d.online)
        TextButton(onPressed: checking ? null : () async {
          await reconnect(context, d, widget.data!, widget.control);
          if (mounted) setState(() { report = null; failed = false; });
        }, child: const Text('Reconnect')),
    ],
  ]);
}
