/// build/web klasörünü yerelde servis eden küçük statik sunucu.
/// Sadece geliştirme/önizleme için.
///   dart run tools/serve_web.dart [port]
library;

import 'dart:io';

const _types = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'application/javascript; charset=utf-8',
  '.mjs': 'application/javascript; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.svg': 'image/svg+xml',
  '.ico': 'image/x-icon',
  '.wasm': 'application/wasm',
  '.otf': 'font/otf',
  '.ttf': 'font/ttf',
};

Future<void> main(List<String> args) async {
  final port = args.isEmpty ? 8080 : int.parse(args[0]);
  final root = Directory('build/web').absolute;
  if (!root.existsSync()) {
    stderr.writeln('build/web yok — önce: flutter build web --release');
    exit(1);
  }

  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
  stdout.writeln('Serving ${root.path} → http://127.0.0.1:$port');

  await for (final req in server) {
    var path = Uri.decodeComponent(req.uri.path);
    if (path.endsWith('/')) path += 'index.html';
    var file = File('${root.path}$path');
    if (!file.existsSync()) file = File('${root.path}/index.html'); // SPA fallback

    final ext = file.path.contains('.')
        ? file.path.substring(file.path.lastIndexOf('.'))
        : '';
    req.response.headers.contentType = null;
    req.response.headers.set(
        'content-type', _types[ext] ?? 'application/octet-stream');
    req.response.headers.set('cache-control', 'no-store');
    await req.response.addStream(file.openRead());
    await req.response.close();
  }
}
