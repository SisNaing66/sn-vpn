/// Public resolvers worth keeping readable in a shared log.
const _keep = {'1.1.1.1', '1.0.0.1', '8.8.8.8', '8.8.4.4', '127.0.0.1'};

final _uuid = RegExp(
    r'[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}');
final _link = RegExp(r'\b[a-z0-9+.-]+://[^\s"]*@[^\s"]+|https?://[^\s"]+');
final _ipv4 = RegExp(r'\b\d{1,3}(\.\d{1,3}){3}\b');
// Candidates only: a clock time such as 06:37:22 also has this shape.
final _ipv6 = RegExp(
    r'(?<![\w:])[0-9a-fA-F]{0,4}(:[0-9a-fA-F]{0,4}){2,7}(?![\w:])');
final _domain = RegExp(
    r'\b([a-zA-Z0-9_-]+\.)+(com|net|org|io|me|xyz|top|pro|sbs|site|online|shop|app|dev|info|cc|co|mm|sg|th|jp|us|uk|de|ru|cn|hk|tk|ml|ga|cf|club|live|store|space|fun|icu|vip|link|cloud|test)\b');

/// Hides keys, links and addresses before a log leaves the phone.
String redact(String text) => text
    .replaceAll(_link, '<link>')
    .replaceAll(_uuid, '<id>')
    .replaceAllMapped(_ipv6, (m) {
      final v = m[0]!;
      return v.contains('::') || ':'.allMatches(v).length >= 4 ? '<ipv6>' : v;
    })
    .replaceAllMapped(_ipv4, (m) => _keep.contains(m[0]) ? m[0]! : '<ip>')
    .replaceAll(_domain, '<domain>');
