import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Chrome'u DevTools protokolü üzerinden süren asgari sürücü.
///
/// Neden Playwright değil: bu makinede Node yok, dolayısıyla Playwright'la
/// yazılan bir fetcher yerelde hiç çalıştırılamaz — yalnızca CI'da, yani kör
/// kod olurdu. Dart `dart:io` ile WebSocket açabildiği için CDP'yi doğrudan
/// konuşmak hem bağımlılık eklemiyor hem de aynı araç zincirinde kalıyor.
///
/// Yalnızca taşıyıcı: sayfayı açar, HTML'i verir. Ayrıştırma Dart tarafında,
/// saf fonksiyonlarda yapılır ve tarayıcısız test edilir.
class HeadlessChrome {
  HeadlessChrome._(this._process, this._socket) {
    _socket.listen(_onMessage, onDone: () => _closed = true);
  }

  final Process _process;
  final WebSocket _socket;
  final Map<int, Completer<Map<String, dynamic>>> _pending = {};
  final StreamController<Map<String, dynamic>> _events =
      StreamController.broadcast();
  int _nextId = 0;
  bool _closed = false;
  String? _sessionId;
  Directory? _profile;

  static const _userAgent =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36';

  /// Kurulu Chrome'u bulur. CI'da `CHROME_PATH` ile geçilebilir.
  static String? findChrome() {
    final fromEnv = Platform.environment['CHROME_PATH'];
    if (fromEnv != null && File(fromEnv).existsSync()) return fromEnv;
    const candidates = [
      r'C:\Program Files\Google\Chrome\Application\chrome.exe',
      r'C:\Program Files (x86)\Google\Chrome\Application\chrome.exe',
      '/usr/bin/google-chrome',
      '/usr/bin/chromium-browser',
      '/usr/bin/chromium',
      '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
    ];
    for (final c in candidates) {
      if (File(c).existsSync()) return c;
    }
    return null;
  }

  static Future<HeadlessChrome> launch() async {
    final exe = findChrome();
    if (exe == null) {
      throw StateError(
          'Chrome bulunamadı. CHROME_PATH ortam değişkenini ayarlayın.');
    }
    final profile =
        Directory.systemTemp.createTempSync('indirimli_chrome_profile_');
    final process = await Process.start(exe, [
      '--headless=new',
      '--remote-debugging-port=0',
      '--user-data-dir=${profile.path}',
      '--no-first-run',
      '--no-default-browser-check',
      '--disable-gpu',
      '--disable-dev-shm-usage',
      '--no-sandbox',
      '--window-size=1400,2400',
      '--lang=tr-TR',
      'about:blank',
    ]);

    // Chrome, WS adresini stderr'e yazar.
    final wsUrl = Completer<String>();
    final re = RegExp(r'ws://[^\s]+');
    process.stderr.transform(utf8.decoder).transform(const LineSplitter()).listen((line) {
      if (!wsUrl.isCompleted && line.contains('DevTools listening')) {
        final m = re.firstMatch(line);
        if (m != null) wsUrl.complete(m.group(0)!);
      }
    });
    process.stdout.drain<void>();

    final url = await wsUrl.future.timeout(const Duration(seconds: 40),
        onTimeout: () {
      process.kill();
      throw StateError('Chrome DevTools adresi alınamadı');
    });

    final socket = await WebSocket.connect(url);
    final chrome = HeadlessChrome._(process, socket).._profile = profile;
    await chrome._openPage();
    return chrome;
  }

  void _onMessage(dynamic raw) {
    final msg = jsonDecode(raw as String) as Map<String, dynamic>;
    final id = msg['id'];
    if (id is int) {
      _pending.remove(id)?.complete(msg);
    } else {
      _events.add(msg);
    }
  }

