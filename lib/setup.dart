part of 'main.dart';

class Setup extends StatefulWidget {
  final Library data;
  final Control control;
  const Setup(this.data, this.control, {super.key});
  @override
  State<Setup> createState() => _SetupState();
}

class _SetupState extends State<Setup> {
  final name = TextEditingController();
  final room = TextEditingController(text: 'Living room');
  final address = TextEditingController();
  final secret = TextEditingController();
  final entity = TextEditingController(),
      group = TextEditingController(),
      learned = TextEditingController();
  bool bridge = false;
  Choice? choice;
  String? command;
  Future<Map<String, String>>? available;
  void select(Choice c, String ip) {
    setState(() {
      FocusScope.of(context).unfocus();
      choice = c;
      bridge = !ir && c.entry != null;
      entity.clear();
      group.clear();
      learned.clear();
      address.text = ip;
      name.text = c.entry == null ? c.kind : '${c.brand} ${c.kind}';
      command = null;
      available = c.entry?.commands();
    });
  }

  void reset() {
    setState(() {
      choice = null;
      verified = false;
      issue = null;
      secret.clear();
    });
  }

  bool ir = false, waiting = false, verified = false;
  String? issue;
  @override
  void initState() {
    super.initState();
    check();
  }

  Future<void> check() async {
    try {
      final ok = await widget.control.emitter();
      if (mounted) setState(() => ir = ok);
    } catch (_) {
      /* Wi-Fi remains available. */
    }
  }

