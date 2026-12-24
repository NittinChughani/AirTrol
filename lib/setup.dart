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
  Choice? choice;
  String? command;
  Future<Map<String, String>>? available;
  void select(Choice c, String ip) {
    setState(() {
      FocusScope.of(context).unfocus();
      choice = c;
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
    for (final c in [name, room, address, secret]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> test() async {
    final p = choice!.profile;
    final device = Appliance(
      p,
      name.text.trim(),
      room.text.trim(),
      address: address.text.trim(),
      codeId: choice!.entry?.id ?? "",
      key: secret.text.trim(),
    );
    setState(() {
      issue = null;
      waiting = true;
    });
    try {
      if (device.name.isEmpty || device.room.isEmpty) {
        throw const Failure('Enter a name and room.');
      }
      if (!verified) {
        await widget.control.send(device, switch (p) {
          Profile.catalog => command!,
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
                      : p.kind != 'TV'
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
        const Text('Point the infrared emitter at the appliance.'),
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
  const SignIn(this.account, {super.key});
  @override
  State<SignIn> createState() => _SignInState();
}

class _SignInState extends State<SignIn> {
  final email = TextEditingController(), password = TextEditingController();
  bool create = true, busy = false;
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
        'Keep two remotes as a guest. Sign in for free to add more. Your devices and TV keys stay on this phone.',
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
