import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../i18n.dart';
import '../store.dart';
import 'theme.dart';
import 'usage_card.dart';

class ServersTab extends StatelessWidget {
  const ServersTab(this.store, {super.key});
  final AppStore store;

  Future<void> run(BuildContext context, Future<String?> action) async {
    final message = await action;
    if (context.mounted) toast(context, message);
  }

  Future<void> copy(BuildContext context, String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) toast(context, tr('Copy ကူးပြီးပါပြီ', 'Copied'));
  }

  Widget menu(BuildContext context,
          {required VoidCallback onCopy,
          required VoidCallback onEdit,
          required VoidCallback onDelete}) =>
      PopupMenuButton<VoidCallback>(
        icon: Icon(Icons.more_vert, color: context.muted),
        onSelected: (action) => action(),
        itemBuilder: (_) => [
          PopupMenuItem(value: onCopy, child: const Text('Copy')),
          PopupMenuItem(value: onEdit, child: const Text('Edit')),
          PopupMenuItem(
              value: onDelete, child: Text(tr('ဖျက်မယ်', 'Delete'))),
        ],
      );

  Widget subHeader(BuildContext context, Sub sub) => UsageCard(
        store,
        sub,
        menu: menu(
          context,
          onCopy: () => copy(context, sub.url),
          onEdit: () async {
            final v = await askText(context, 'Subscription', [
              (tr('နာမည်', 'Name'), sub.name),
              ('Link', sub.url),
            ]);
            if (v != null && context.mounted) {
              await run(context, store.editSub(sub, v[0], v[1]));
            }
          },
          onDelete: () async {
            if (await confirm(
                context,
                tr('${sub.name} ကို ဖျက်မှာလား?', 'Delete ${sub.name}?'))) {
              await store.removeSub(sub);
            }
          },
        ),
      );

  @override
  Widget build(BuildContext context) {
    // A flat list so that hundreds of servers are built only when visible.
    final items = <Object>[
      for (final sub in store.subs) ...[
        sub,
        ...store.servers.where((s) => s.subId == sub.id),
      ],
      if (store.servers.any((s) => s.subId == null)) ...[
        'Keys',
        ...store.servers.where((s) => s.subId == null),
      ],
    ];
    final empty = store.servers.isEmpty && store.subs.isEmpty;

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      itemCount: items.length + 1,
      itemBuilder: (context, i) {
        if (i == 0) return top(context, empty);
        final item = items[i - 1];
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: switch (item) {
            Sub sub => subHeader(context, sub),
            Server server => row(context, server),
            _ => Text('$item',
                style: TextStyle(
                    color: context.muted, fontWeight: FontWeight.w700)),
          },
        );
      },
    );
  }

  Widget top(BuildContext context, bool empty) => Column(
        children: [
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: store.testing || store.servers.isEmpty
                      ? null
                      : () => run(context, store.pickFastest()),
                  icon: const Icon(Icons.bolt_rounded),
                  label: Text(tr('အမြန်ဆုံး ရွေးမယ်', 'Pick fastest')),
                  style:
                      FilledButton.styleFrom(minimumSize: const Size(0, 50)),
                ),
              ),
              const SizedBox(width: 10),
              OutlinedButton.icon(
                onPressed: store.testing || store.servers.isEmpty
                    ? null
                    : () => store.test(List.of(store.servers)),
                icon: store.testing
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.speed_rounded),
                label: const Text('Ping'),
                style:
                    OutlinedButton.styleFrom(minimumSize: const Size(0, 50)),
              ),
            ],
          ),
          if (empty)
            Padding(
              padding: const EdgeInsets.all(40),
              child: Text(
                  tr('Server မရှိသေးပါ\n+ ကိုနှိပ်ပြီး ထည့်ပါ',
                      'No servers yet\nTap + to add one'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: context.muted, height: 2)),
            ),
        ],
      );

  Widget row(BuildContext context, Server server) {
    final (flag, name) = splitFlag(server.name);
    final p = server.ping;
    return Glass(
      highlight: identical(server, store.current),
      padding: const EdgeInsets.fromLTRB(14, 12, 0, 12),
      onTap: () => run(context, store.select(server)),
      child: Row(
        children: [
          FlagBadge(flag),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w600)),
                Text(server.protocol,
                    style: TextStyle(color: context.muted, fontSize: 12)),
              ],
            ),
          ),
          if (p != null)
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: context.pingColor(p).withValues(alpha: 0.13),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(p > 0 ? '$p ms' : tr('မရ', 'fail'),
                  style:
                      TextStyle(color: context.pingColor(p), fontSize: 13)),
            ),
          menu(
            context,
            onCopy: () => copy(context, server.link),
            onEdit: () async {
              final v =
                  await askText(context, name, [('Key', server.link)]);
              if (v != null && context.mounted) {
                await run(context, store.editServer(server, v[0]));
              }
            },
            onDelete: () async {
              if (await confirm(context,
                  tr('$name ကို ဖျက်မှာလား?', 'Delete $name?'))) {
                await store.removeServer(server);
              }
            },
          ),
        ],
      ),
    );
  }
}
