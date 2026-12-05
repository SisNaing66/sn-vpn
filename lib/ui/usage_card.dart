import 'package:flutter/material.dart';

import '../i18n.dart';
import '../store.dart';
import 'theme.dart';

/// Subscription name, data use, expiry and a refresh button.
class UsageCard extends StatelessWidget {
  const UsageCard(this.store, this.sub, {super.key, this.menu});
  final AppStore store;
  final Sub sub;
  final Widget? menu;

  @override
  Widget build(BuildContext context) {
    final left = sub.expire > 0
        ? DateTime.fromMillisecondsSinceEpoch(sub.expire * 1000)
            .difference(DateTime.now())
        : null;
    final busy = store.refreshing.contains(sub.id);
    final updated = DateTime.fromMillisecondsSinceEpoch(sub.updated);
    String two(int n) => n.toString().padLeft(2, '0');

    return Glass(
      padding: const EdgeInsets.fromLTRB(16, 8, 6, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.account_circle_rounded, color: context.accent),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(sub.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w700)),
                    if (sub.updated > 0)
                      Text(
                          '${tr('update', 'updated')} ${updated.day}/${updated.month} ${two(updated.hour)}:${two(updated.minute)}',
                          style:
                              TextStyle(color: context.muted, fontSize: 11)),
                  ],
                ),
              ),
              IconButton(
                tooltip: tr('ပြန်စစ်ရန်', 'Refresh'),
                onPressed: busy
                    ? null
                    : () async {
                        final m = await store.refresh(sub);
                        if (context.mounted) toast(context, m);
                      },
                icon: busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : Icon(Icons.refresh_rounded, color: context.accent),
              ),
              if (menu != null) menu!,
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: Column(
              children: [
                const SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                          '${size(sub.used)} / ${sub.total > 0 ? size(sub.total) : '∞'}',
                          style:
                              const TextStyle(fontWeight: FontWeight.w600)),
                    ),
                    if (left != null)
                      Text(
                        left.isNegative
                            ? tr('သက်တမ်းကုန်ပါပြီ', 'Expired')
                            : tr('${left.inDays} ရက် ကျန်',
                                '${left.inDays} days left'),
                        style: TextStyle(
                            color:
                                left.inDays < 3 ? context.bad : context.muted,
                            height: 1.8),
                      ),
                  ],
                ),
                if (sub.total > 0) ...[
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      minHeight: 8,
                      value: (sub.used / sub.total).clamp(0.0, 1.0),
                      backgroundColor: context.soft,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