  @override
  void dispose() {
    for (final c in [name, room, address, secret, entity, group, learned]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> test({bool learn = false}) async {
    final p = choice!.profile;
    final device = Appliance(
      p,
      name.text.trim(),
      room.text.trim(),
      address: p == Profile.catalog && !bridge ? '' : address.text.trim(),
      entity:
          bridge ||
              [
                Profile.light,
                Profile.media,
                Profile.hub,
                Profile.androidTv,
                Profile.ptz,
                Profile.pc,
              ].contains(p)
          ? entity.text.trim()
          : '',
      group: group.text.trim(),
      learned: p == Profile.hub ? [learned.text.trim()] : [],

      codeId: choice!.entry?.id ?? "",
      key: p == Profile.catalog && !bridge ? '' : secret.text.trim(),
    );
    setState(() {
      issue = null;
      waiting = true;
    });
    try {
      if (device.name.isEmpty || device.room.isEmpty) {
        throw const Failure('Enter a name and room.');
      }
      if (learn) {
        verified = false;
        await networkCommand(device, learned.text.trim(), learn: true);
        if (mounted) {
          context.say(
            'Learning request sent. Check your hub, then test the key.',
          );
        }
        return;
      }
      if (bridge && device.entity.isEmpty) {
        throw const Failure('Enter your remote entity.');
      }
      if (!verified) {
        await widget.control.send(device, switch (p) {
          Profile.catalog => command!,
          Profile.hub => learned.text.trim(),
          Profile.media || Profile.pc => 'Volume up',
          Profile.androidTv => 'Home',
          Profile.ptz => 'Right',
          Profile.wled || Profile.light => 'On',
          Profile.fan => 'Light',
          Profile.projector => 'Menu',
          Profile.ac => 'Set',
          _ => 'Volume up',
        });
        if (!mounted) return;
        verified =
            await showDialog<bool>(
              context: context,
              builder: (c) => AlertDialog(
                title: Text(
                  p == Profile.catalog
                      ? 'Did the device respond to “$command”?'
                      : p.kind != 'TV' && p != Profile.media
                      ? 'Did the ${p.kind.toLowerCase()} respond?'
                      : 'Did the volume go up?',
                ),
                content: const Text(
                  'Only save this remote if the device responded.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(c, false),
                    child: const Text('No'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(c, true),
                    child: const Text('Yes'),
                  ),
                ],
              ),
            ) ??
            false;
        if (!verified) {
          throw const Failure(
            'Check the model and connection. Only the listed profiles are supported.',
          );
        }
      } else {
        await widget.data.add(device);
        if (mounted) Navigator.pop(context, device);
      }
    } catch (e) {
      issue = e is Failure
          ? e.message
          : 'Could not connect. Check your TV settings, Wi-Fi or infrared emitter.';
    } finally {
      if (mounted) setState(() => waiting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = choice;
    return IndexedStack(
      index: c == null ? 0 : 1,
      children: [
        Browser(
          ir,
          select,
          widget.data,
          widget.control,
          (d) {
            if (mounted) Navigator.pop(context, d);
          },
          c == null
              ? null
              : waiting
              ? () {}
              : reset,
        ),
        if (c != null) form(c),
      ],
    );
  }

  Widget connectionField(
    TextEditingController controller,
    String label, {
    bool hide = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextField(
      controller: controller,
      enabled: !waiting,
      obscureText: hide,
      autocorrect: false,
      enableSuggestions: false,
      onChanged: (_) => setState(() => verified = false),
      decoration: InputDecoration(labelText: label),
    ),
  );
  Widget form(Choice choice) {
    final p = choice.profile;
    return page(context, 'Add device', [
      Text(choice.entry?.label ?? p.label, style: heading),
      gap,
      TextField(
        enabled: !waiting,
        controller: name,
        maxLength: 38,
        decoration: const InputDecoration(labelText: 'Device name'),
      ),
      gap,
      TextField(
        enabled: !waiting,
        controller: room,
        maxLength: 30,
        decoration: const InputDecoration(labelText: 'Room'),
      ),
      gap,
      if (p == Profile.sony) ...[
        const Text(
          'On your own BRAVIA, enable IP control with a pre-shared key. Use a trusted home network. This TV protocol sends its key unencrypted over local Wi-Fi.',
        ),
        gap,
        TextField(
          enabled: !waiting,
          controller: address,
          onChanged: (_) => setState(() => verified = false),
          decoration: const InputDecoration(
            labelText: 'TV local IPv4 address',
            hintText: '192.168.1.50',
          ),
        ),
        gap,
        TextField(
          enabled: !waiting,
          controller: secret,
          obscureText: true,
          onChanged: (_) => setState(() => verified = false),
          decoration: const InputDecoration(labelText: 'TV pre-shared key'),
        ),
        gap,
      ] else ...[
        if (p == Profile.catalog && ir)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Use a Broadlink hub'),
            value: bridge,
            onChanged: waiting
                ? null
                : (v) => setState(() {
                    bridge = v;
                    verified = false;
                  }),
          ),
        if (p == Profile.wled)
          connectionField(address, 'WLED local IPv4 address'),
        if ([
              Profile.light,
              Profile.media,
              Profile.hub,
              Profile.androidTv,
              Profile.ptz,
              Profile.pc,
            ].contains(p) ||
            bridge) ...[
          if (p == Profile.ptz)
            const Text(
              'Use a camera you own that supports relative movement through the ONVIF integration. The test moves it slightly to the right.',
            ),
          if (p == Profile.pc)
            const Text(
              'Requires a computer exposed as a media player in Home Assistant. Media controls only.',
            ),
          if (p == Profile.androidTv)
            const Text('Choose an already paired Android TV Remote entity.'),
          const Text(
            'Use your own trusted Home Assistant server over HTTPS. The token stays on this phone.',
          ),
          gap,
          connectionField(address, 'Server URL'),
          connectionField(secret, 'Long-lived access token', hide: true),
          EntityPicker(
            p,
            address,
            secret,
            entity,
            () => setState(() => verified = false),
          ),
          connectionField(
            entity,
            p == Profile.light
                ? 'light.lounge'
                : p == Profile.ptz
                ? 'camera.patio'
                : p == Profile.androidTv
                ? 'remote.lounge'
                : p == Profile.media || p == Profile.pc
                ? 'media_player.tv'
                : 'remote.broadlink',
          ),
          if (p == Profile.hub) ...[
            connectionField(group, 'Device group'),
            connectionField(learned, 'Command name'),
            const Text(
              'To learn a new command, tap Learn and point the original remote at the hub. Press the key when prompted.',
            ),
            OutlinedButton(
              onPressed: waiting ? null : () => test(learn: true),
              child: const Text('Learn infrared key'),
            ),
            gap,
          ],
        ] else if (p.link == 'Infrared')
          const Text('Point your phone at the appliance.'),
        if (p == Profile.catalog) ...[
          gap,
          FutureBuilder<Map<String, String>>(
            future: available,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const Text(
                  'Could not load the commands. Choose another model.',
                );
              }
              if (!snapshot.hasData) return const LinearProgressIndicator();
              return OutlinedButton.icon(
                icon: const Icon(Icons.tune),
                onPressed: waiting
                    ? null
                    : () async {
                        final picked = await showModalBottomSheet<String>(
                          context: context,
                          isScrollControlled: true,
                          useSafeArea: true,
                          builder: (c) => FractionallySizedBox(
                            heightFactor: .8,
                            child: CommandPicker(snapshot.data!.keys.toList()),
                          ),
                        );
                        if (mounted && picked != null) {
                          setState(() {
                            command = picked;
                            verified = false;
                            issue = null;
                          });
                        }
                      },
                label: Text(command ?? 'Choose a test command'),
              );
            },
          ),
        ],
        gap,
      ],
      if (issue != null) ...[
        Text(issue!, style: TextStyle(color: context.accent)),
        gap,
      ],
      FilledButton(
        onPressed: waiting || (p == Profile.catalog && command == null)
            ? null
            : test,
        child: Text(
          waiting
              ? 'Please wait…'
              : verified
              ? 'Save remote'
              : p == Profile.catalog
              ? 'Test ${command ?? 'command'}'
              : p == Profile.ptz
              ? 'Test pan right'
              : p == Profile.androidTv
              ? 'Test Home'
              : p == Profile.hub
              ? 'Test learned key'
              : p == Profile.light || p == Profile.wled
              ? 'Test power on'
              : p == Profile.fan
              ? 'Test fan light'
              : p == Profile.projector
              ? 'Test menu'
              : p == Profile.ac
              ? 'Test cooling at 24°C'
              : 'Test volume +',
        ),
      ),
      TextButton(
        onPressed: waiting ? null : reset,
        child: const Text('Choose another model'),
      ),
    ], onBack: waiting ? () {} : reset);
  }
}

Widget page(
  BuildContext c,
  String title,
  List<Widget> children, {
  VoidCallback? onBack,
}) => Scaffold(
  appBar: AppBar(
    title: Text(title),
    leading: onBack == null ? null : BackButton(onPressed: onBack),
  ),
  body: SafeArea(
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: ListView(padding: const EdgeInsets.all(24), children: children),
      ),
    ),
  ),
);

