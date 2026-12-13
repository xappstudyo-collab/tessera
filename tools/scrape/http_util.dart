/// Scraper'ların ortak HTTP yardımcısı.
library;

import 'dart:convert';
import 'dart:io';

const userAgent =
    'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 (KHTML, like Gecko) '
    'Chrome/120.0.0.0 Mobile Safari/537.36';

/// Marketlerin sunucularını yormamak için istekler arası bekleme.
const politeDelay = Duration(milliseconds: 350);

Future<String> httpGet(
  HttpClient client,
  String url, {
  Map<String, String> headers = const {},
}) async {
  final req = await client.getUrl(Uri.parse(url));
  req.headers.set('user-agent', userAgent);
  req.headers.set('accept-language', 'tr-TR,tr;q=0.9');
  headers.forEach(req.headers.set);
  req.followRedirects = true;
  final res = await req.close();
  final body = await res.transform(utf8.decoder).join();
  if (res.statusCode != 200) {
    throw HttpException('HTTP ${res.statusCode} — $url');
  }
  return body;
}

HttpClient newClient() =>
    HttpClient()..connectionTimeout = const Duration(seconds: 25);
