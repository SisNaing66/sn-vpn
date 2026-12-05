import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

import '../i18n.dart';
import '../store.dart';
import '../update.dart';
import 'theme.dart';

Future<void> showUpdateDialog(
        BuildContext context, AppStore store, AppUpdate update) =>
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _UpdateDialog(store, update),
    );

class _UpdateDialog extends StatefulWidget {
  const _UpdateDialog(this.store, this.update);
  final AppStore store;
  final AppUpdate update;

  @override
  State<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<_UpdateDialog> {
  bool busy = false;
  double progress = 0;
  String? error;
  String? downloaded;

  Future<void> install() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (downloaded == null) {
        final dir = await getTemporaryDirectory();
        final file = await downloadApk(
          widget.update.apkUrl,
          '${dir.path}/SN-VPN-${widget.update.build}.apk',
          proxyPort: widget.store.proxyPort,
          onProgress: (p) {
            if (mounted && p - progress >= 0.01) setState(() => progress = p);
          },
        );
        downloaded = file.path;
      }
      if (!await Permission.requestInstallPackages.request().isGranted) {
        error = tr('Install လုပ်ခွင့် ဖွင့်ပေးပြီး ထပ်နှိပ်ပါ',
            'Allow installing apps, then tap again');
      } else {
        final result = await OpenFilex.open(downloaded!,
            type: 'application/vnd.android.package-archive');
        if (result.type != ResultType.done) error = result.message;
      }
    } catch (e) {
      error = '${tr('Download မရပါ', 'Download failed')}: $e';
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.update;
    return AlertDialog(
      title: Text('${tr('Version အသစ်', 'New version')} ${u.version}',
          style: const TextStyle(height: 1.6)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (u.notes.isNotEmpty)
              Text(u.notes, style: const TextStyle(height: 1.8)),
            if (busy) ...[
              const SizedBox(height: 16),
              LinearProgressIndicator(value: progress > 0 ? progress : null),
              const SizedBox(height: 6),
              Text('${(progress * 100).round()}%',
                  style: TextStyle(color: context.muted)),
            ],
            if (error != null) ...[
              const SizedBox(height: 12),
              Text(error!, style: TextStyle(color: context.bad, height: 1.7)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: busy ? null : () => Navigator.pop(context),
            child: Text(tr('နောက်မှ', 'Later'))),
        FilledButton(
            onPressed: busy ? null : install,
            child: Text(downloaded == null
                ? tr('Update လုပ်မယ်', 'Update')
                : 'Install')),
      ],
    );
  }
}
