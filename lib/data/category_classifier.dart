/// Ürün adından kategori tahmini. Saf Dart: hem uygulama hem `tools/scrape` kullanır.
///
/// Türkçe için iki şeyi çözmek zorunda:
///   1. Ekler        — "krem" aranırken ürün "Kremi"
///   2. Yumuşama     — "bardak" → "bardağı", "çorap" → "çorabı", "kitap" → "kitabı"
/// Bu yüzden düz `contains` yetmez; token gövdesi üzerinden eşleşme yapılır.
///
/// Skor = eşleşen en uzun anahtar kelime. Böylece "robot supurge" genel
/// "supurge"yi, "cerezlik" (mutfak) ise "cerez" (gıda) yenilgiye uğratır.
library;

const Map<String, List<String>> _keywords = {
  'teknoloji': [
    'su sebili', 'sebil', 'popcorn makinesi',
    'tv', 'google tv', 'inc', '4k', 'ultra hd', 'led tv', 'kumanda',
    'robot supurge', 'dikey supurge', 'sarjli supurge', 'supurge',
    'air fryer', 'airfryer', 'fritoz', 'hava fritozu',
    'telefon', 'tablet', 'laptop', 'notebook', 'bilgisayar', 'monitor',
    'kulaklik', 'bluetooth', 'hoparlor', 'soundbar', 'powerbank', 'power bank',
    'sarj', 'duvar sarji', 'sarj aleti', 'adaptor', 'kablo', 'usb', 'hdmi',
    'televizyon', 'smart tv', 'projeksiyon', 'ekran', 'uydu alicisi',
    'klavye', 'mouse', 'yazici', 'router', 'modem', 'repeater', 'bellek',
    'kamera', 'guvenlik kamerasi', 'drone', 'durbun',
    'akilli saat', 'akilli bileklik', 'oyun konsolu', 'gamepad', 'joystick',
    'mikser', 'blender', 'rondo', 'dograyici', 'mutfak robotu', 'mincer',
    'su isitici', 'kettle', 'kahve makinesi', 'espresso', 'semaver',
    'tost makinesi', 'waffle makinesi', 'izgara makinesi', 'pismirici',
    'utu', 'buharli utu', 'sac kurutma', 'fon makinesi', 'sac duzlestirici',
    'masaj aleti', 'epilasyon', 'tiras makinesi', 'sac kesme makinesi',
    'mikrodalga', 'buzdolabi', 'dondurucu', 'camasir makinesi',
    'bulasik makinesi', 'kurutma makinesi', 'ankastre', 'davlumbaz',
    'klima', 'vantilator', 'isitici', 'konvektor', 'nem alma', 'hava temizleyici',
    'radyo', 'pil', 'sarjli', 'baskul', 'tartisi', 'termometre', 'tansiyon',
    'dikis makinesi', 'lazer', 'gravur cihazi', '3d yazici', 'el feneri',
    'ampul', 'led ampul', 'priz', 'uzatma kablosu', 'akilli priz',
  ],
  'mutfak': [
    'sahan', 'sutluk',
    'kurulama bezi', 'kurulama', 'onluk', 'cirpici', 'sis', 'kova', 'maşa', 'kepce',
    'tencere', 'tava', 'granit tava', 'duduklu', 'wok', 'caydanlik', 'cezve',
    'french press', 'demlik', 'kahve degirmeni',
    'bardak', 'kupa', 'surahi', 'karaf', 'kavanoz', 'tabak', 'servis tabagi',
    'sunum tabagi', 'kase', 'cerezlik', 'lokumluk', 'sekerlik', 'sosluk',
    'catal', 'kasik', 'bicak', 'bicak seti', 'kesme tahtasi', 'kesme tablasi',
    'saklama kabi', 'saklama kutusu', 'sise', 'termos', 'matara',
    'beslenme cantasi', 'firin kabi', 'borcam', 'sufle kabi', 'kek kalibi',
    'tepsi', 'rende', 'suzgec', 'kevgir', 'olcu kabi', 'yagdanlik', 'tuzluk',
    'strec film', 'pisirme kagidi', 'aluminyum folyo', 'firin posedi',
    'porselen', 'bardak alti', 'peceteli', 'mutfak tartisi', 'ekmek sepeti',
    'kurdan', 'pipet', 'acici', 'kapakli kase', 'yemek takimi', 'cay seti',
  ],
  'ev_yasam': [
    'soba', 'pelet soba', 'odun sobasi', 'boru seti', 'baca', 'sauna', 'yatak', 'yayli yatak', 'kurutmalik',
    'mandal', 'askilik', 'cuval', 'kilifi',
    'nevresim', 'carsaf', 'yorgan', 'yastik', 'yatak ortusu', 'battaniye',
    'pike', 'uyku seti', 'alez', 'kirlent', 'koltuk ortusu',
    'havlu', 'bornoz', 'banyo paspasi', 'dus perdesi', 'banyo seti',
    'hali', 'kilim', 'paspas', 'perde', 'tul', 'masa ortusu', 'runner',
    'koltuk', 'calisma koltugu', 'sandalye', 'tabure', 'puf', 'sehpa',
    'gardirop', 'dolap', 'raf', 'kitaplik', 'komodin', 'portmanto',
    'ayna', 'cerceve', 'tablo', 'vazo', 'mum', 'mumluk', 'biblo', 'fener',
    'lamba', 'abajur', 'avize', 'aydinlatma', 'gece lambasi',
    'sepet', 'organizer', 'duzenleyici', 'aski', 'elbise askisi',
    'camasir kurutma', 'utu masasi', 'camasir sepeti', 'cop kovasi',
    'yapay cicek', 'saksi', 'taki kutusu',
    // yılbaşı / sezonluk dekor
    'yilbasi', 'led isik', 'isik zinciri', 'ledli', 'isikli', 'kar kuresi',
    'kar spreyi', 'kokina', 'agac susu', 'yilbasi agaci', 'cam susu',
    'dekoratif', 'suslemе', 'kurdeleli', 'seramik ev', 'muzik kutusu',
  ],
  'giyim': [
    'tshirt', 'bisiklet yaka', 'yaka', 'buyuk beden', 'sweat', 'triko',
    'tisort', 't shirt', 'gomlek', 'pantolon', 'kot', 'jean', 'esofman',
    'mont', 'kaban', 'ceket', 'yelek', 'hirka', 'kazak', 'sweatshirt',
    'kapsonlu', 'polar', 'pijama', 'gecelik', 'sabahlik', 'corap', 'patik',
    'termal', 'ic camasiri', 'sutyen', 'boxer', 'slip', 'kulot', 'atlet',
    'fanila', 'bustiyer',
    'ayakkabi', 'sneaker', 'bot', 'cizme', 'terlik', 'sandalet', 'panduf',
    'atki', 'bere', 'eldiven', 'sapka', 'kemer', 'kravat', 'papyon',
    'elbise', 'etek', 'bluz', 'tunik', 'tayt', 'sort', 'mayo', 'bikini',
    'canta', 'sirt cantasi', 'bavul', 'valiz', 'cuzdan', 'gozluk',
    'toka', 'sac bandi', 'bijuteri', 'kolye', 'kupe', 'yuzuk', 'bileklik',
    'takim kadin', 'takim erkek', 'bluz kadin',
  ],
  'kisisel_bakim': [
    'sac proteini', 'agda', 'protein bandi',
    'sampuan', 'sac kremi', 'sac bakim', 'sac maskesi', 'sac boyasi',
    'sac spreyi', 'dus jeli', 'sabun', 'sivi sabun', 'kolonya', 'deodorant',
    'roll on', 'parfum', 'edt', 'edp', 'bakim seti',
    'krem', 'bakim kremi', 'nemlendirici', 'yuz kremi', 'el kremi',
    'vucut losyonu', 'losyon', 'gunes kremi', 'serum', 'yuz maskesi',
    'temizleme jeli', 'misel su', 'tonik',
    'makyaj', 'ruj', 'maskara', 'eyeliner', 'allik', 'fondoten', 'pudra',
    'oje', 'tirnak', 'manikur', 'cimbiz',
    'tiras kopugu', 'tiras jeli', 'jilet', 'tiras bicagi',
    'dis macunu', 'dis fircasi', 'agiz bakim', 'gargara', 'dis ipi',
    'hijyenik ped', 'gunluk ped', 'tampon',
    'islak mendil', 'kagit mendil', 'pecete', 'tuvalet kagidi', 'havlu kagidi',
    'pamuk', 'kulak cubugu', 'wax', 'vucut spreyi', 'ayak bakim',
  ],
  'temizlik': [
    'wc', 'zemin temizleme', 'temizlik seti', 'firca', 'cop kovasi', 'blok',
    'deterjan', 'camasir suyu', 'yumusatici', 'yuzey temizleyici',
    'cam temizleyici', 'banyo temizleyici', 'klozet', 'lavabo acici',
    'kirec cozucu', 'leke cikarici', 'cop poseti', 'sunger', 'mikrofiber',
    'temizlik bezi', 'paspas basligi', 'oda spreyi', 'oda kokusu',
    'koku giderici', 'makine tableti', 'parlatici', 'makine temizleyici',
    'dezenfektan', 'camasir kapsulu', 'toz deterjan', 'arap sabunu',
    'bulasik deterjani', 'temizlik fircasi', 'cam silecegi',
  ],
  'bebek_cocuk': [
    'oyun', 'hotwheels', 'star wars', 'barbie', 'bez',
    'bebek bezi', 'bebek mamasi', 'biberon', 'emzik', 'mama sandalyesi',
    'puset', 'bebek arabasi', 'ana kucagi', 'oto koltugu', 'bebek bakim',
    'bebek sampuani', 'pisik kremi', 'bebek islak mendil', 'bebek',
    'oyuncak', 'lego', 'puzzle', 'yapboz', 'oyun hamuru', 'pelus',
    'kutu oyunu', 'scrabble', 'tombala', 'okey', 'satranc', 'dama',
    'araba seti', 'kumandali araba', 'figur', 'bebek oyuncak', 'bilgi carki',
    'buyume kupu', 'cocuk', 'kaydirak', 'salincak', 'oyun cadiri',
    'okul cantasi', 'boya kalemi',
    'kuru boya', 'pastel boya', 'sulu boya', 'metal araba', 'oyuncak araba',
    'hikaye kitabi', 'sandikli meyve', 'buhar cikartan',
  ],
  'kirtasiye_ofis': [
    'ajanda', 'planlayici', 'not seti', 'yapiskanli not', 'post it', 'sticker',
    'defter', 'kalem', 'kalemlik', 'kalemtras', 'silgi', 'cetvel', 'pergel',
    'fotokopi kagidi', 'koli bandi', 'bant kesici', 'yapistirici', 'zimba',
    'dosya', 'klasor', 'etiket', 'kirtasiye', 'kitap', 'kitaplari', 'maket bicagi',
  ],
  'bahce_hobi': [
    'yumak', 'mezura', 'citcit', 'cit cit', 'cirt bant', 'sis koruyucu', 'tweed',
    'bahce', 'cim bicme', 'hortum', 'sulama', 'tohum', 'gubre', 'budama',
    'toprak', 'bahce mobilyasi', 'sezlong', 'semsiye',
    'kamp', 'cadir', 'uyku tulumu', 'mangal', 'barbeku', 'piknik',
    'sogutucu canta', 'buz akusu',
    'dambil', 'agirlik', 'yoga', 'pilates', 'kosu bandi', 'bisiklet',
    'kaykay', 'scooter', 'paten', 'futbol topu', 'basketbol', 'voleybol',
    'olta', 'misina', 'balikci',
    'oto', 'arac', 'lastik', 'aku', 'cam suyu', 'antifriz', 'motor yagi',
    'oto kokusu', 'havuz', 'sisme', 'can yelegi',
    'matkap', 'tornavida', 'anahtar takimi', 'merdiven', 'boya rulosu',
    'el aleti', 'pense', 'metre', 'vida',
    // el işi / dikiş
    'dikis', 'dikis makasi', 'igne', 'toplu igne', 'makas', 'orgu', 'tig',
    'yun', 'el isi', 'ilik acma', 'dikis sokme', 'kesim bicagi', 'manken',
    'tuval', 'boyama seti', 'hobi',
  ],
  'petshop': [
    'kedi', 'kedi mamasi', 'kedi kumu', 'kopek', 'kopek mamasi', 'tasma',
    'kus yemi', 'akvaryum', 'balik yemi', 'kemirgen', 'mama kabi',
    'tirmalama', 'pet shop',
  ],
  'gida': [
    'noodle', 'kakao', 'karbonat', 'manti', 'latte', 'bali', 'grissini', 'protein', 'kreatin', 'bcaa', 'glutamine', 'multivitamin', 'omega', 'magnezyum', 'electrolyte', 'pre workout', 'arginine', 'citrulline', 'takviye', 'vitamin', 'kolajen', 'carnitine', 'bromelain', 'flava',
    'icecek', 'nektar', 'meyveli', 'pulbiber', 'somon', 'napoliten', 'sandvic', 'pilic', 'ranch', 'unu', 'bugday unu', 'meyve topu', 'crispy', 'tenders', 'fume',
    'yag', 'aycicek yagi', 'zeytinyagi', 'tereyagi', 'margarin',
    'peynir', 'kasar', 'labne', 'beyaz peynir', 'eritme peyniri',
    'sut', 'yogurt', 'ayran', 'kefir', 'krema', 'kaymak',
    'ekmek', 'lavas', 'bazlama', 'pide', 'borek', 'makarna', 'sehriye',
    'pirinc', 'bulgur', 'un', 'nohut', 'mercimek', 'fasulye', 'bakliyat',
    'bezelye', 'misir', 'dondurulmus',
    'cay', 'kahve', 'turk kahvesi', 'granul kahve',
    'seker', 'bal', 'recel', 'pekmez', 'tahin', 'helva', 'pismaniye', 'lokum',
    'et', 'kiyma', 'kofte', 'cig kofte', 'tavuk', 'hindi', 'sucuk', 'salam',
    'sosis', 'pastirma', 'kavurma', 'hamburger', 'nugget', 'sarma',
    'konserve', 'salca', 'tursu', 'zeytin', 'sirke', 'mayonez', 'ketcap',
    'hardal', 'sos', 'nar eksisi', 'chipotle', 'baharat', 'karabiber',
    'biskuvi', 'cikolata', 'gofret', 'kek', 'kraker', 'cips', 'ciklet',
    'sekerleme', 'kurabiye', 'ekler', 'tatli', 'puding', 'muhallebi',
    'granola', 'gevrek', 'misir gevregi', 'tahil gevregi', 'bar',
    'dondurma', 'gazoz', 'kola', 'meyve suyu', 'maden suyu', 'soda',
    'ice tea', 'enerji icecegi', 'limonata', 'serbet',
    'kuruyemis', 'findik', 'ceviz', 'badem', 'fistik', 'leblebi', 'cekirdek',
    'kuru kayisi', 'kuru uzum', 'kuru meyve', 'cerez',
    'yumurta', 'domates', 'patates', 'sogan', 'elma', 'muz', 'portakal',
    'limon', 'mantar', 'salatalik', 'biber', 'patlican', 'kabak', 'havuc',
    'corba', 'bulyon', 'maya', 'kabartma tozu', 'nisasta', 'irmik',
  ],
};