class SignIn extends StatefulWidget {
  final Account account;
  final bool create;
  const SignIn(this.account, {super.key, this.create = true});
  @override
  State<SignIn> createState() => _SignInState();
}

class _SignInState extends State<SignIn> {
  final email = TextEditingController(), password = TextEditingController();
  late bool create = widget.create;
  bool busy = false;
  String? issue;
  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    setState(() {
      busy = true;
      issue = null;
    });
    try {
      if (widget.account.email != null) {
        await widget.account.exit();
      } else {
        await widget.account.enter(email.text.trim(), password.text, create);
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          issue = e is Failure
              ? e.message
              : 'Could not reach sign-in. Check your connection.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => page(context, 'Account', [
    if (widget.account.email != null) ...[
      Text(widget.account.email!, style: heading),
      gap,
      const Text('Your saved remotes stay on this phone when you sign out.'),
      gap,
      OutlinedButton(
        onPressed: busy ? null : submit,
        child: const Text('Sign out'),
      ),
    ] else ...[
      Text(create ? 'Add more devices' : 'Welcome back', style: heading),
      gap,
      const Text(
        'Keep two remotes as a guest. Sign in for free to add more. Cloud backup is optional. Connection keys stay on this phone.',
      ),
      gap,
      TextField(
        controller: email,
        keyboardType: TextInputType.emailAddress,
        autofillHints: const [AutofillHints.email],
        decoration: const InputDecoration(labelText: 'Email'),
      ),
      gap,
      TextField(
        controller: password,
        obscureText: true,
        autofillHints: [
          create ? AutofillHints.newPassword : AutofillHints.password,
        ],
        decoration: const InputDecoration(
          labelText: 'Password',
          helperText: 'At least 8 characters',
        ),
      ),
      gap,
      if (issue != null) ...[
        Text(issue!, style: TextStyle(color: context.accent)),
        gap,
      ],
      FilledButton(
        onPressed: busy ? null : submit,
        child: Text(
          busy
              ? 'Please wait…'
              : create
              ? 'Create free account'
              : 'Sign in',
        ),
      ),
      TextButton(
        onPressed: busy
            ? null
            : () => setState(() {
                issue = null;
                create = !create;
              }),
        child: Text(
          create ? 'Already registered? Sign in' : 'Create an account',
        ),
      ),
    ],
  ]);
}

class EntityPicker extends StatefulWidget {
  const EntityPicker(
    this.profile,
    this.server,
    this.token,
    this.entity,
    this.changed, {
    super.key,
  });
  final Profile profile;
  final TextEditingController server, token, entity;
  final VoidCallback changed;
  @override
  State<EntityPicker> createState() => _EntityPickerState();
}

class _EntityPickerState extends State<EntityPicker> {
  bool loading = false;
  Future<void> find() async {
    setState(() => loading = true);
    final endpoint = widget.server.text.trim(), key = widget.token.text.trim();
    await guard(context, () async {
      final items = await nearbyEntities(widget.profile, endpoint, key);
      if (!mounted ||
          endpoint != widget.server.text.trim() ||
          key != widget.token.text.trim()) {
        return;
      }
      final options = {
        for (final e in items.entries) '${e.value} · ${e.key}': e.key,
      };
      final picked = await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => FractionallySizedBox(
          heightFactor: .8,
          child: CommandPicker(options.keys.toList(), title: 'Your devices'),
        ),
      );
      if (mounted && picked != null) {
        widget.entity.text = options[picked]!;
        widget.changed();
      }
    });
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 15),
    child: OutlinedButton.icon(
      onPressed: loading ? null : find,
      icon: const Icon(Icons.wifi_find),
      label: Text(loading ? 'Finding devices…' : 'Find on my server'),
    ),
  );
}
