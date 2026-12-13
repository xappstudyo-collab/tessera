import 'package:flutter_test/flutter_test.dart';

import '../tools/scrape/bim.dart';

/// BİM'in gerçek HTML yapısından kısaltılmış örnekler.
/// İlk ürün görünür grupta (`src`), ikincisi gizli lazy grupta (`xsrc`).
const _html = '''
<div class="product col-xl-3 col-sm-6 col-12">
  <div class="inner"><div class="row">
    <div class="imageArea">
      <a href="/aktuel-urunler/gorunur-urun/aktuel.aspx">
        <div class="image"><img src="https://cdn1.bim.com.tr/a.jpg" class="img-fluid" /></div>
      </a>
    </div>
    <div class="descArea">
      <h2 class="subTitle">MARKA A</h2>
      <h2 class="title">GÖRÜNÜR ÜRÜN</h2>
      <div class="priceArea"><div class="row"><div class="buttonArea">
        <a class="gButton triangle" href="#">
          <div class="text quantify">1.299,</div>
          <div class="kusurArea"><span class="number">50</span></div>
        </a></div>
        <div class="shareArea"><a data-id="11111"></a></div>
      </div></div>
    </div>
  </div></div>
</div><div class="product col-xl-3 col-sm-6 col-12 LoadGroup3" style="display:none">
  <div class="inner"><div class="row">
    <div class="imageArea">
      <a href="/aktuel-urunler/gizli-urun/aktuel.aspx">
        <div class="image"><img xsrc="https://cdn1.bim.com.tr/b.jpg" class="img-fluid" /></div>
      </a>
    </div>
    <div class="descArea">
      <h2 class="subTitle">MARKA B</h2>
      <h2 class="title">BİSİKLET YAKA TSHİRT</h2>
      <div class="priceArea"><div class="row"><div class="buttonArea">
        <a class="gButton triangle" href="#">
          <div class="text quantify">349,</div>
          <div class="kusurArea"><span class="number">00</span></div>
        </a></div>
        <div class="shareArea"><a data-id="22222"></a></div>
      </div></div>
    </div>
  </div></div>
</div>
''';

void main() {
  final catalog = Catalog('1726', '11 Aralık Cuma',
      DateTime(2026, 12, 11), DateTime(2026, 12, 17));
  final items = parseProducts(_html, catalog);

  test('iki ürün de ayrıştırılır', () {
    expect(items.length, 2);
  });

  test('görünür gruptaki src okunur', () {
    expect(items[0]['imageUrl'], 'https://cdn1.bim.com.tr/a.jpg');
    expect(items[0]['name'], 'GÖRÜNÜR ÜRÜN');
    expect(items[0]['brand'], 'MARKA A');
  });

  test('gizli lazy gruptaki xsrc de okunur', () {
    // Regresyon: yalnızca `src` arandığında ürünlerin çoğu görselsiz kalıyordu.
    expect(items[1]['imageUrl'], 'https://cdn1.bim.com.tr/b.jpg');
  });

  test('binlik ayraçlı ve kuruşlu fiyat doğru çözülür', () {
    expect(items[0]['price'], 1299.50);
    expect(items[1]['price'], 349.00);
  });

  test('"bisiklet yaka" bisiklet sporuna değil giyime gider', () {
    expect(items[1]['category'], 'giyim');
  });

  test('geçerlilik tarihleri kataloğdan taşınır', () {
    expect(items[0]['validUntil'], DateTime(2026, 12, 17).toIso8601String());
  });
}
