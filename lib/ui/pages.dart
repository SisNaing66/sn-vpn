import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:installed_apps/app_info.dart';
import 'package:installed_apps/installed_apps.dart';

import '../i18n.dart';
import '../redact.dart';
import '../store.dart';
import 'theme.dart';

class RoutingPage extends StatefulWidget {
  const RoutingPage(this.store, {super.key});
  final AppStore store;

  @override
  State<RoutingPage> createState() => _RoutingPageState();
}

class _RoutingPageState extends State<RoutingPage> {
  late final direct =
      TextEditingController(text: widget.store.settings.directList);
  late final block =
      TextEditingController(text: widget.store.settings.blockList);
  late bool lan = widget.store.settings.bypassLan;

  Widget field(TextEditingController c, String label) => Padding(
        padding: const EdgeInsets.only(top: 16),
        child: TextField(
          controller: c,
          minLines: 3,
          maxLines: 8,
          decoration: InputDecoration(
            labelText: label,
            alignLabelWithHint: true,
            hintText: 'example.com\n1.2.3.0/24',
            border: const OutlineInputBorder(),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Routing')),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(tr('LAN ကို တိုက်ရိုက်သွား', 'Bypass LAN')),
              value: lan,
              onChanged: (v) => setState(() => lan = v),
            ),
            field(direct, tr('VPN မဖြတ်ဘဲ သွားမယ်', 'Go direct')),
            field(block, tr('ပိတ်ထားမယ်', 'Block')),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () async {
                widget.store.settings
                  ..bypassLan = lan
                  ..directList = direct.text.trim()
                  ..blockList = block.text.trim();
                await widget.store.save();
                if (!context.mounted) return;
                toast(
                    context,
                    tr('သိမ်းပြီးပါပြီ။ VPN ပြန်ချိတ်ပါ',
                        'Saved. Reconnect to apply'));
                Navigator.pop(context);
              },
              child: Text(tr('သိမ်းမယ်', 'Save')),
            ),
          ],
        ),
      );
}

class AppsPage extends StatefulWidget {
  const AppsPage(this.store, {super.key});
  final AppStore store;

  @override
  State<AppsPage> createState() => _AppsPageState();
}

class _AppsPageState extends State<AppsPage> {
  late final Future<List<AppInfo>> apps = InstalledApps.getInstalledApps(
    excludeSystemApps: false,
    excludeNonLaunchableApps: true,
    withIcon: true,
  );
  String search = '';

