import 'dart:async';
import 'dart:io';

/// Public addresses used to tell whether there is any internet at all.
const probes = [('1.1.1.1', 443), ('8.8.8.8', 443), ('8.8.8.8', 53)];

/// The address the Android plugin gives its VPN interface.
const tunAddress = '26.26.26.1';

/// Whether our VPN interface exists. Null when interfaces can't be listed.
Future<bool?> hasTunnel() async {
  try {
    final list =
        await NetworkInterface.list(type: InternetAddressType.IPv4);
    return list.any((i) => i.addresses.any((a) => a.address == tunAddress));
  } catch (_) {
    return null;
  }
}

/// True as soon as any of [targets] accepts a TCP connection.
Future<bool> canReach(List<(String, int)> targets,
    {Duration timeout = const Duration(seconds: 4)}) {
  if (targets.isEmpty) return Future.value(false);
  final done = Completer<bool>();
  var left = targets.length;
  for (final (host, port) in targets) {
    Socket.connect(host, port, timeout: timeout).then((socket) {
      socket.destroy();
      if (!done.isCompleted) done.complete(true);
    }, onError: (Object _) {
      if (--left == 0 && !done.isCompleted) done.complete(false);
    });
  }
  return done.future
      .timeout(timeout + const Duration(seconds: 1), onTimeout: () => false);
}