  Future<Map<String, dynamic>> _send(String method,
      [Map<String, dynamic>? params, bool session = true]) async {
    if (_closed) throw StateError('Tarayıcı kapandı');
    final id = ++_nextId;
    final completer = Completer<Map<String, dynamic>>();
    _pending[id] = completer;
    _socket.add(jsonEncode({
      'id': id,
      'method': method,
      'params': ?params,
      if (session) 'sessionId': ?_sessionId,
    }));
    final reply = await completer.future.timeout(const Duration(seconds: 60));
    final error = reply['error'];
    if (error != null) throw StateError('$method hatası: $error');
    return (reply['result'] as Map<String, dynamic>?) ?? const {};
  }

  Future<void> _openPage() async {
    final target =
        await _send('Target.createTarget', {'url': 'about:blank'}, false);
    final attached = await _send('Target.attachToTarget',
        {'targetId': target['targetId'], 'flatten': true}, false);
    _sessionId = attached['sessionId'] as String;
    await _send('Page.enable');
    await _send('Runtime.enable');
    await _send('Emulation.setUserAgentOverride', {
      'userAgent': _userAgent,
      'acceptLanguage': 'tr-TR,tr;q=0.9',
      'platform': 'Win32',
    });
  }

  /// Sayfayı açar ve [waitFor] seçicisi görünene kadar bekler.
  ///
  /// Cloudflare challenge'ı arka planda kendi kendine çözüldüğü için sabit bir
  /// süre beklemek yerine beklenen içeriğin belirmesi yoklanır: challenge hızlı
  /// geçerse boşuna beklenmez, yavaş geçerse erken pes edilmez.
  Future<String> open(
    String url, {
    String? waitFor,
    Duration timeout = const Duration(seconds: 45),
    Duration settle = const Duration(milliseconds: 1200),
  }) async {
    // Önce boş sayfaya geç: `Page.navigate` hemen dönüyor ama eski sayfanın
    // DOM'u yenisi yüklenene kadar yerinde kalıyor; doğrudan beklemeye
    // geçilirse `waitFor` seçicisi eski sayfada bulunabilir.
    await _send('Page.navigate', {'url': 'about:blank'});
    await _until(
      () async => await evaluate('document.body ? document.body.children.length : 0') == 0,
      const Duration(seconds: 10),
    );

    await _send('Page.navigate', {'url': url});
    final deadline = DateTime.now().add(timeout);
    if (waitFor != null) {
      await _until(
        () async =>
            await evaluate(
                'document.querySelector(${jsonEncode(waitFor)}) !== null') ==
            true,
        deadline.difference(DateTime.now()),
      );
    } else {
      await Future<void>.delayed(const Duration(seconds: 3));
    }
    await Future<void>.delayed(settle);
    return content();
  }

  /// [check] doğru dönene ya da süre dolana kadar yoklar.
  Future<void> _until(Future<bool> Function() check, Duration limit) async {
    final deadline = DateTime.now().add(limit);
    while (DateTime.now().isBefore(deadline)) {
      try {
        if (await check()) return;
      } catch (_) {
        // Gezinme sırasında bağlam yenilenebiliyor; yoklamaya devam.
      }
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
  }

  Future<Object?> evaluate(String expression) async {
    final result = await _send('Runtime.evaluate', {
      'expression': expression,
      'returnByValue': true,
      'awaitPromise': true,
    });
    final value = result['result'] as Map<String, dynamic>?;
    return value?['value'];
  }

  Future<String> content() async {
    final html = await evaluate('document.documentElement.outerHTML');
    return html is String ? html : '';
  }

  Future<void> close() async {
    _closed = true;
    try {
      await _socket.close();
    } catch (_) {}
    _process.kill();
    try {
      _profile?.deleteSync(recursive: true);
    } catch (_) {}
  }
}

/// Cloudflare'in "erişim reddedildi" sayfasını tanır.
///
/// Bu sayfa geldiğinde site otomatik erişimi istemediğini söylüyor demektir.
/// Doğru davranış ısrar etmek değil, o kaynak için durmaktır — hem siteye
/// saygılı hem de IP'nin büsbütün engellenmesini önler.
bool isBlockedPage(String html) {
  if (html.length > 50000) return false;
  return html.contains('Attention Required') ||
      html.contains('Just a moment') ||
      html.contains('cf-error-details') ||
      html.contains('Access denied');
}