  @override
  Widget build(BuildContext context) {
    final bypass = widget.store.settings.bypassApps;
    return Scaffold(
      appBar: AppBar(title: Text(tr('App အလိုက် Proxy', 'Per-app proxy'))),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(
              tr('အမှန်ခြစ်ထားတဲ့ app တွေက VPN မသုံးပါ။ ပြင်ပြီးရင် VPN ပြန်ချိတ်ပါ။',
                  'Ticked apps skip the VPN. Reconnect after changing.'),
              style: TextStyle(color: context.muted, height: 1.8),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: TextField(
              decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder()),
              onChanged: (v) => setState(() => search = v.toLowerCase()),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<AppInfo>>(
              future: apps,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(child: Text('${snapshot.error}'));
                }
                final all = snapshot.data;
                if (all == null) {
                  return const Center(child: CircularProgressIndicator());
                }
                final list = all
                    .where((a) =>
                        a.name.toLowerCase().contains(search) ||
                        a.packageName.contains(search))
                    .toList()
                  ..sort((a, b) =>
                      a.name.toLowerCase().compareTo(b.name.toLowerCase()));
                return ListView.builder(
                  itemCount: list.length,
                  itemBuilder: (context, i) {
                    final app = list[i];
                    final icon = app.icon;
                    return CheckboxListTile(
                      secondary: icon == null || icon.isEmpty
                          ? const Icon(Icons.android)
                          : Image.memory(icon, width: 36, height: 36),
                      title: Text(app.name),
                      subtitle: Text(app.packageName,
                          style: const TextStyle(fontSize: 11)),
                      value: bypass.contains(app.packageName),
                      onChanged: (v) async {
                        v == true
                            ? bypass.add(app.packageName)
                            : bypass.remove(app.packageName);
                        setState(() {});
                        await widget.store.save();
                      },
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class StatsPage extends StatelessWidget {
  const StatsPage(this.store, {super.key});
  final AppStore store;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(tr('စာရင်းအင်း', 'Statistics'))),
        body: ValueListenableBuilder(
          valueListenable: store.status,
          builder: (context, s, _) => ListView(
            children: [
              for (final (label, value) in [
                (tr('ချိတ်ထားချိန်', 'Connected time'), s.duration),
                ('Download', size(s.download)),
                ('Upload', size(s.upload)),
                (tr('Server အရေအတွက်', 'Servers'), '${store.servers.length}'),
              ])
                ListTile(title: Text(label), trailing: Text(value)),
            ],
          ),
        ),
      );
}

class LogsPage extends StatefulWidget {
  const LogsPage(this.store, {super.key});
  final AppStore store;

  @override
  State<LogsPage> createState() => _LogsPageState();
}

class _LogsPageState extends State<LogsPage> {
  late Future<List<String>> logs = widget.store.v2ray.getLogs();

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Logs'),
          actions: [
            IconButton(
              tooltip: tr('Copy (လိပ်စာ ဖျောက်ပြီး)', 'Copy (addresses hidden)'),
              icon: const Icon(Icons.copy),
              onPressed: () async {
                final lines = await widget.store.v2ray.getLogs();
                final last = lines.length > 150
                    ? lines.sublist(lines.length - 150)
                    : lines;
                await Clipboard.setData(
                    ClipboardData(text: redact(last.join('\n'))));
                if (context.mounted) {
                  toast(context, tr('Copy ကူးပြီးပါပြီ', 'Copied'));
                }
              },
            ),
            IconButton(
              tooltip: tr('ရှင်းမယ်', 'Clear'),
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                await widget.store.v2ray.clearLogs();
                setState(() => logs = widget.store.v2ray.getLogs());
              },
            ),
            IconButton(
              tooltip: tr('ပြန်ဖတ်မယ်', 'Reload'),
              icon: const Icon(Icons.refresh),
              onPressed: () =>
                  setState(() => logs = widget.store.v2ray.getLogs()),
            ),
          ],
        ),
        body: FutureBuilder<List<String>>(
          future: logs,
          builder: (context, snapshot) {
            final lines = snapshot.data;
            if (lines == null) {
              return const Center(child: CircularProgressIndicator());
            }
            if (lines.isEmpty) {
              return Center(child: Text(tr('Log မရှိပါ', 'No logs')));
            }
            return SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: SelectableText(lines.join('\n'),
                  style: const TextStyle(
                      fontSize: 11, fontFamily: 'monospace')),
            );
          },
        ),
      );
}

class FaqPage extends StatelessWidget {
  const FaqPage({super.key});

  @override
  Widget build(BuildContext context) {
    final faq = [
      (
        tr('Subscription ထည့်လို့ မရဘူး', 'A subscription will not load'),
        tr('Server တစ်ခုနဲ့ VPN အရင်ချိတ်ပြီး ပြန်ထည့်ကြည့်ပါ။',
            'Connect the VPN with any server first, then add it again.'),
      ),
      (
        tr('ချိတ်ပြီး internet မရဘူး', 'Connected but no internet'),
        tr('တခြား server ရွေးပါ။ Fragment / Mux ဖွင့်ထားရင် ပိတ်ကြည့်ပါ။',
            'Pick another server. Turn Fragment and Mux off.'),
      ),
      (
        'TCP / Real delay',
        tr('TCP က server အထိ ချိတ်ချိန်ပါ။ Real delay က VPN ဖြတ်ပြီး website ရောက်ချိန်ပါ။',
            'TCP is the time to reach the server. Real delay is the time to reach a website through it.'),
      ),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('FAQ')),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          for (final (q, a) in faq)
            ExpansionTile(
              title: Text(q, style: const TextStyle(height: 1.8)),
              childrenPadding: const EdgeInsets.all(16),
              children: [Text(a, style: const TextStyle(height: 1.8))],
            ),
        ],
      ),
    );
  }
}
