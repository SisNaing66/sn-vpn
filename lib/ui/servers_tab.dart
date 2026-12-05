import 'package:flutter/material.dart';

import '../store.dart';
import 'theme.dart';

class ServersTab extends StatelessWidget {
  const ServersTab(this.store, {super.key});
  final AppStore store;

  Future<void> run(BuildContext context, Future<String?> action) async {
    final error = await action;
    if (context.mounted) toast(context, error);
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: [
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: store.testing || store.servers.isEmpty
                    ? null
                    : () => run(context, store.pickFastest()),
                icon: const Icon(Icons.bolt_rounded),
                label: const Text('အမြန်ဆုံး ရွေးမယ်'),
                style: FilledButton.styleFrom(minimumSize: const Size(0, 50)),
              ),
            ),
            const SizedBox(width: 10),
            OutlinedButton.icon(
              onPressed: store.testing || store.servers.isEmpty
                  ? null
                  : store.testAll,
              icon: store.testing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.speed_rounded),
              label: const Text('Ping'),
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 50)),
            ),
          ],
        ),
        if (store.servers.isEmpty)
          const Padding(
            padding: EdgeInsets.all(40),
            child: Text('Server မရှိသေးပါ\n+ ကိုနှိပ်ပြီး ထည့်ပါ',
                textAlign: TextAlign.center,
                style: TextStyle(color: muted, height: 2)),
          ),
        for (var i = 0; i < store.servers.length; i++)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: row(context, i, store.servers[i]),
          ),
      ],
    );
  }

  Widget row(BuildContext context, int i, Server server) {
    final (flag, name) = splitFlag(server.name);
    final p = server.ping;
    return Glass(
      highlight: i == store.selected,
      padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
      onTap: store.testing ? null : () => run(context, store.select(i)),
      child: Row(
        children: [
          FlagBadge(flag),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w600)),
                Text(server.protocol,
                    style: const TextStyle(color: muted, fontSize: 12)),
              ],
            ),
          ),
          if (p != null)
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: pingColor(p).withValues(alpha: 0.13),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(p > 0 ? '$p ms' : 'မရ',
                  style: TextStyle(color: pingColor(p), fontSize: 13)),
            ),
          IconButton(
            tooltip: 'ဖျက်ရန်',
            icon: const Icon(Icons.delete_outline, size: 20, color: muted),
            onPressed: store.testing ? null : () => store.remove(i),
          ),
        ],
      ),
    );
  }
}