const Map<String, String> _trChars = {
  'ç': 'c', 'Ç': 'c', 'ğ': 'g', 'Ğ': 'g', 'ı': 'i', 'I': 'i', 'İ': 'i',
  'ö': 'o', 'Ö': 'o', 'ş': 's', 'Ş': 's', 'ü': 'u', 'Ü': 'u',
  'â': 'a', 'î': 'i', 'û': 'u', 'é': 'e', '’': ' ', "'": ' ',
};

/// Türkçe karakterleri ASCII'ye indirip küçük harfe çevirir.
/// `İ`/`ı` Dart'ın `toLowerCase()`inde bozulduğu için elle eşlenir.
String normalizeTr(String input) {
  final sb = StringBuffer();
  for (final ch in input.split('')) {
    sb.write(_trChars[ch] ?? ch.toLowerCase());
  }
  return sb.toString().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
}

/// Tek kelimelik eşleşme: ek ve yumuşama toleranslı.
///   krem   ⊂ kremi          (ek)
///   bardak ⊂ bardagi        (k→ğ)
///   corap  ⊂ corabi         (p→b)
bool _tokenHit(String token, String needle) {
  if (token == needle) return true;
  if (needle.length >= 4 && token.startsWith(needle)) return true;
  // Son sessizin yumuşamasını tolere et: gövdeyi bir harf kısalt.
  if (needle.length >= 5 && token.startsWith(needle.substring(0, needle.length - 1))) {
    return true;
  }
  return false;
}

