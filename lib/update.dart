import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

/// Keep in step with `version:` in pubspec.yaml (a test checks this).
const appVersion = '1.7.0';
const appBuild = 13;

const _release =
    'https://github.com/SisNaing66/sn-vpn/releases/download/latest';

class AppUpdate {
  AppUpdate(this.version, this.build, this.notes);
  final String version;
  final int build;
  final String notes;

  String get apkUrl {
    final abi = Abi.current() == Abi.androidArm64 ? 'arm64' : 'armv7';
    return '$_release/SN-VPN-$abi.apk';
  }
}

/// The update described by version.json, or null when this build is current.
AppUpdate? parseUpdate(String body, {int current = appBuild}) {
  final map = jsonDecode(body) as Map<String, dynamic>;
  final build = map['build'] as int;
  if (build <= current) return null;
  return AppUpdate('${map['version']}', build, '${map['notes'] ?? ''}');
}

/// Runs [action] directly, then through the VPN's local proxy if that fails.
Future<T> _fetch<T>(String url, int? proxyPort,
    Future<T> Function(HttpClientResponse) action) async {
  Object? error;
  for (final port in [null, if (proxyPort != null) proxyPort]) {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    if (port != null) client.findProxy = (_) => 'PROXY 127.0.0.1:$port';
    try {
      final request = await client
          .getUrl(Uri.parse(url))
          .timeout(const Duration(seconds: 15));
      final response =
          await request.close().timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) {
        throw HttpException('HTTP ${response.statusCode}');
      }
      return await action(response);
    } catch (e) {
      error = e;
    } finally {
      client.close(force: true);
    }
  }
  throw error!;
}

Future<AppUpdate?> fetchUpdate({int? proxyPort}) => _fetch(
    '$_release/version.json',
    proxyPort,
    (r) async => parseUpdate(await r
        .transform(utf8.decoder)
        .join()
        .timeout(const Duration(seconds: 20))));

/// Saves the APK to [path], reporting progress from 0 to 1.
Future<File> downloadApk(String url, String path,
        {int? proxyPort, void Function(double)? onProgress}) =>
    _fetch(url, proxyPort, (response) async {
      final file = File(path);
      final sink = file.openWrite();
      var received = 0;
      try {
        await for (final chunk
            in response.timeout(const Duration(seconds: 30))) {
          sink.add(chunk);
          received += chunk.length;
          if (response.contentLength > 0) {
            onProgress?.call(received / response.contentLength);
          }
        }
      } finally {
        await sink.close();
      }
      if (response.contentLength > 0 && received != response.contentLength) {
        throw const HttpException('download incomplete');
      }
      return file;
    });
