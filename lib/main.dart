import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'store.dart';

const bg = Color(0xFF0A0E1F);
const card = Color(0xFF161C35);
const line = Color(0xFF2F3965);
const cyan = Color(0xFF7EE8FA);
const green = Color(0xFF6FF0B0);
const muted = Color(0xFFAAB3D6);

final store = AppStore();

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  store.init();
  runApp(MaterialApp(
    title: 'SN VPN',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: bg,
      colorScheme: const ColorScheme.dark(
          primary: cyan, onPrimary: Color(0xFF06131F), surface: bg),
      appBarTheme: const AppBarTheme(backgroundColor: bg),
    ),
    home: const HomePage(),
  ));
}

void go(BuildContext c, Widget page) =>
    Navigator.push(c, MaterialPageRoute(builder: (_) => page));

void toast(BuildContext c, String m) =>
    ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(m)));

String size(num b) {
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  var v = b.toDouble();
  var i = 0;
  while (v >= 1024 && i < units.length - 1) {
    v /= 1024;
    i++;
  }
  return '${v.toStringAsFixed(i == 0 ? 0 : 1)} ${units[i]}';
}

Widget box(Widget child, {Color? border, VoidCallback? onTap}) => Material(
      color: card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: border ?? card),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.all(16), child: child),
      ),
    );

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: const Text('SN VPN',
            style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 2)),
        leading: IconButton(
          tooltip: 'Settings',
          icon: const Icon(Icons.menu),
          onPressed: () => go(context, const SettingsPage()),
        ),
        actions: [
          IconButton(
            tooltip: 'Key ထည့်ရန်',
            icon: const Icon(Icons.add),
            onPressed: () => go(context, const AddPage()),
          ),
        ],
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([store, store.status]),
          builder: (context, _) {
            final s = store.status.value;
            final on = store.connected;
            final busy =
                !on && (store.connecting || s.state != 'DISCONNECTED');
            return ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Center(child: powerButton(context, on, busy)),
                const SizedBox(height: 18),
                Text(
                  on
                      ? 'ချိတ်ဆက်ပြီး'
                      : busy
                          ? 'ချိတ်နေပါတယ်...'
                          : 'ချိတ်ရန် နှိပ်ပါ',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 20,
                      height: 1.8,
                      color: on ? green : muted),
                ),
                Text(on ? s.duration : '00:00:00',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 30)),
                const SizedBox(height: 18),
                Row(children: [
                  Expanded(
                      child: speed('↓ Download', on ? s.downloadSpeed : 0)),
                  const SizedBox(width: 12),
                  Expanded(child: speed('↑ Upload', on ? s.uploadSpeed : 0)),
                ]),
                if (store.total > 0 || store.expire > 0) ...[
                  const SizedBox(height: 12),
                  usage(),
                ],
                const SizedBox(height: 12),
                box(
                  Row(children: [
                    const Icon(Icons.public, color: cyan),
                    const SizedBox(width: 12),
                    Expanded(
                        child: Text(store.current?.name ?? 'Server မရှိသေးပါ',
                            overflow: TextOverflow.ellipsis)),
                    const Icon(Icons.chevron_right, color: muted),
                  ]),
                  border: line,
                  onTap: () => go(context, const ServersPage()),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget powerButton(BuildContext context, bool on, bool busy) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 400),
      width: 250,
      height: 250,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: on ? green : line, width: 2),
        boxShadow: [
          BoxShadow(
              color: (on ? green : cyan).withAlpha(on ? 80 : 30),
              blurRadius: 60,
              blurStyle: BlurStyle.outer),
        ],
      ),
      child: Material(
        color: on ? green : const Color(0xFF1D2444),
        shape: const CircleBorder(side: BorderSide(color: card, width: 10)),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () async {
            final error = await store.toggle();
            if (error != null && context.mounted) toast(context, error);
          },
          child: busy
              ? const Center(child: CircularProgressIndicator())
              : Icon(Icons.power_settings_new,
                  size: 80,
                  color: on ? const Color(0xFF06231A) : cyan,
                  semanticLabel: 'ချိတ်ဆက် / ဖြုတ်'),
        ),
      ),
    );
  }

  Widget speed(String label, Object value) => box(Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: muted, fontSize: 12)),
          Text('${size(num.tryParse('$value') ?? 0)}/s',
              style:
                  const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        ],
      ));

  Widget usage() {
    final days = store.expire > 0
        ? DateTime.fromMillisecondsSinceEpoch(store.expire * 1000)
            .difference(DateTime.now())
        : null;
    return box(Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
            'Data ${size(store.used)} / ${store.total > 0 ? size(store.total) : 'Unlimited'}'),
        if (days != null)
          Text(
              days.isNegative ? 'သက်တမ်းကုန်ပါပြီ' : '${days.inDays} ရက် ကျန်',
              style: const TextStyle(color: muted, height: 1.8)),
        if (store.total > 0) ...[
          const SizedBox(height: 8),
          LinearProgressIndicator(
              value: (store.used / store.total).clamp(0.0, 1.0),
              backgroundColor: line),
        ],
      ],
    ));
  }
}

