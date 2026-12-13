import 'package:flutter_test/flutter_test.dart';

import '../tools/scrape/a101.dart';
import '../tools/scrape/carrefour.dart';
import '../tools/scrape/normalize.dart';

void main() {
  group('A101', () {
    // Gerçek işaretlemeden kısaltıldı. İki tuzak bilerek korundu:
    //  1. Her ürünün İKİ bağlantısı var (metin + görsel) — tekilleştirilmeli.
    //  2. Kartta önce kampanya ROZETİ geliyor (Image/get), ürün fotoğrafı
    //     sonra (livephotos). Ayırt edilmezse kartlara rozet düşer.
    const html = '''
<div class="f-_eGW_root">
  <a class="f-_eGW_redirect" title="Familia Kağıt Havlu 16&#39;lı" href="/market/familia-kagit-havlu-16-li_p-23001272">Familia</a>
  <img alt="rozet" src="https://cdn2.a101.com.tr/x/CALL/Image/get/ROZET_128x128.png">
  <a class="f-_eGW_imageSlide" title="Familia Kağıt Havlu 16&#39;lı" href="/market/familia-kagit-havlu-16-li_p-23001272">
    <img title="Familia" src="https://cdn2.a101.com.tr/x/CALL/Image/getcl/livephotos/8/23001272DEFAULT/23001272.jpg">
  </a>
  <div class="f-_eGW_priceRow"><span class="f-_eGW_priceValue">₺229,00</span></div>
</div>
<div class="f-_eGW_root">
  <a class="f-_eGW_redirect" title="Philips Kulaklık" href="/elektronik/philips-kulaklik_p-23009999">Philips</a>
  <img title="Philips" src="https://cdn2.a101.com.tr/x/CALL/Image/getcl/livephotos/9/23009999DEFAULT/23009999.jpg">
  <div class="f-_eGW_priceRow"><span class="f-_eGW_priceValue">₺1.299,50</span></div>
</div>
<div class="f-_eGW_root">
  <a class="f-_eGW_redirect" title="Fiyatsız Ürün" href="/market/fiyatsiz_p-23000001">Yok</a>
</div>
''';

    final items = parseA101(html, 'diger');

    test('her ürün bir kez çıkar', () {
      // İki bağlantıya rağmen tek kayıt.
      expect(items.length, 2);
    });

    test('kampanya rozeti değil ürün fotoğrafı alınır', () {
      expect(items[0]['imageUrl'], contains('livephotos'));
      expect(items[0]['imageUrl'], isNot(contains('ROZET')));
    });

    test('kart sınırı aşılmaz, komşunun görseli sızmaz', () {
      expect(items[1]['imageUrl'], contains('23009999'));
    });

    test('kesme işareti çözülür', () {
      expect(items[0]['name'], "Familia Kağıt Havlu 16'lı");
    });

    test('binlik ayraçlı fiyat okunur', () {
      expect(items[0]['price'], 229.0);
      expect(items[1]['price'], 1299.50);
    });

    test('fiyatsız kart vitrine çıkmaz', () {
      expect(items.every((e) => e['id'] != 'a101_23000001'), isTrue);
    });

    test('URL slug kategoriyi belirler', () {
      expect(items[1]['category'], 'teknoloji');
    });

    test('kaynak bağlantısı tam URL olur', () {
      expect(items[1]['sourceUrl'],
          'https://www.a101.com.tr/elektronik/philips-kulaklik_p-23009999');
    });
  });

  group('CarrefourSA', () {
    const html = '''
<div class="dataLayerItemData 30383788 hidden" data-item_id="30383788"
  data-item_name="Altus AL 403 Bulaşık Makinesi" data-price="16999.00"
  data-item_brand="ALTUS" data-item_category="Elektronik"
  data-item_category2="Beyaz Eşya" data-item_category3="Bulaşık Makinesi"
  data-first_price="18999.00" data-in_stock="true"
  data-imageurl="https://images.csfour.com/mnresize/96/96/productimage/1/a.jpg"></div>
<div class="dataLayerItemData 2 hidden" data-item_id="2"
  data-item_name="Kulak Çubuğu 200&#39;lü" data-price="69.95"
  data-item_brand="BRN-1392" data-item_category="Temel Gıda"
  data-item_category2="Bakliyat" data-item_category3="Kulak Çubuğu"
  data-first_price="69.95" data-in_stock="true"
  data-imageurl="https://images.csfour.com/mnresize/96/96/productimage/2/b.jpg"></div>
<div class="dataLayerItemData 3 hidden" data-item_id="3"
  data-item_name="Tükenmiş Ürün" data-price="10.00" data-in_stock="false"></div>
''';

    final items = parseCarrefour(html, 'teknoloji');

    test('stokta olmayan ürün atlanır', () {
      expect(items.length, 2);
    });

    test('indirim yalnızca gerçekse yazılır', () {
      expect(items[0]['oldPrice'], 18999.00);
      // Liste fiyatı = satış fiyatı → indirim yok.
      expect(items[1].containsKey('oldPrice'), isFalse);
    });

    test('görsel büyük boya yükseltilir', () {
      expect(items[0]['imageUrl'], contains('/mnresize/600/600/'));
    });

    test('iç marka kodu marka sanılmaz', () {
      expect(items[0]['brand'], 'ALTUS');
      expect(items[1].containsKey('brand'), isFalse);
    });

    test('en dar kategori kazanır', () {
      // "Kulak Çubuğu" yaprağı, "Temel Gıda" üst kategorisini yener.
      expect(items[1]['category'], 'kisisel_bakim');
      expect(items[0]['category'], 'teknoloji');
    });
  });

  group('Fiyat ve kaçış yardımcıları', () {
    test('Türkçe fiyat biçimi', () {
      expect(parseTrPrice('₺1.234,56'), 1234.56);
      expect(parseTrPrice('69,95'), 69.95);
      expect(parseTrPrice('16999.00'), 16999.00);
      expect(parseTrPrice('yok'), isNull);
    });

    test('HTML varlıkları', () {
      expect(unescapeHtml('16&#39;lı &amp; daha'), "16'lı & daha");
      expect(unescapeHtml('&quot;test&quot;'), '"test"');
    });
  });
}