bool _matches(String hay, List<String> tokens, String needle) {
  if (needle.contains(' ')) {
    final parts = needle.split(' ');
    // Çok kelimeli kalıp: kelimeler sırayla ve ek toleranslı eşleşmeli.
    var i = 0;
    for (final t in tokens) {
      if (_tokenHit(t, parts[i])) {
        i++;
        if (i == parts.length) return true;
      } else if (i > 0 && !_tokenHit(t, parts[i - 1])) {
        i = _tokenHit(t, parts[0]) ? 1 : 0;
      }
    }
    return false;
  }
  if (needle.length <= 3) return tokens.contains(needle);
  return tokens.any((t) => _tokenHit(t, needle));
}

/// Ürün adı için kategori id'si döndürür. Eşleşme yoksa `'diger'`.
///
/// Marka bilerek kullanılmaz: "Mutfağım" (donuk sebze markası) gibi isimler
/// ürünü yanlış kategoriye çekiyor.
String classifyCategory(String name, [String? brand]) {
  final hay = normalizeTr(name);
  final tokens = hay.split(' ').where((t) => t.isNotEmpty).toList();
  if (tokens.isEmpty) return 'diger';

  var bestId = 'diger';
  var bestScore = 0;

  for (final entry in _keywords.entries) {
    var score = 0;
    for (final kw in entry.value) {
      final needle = normalizeTr(kw);
      if (needle.isEmpty) continue;
      if (_matches(hay, tokens, needle) && needle.length > score) {
        score = needle.length;
      }
    }
    if (score > bestScore) {
      bestScore = score;
      bestId = entry.key;
    }
  }
  return bestId;
}