class ServersPage extends StatelessWidget {
  const ServersPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Servers')),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(20),
          children: [
            FilledButton(
              onPressed: store.testing ? null : store.pickFastest,
              style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
              child: Text(store.testing
                  ? 'စစ်နေပါတယ်...'
                  : 'အမြန်ဆုံး Server ကို ရွေးမယ်'),
            ),
            if (store.servers.isEmpty)
              const Padding(
                padding: EdgeInsets.all(32),
                child:
                    Text('Server မရှိသေးပါ', textAlign: TextAlign.center),
              ),
            for (var i = 0; i < store.servers.length; i++)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: row(i, store.servers[i]),
              ),
          ],
        ),
      ),
    );
  }

  Widget row(int i, Server s) {
    final p = s.ping;
    return box(
      Row(children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(s.name, overflow: TextOverflow.ellipsis),
              Text(s.protocol,
                  style: const TextStyle(color: muted, fontSize: 12)),
            ],
          ),
        ),
        if (p != null)
          Text(p > 0 ? '$p ms' : 'မရ',
              style: TextStyle(
                  color: p <= 0
                      ? const Color(0xFFFF9A9A)
                      : p < 150
                          ? green
                          : const Color(0xFFFFD37A))),
        IconButton(
          tooltip: 'ဖျက်ရန်',
          icon: const Icon(Icons.close, size: 18, color: muted),
          onPressed: store.testing ? null : () => store.remove(i),
        ),
      ]),
      border: i == store.selected ? cyan : null,
      onTap: store.testing ? null : () => store.select(i),
    );
  }
}

class AddPage extends StatefulWidget {
  const AddPage({super.key});

  @override
  State<AddPage> createState() => _AddPageState();
}

class _AddPageState extends State<AddPage> {
  final input = TextEditingController();
  bool busy = false;

  Future<void> add(String text) async {
    if (text.trim().isEmpty || busy) return;
    setState(() => busy = true);
    final message = await store.add(text);
    if (!mounted) return;
    setState(() => busy = false);
    toast(context, message);
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Key ထည့်ရန်')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          box(
            const Center(child: Text('Clipboard ကနေ ထည့်မယ်')),
            border: line,
            onTap: () async {
              final data = await Clipboard.getData('text/plain');
              await add(data?.text ?? '');
            },
          ),
          const SizedBox(height: 12),
          box(
            const Center(child: Text('QR Code ဖတ်မယ်')),
            border: line,
            onTap: () async {
              final code = await Navigator.push<String>(context,
                  MaterialPageRoute(builder: (_) => const ScanPage()));
              if (code != null) await add(code);
            },
          ),
          const SizedBox(height: 24),
          TextField(
            controller: input,
            minLines: 1,
            maxLines: 8,
            decoration: const InputDecoration(
                labelText: 'Subscription link / key / WireGuard config',
                border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: busy ? null : () => add(input.text),
            style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
            child: Text(busy ? 'ခဏစောင့်ပါ...' : 'ထည့်မယ်'),
          ),
        ],
      ),
    );
  }
}

class ScanPage extends StatefulWidget {
  const ScanPage({super.key});

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> {
  bool done = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('QR Code')),
      body: MobileScanner(
        onDetect: (capture) {
          final value = capture.barcodes.firstOrNull?.rawValue;
          if (done || value == null) return;
          done = true;
          Navigator.pop(context, value);
        },
      ),
    );
  }
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) => ListView(
          children: [
            ListTile(
              title: const Text('Subscription update လုပ်မယ်'),
              enabled: store.subUrl.isNotEmpty,
              onTap: () async {
                final m = await store.loadSubscription(store.subUrl);
                if (context.mounted) toast(context, m);
              },
            ),
            ListTile(
              title: const Text('အားလုံး ဖျက်မယ်'),
              textColor: const Color(0xFFFF9A9A),
              onTap: () async {
                final yes = await showDialog<bool>(
                  context: context,
                  builder: (c) => AlertDialog(
                    content: const Text('Server အားလုံး ဖျက်မှာလား?'),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(c, false),
                          child: const Text('မဖျက်ပါ')),
                      TextButton(
                          onPressed: () => Navigator.pop(c, true),
                          child: const Text('ဖျက်မယ်')),
                    ],
                  ),
                );
                if (yes == true) await store.clear();
              },
            ),
            const ListTile(
                title: Text('SN VPN'), subtitle: Text('Version 1.0.1')),
          ],
        ),
      ),
    );
  }
}
