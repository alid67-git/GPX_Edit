# GPX Editör

**Geliştiren: Ali Dinçer**

GPS izlerinizdeki anlamsız/hatalı noktaları (ör. bir uçağa binerken cihazın
kaydettiği alakasız konum sıçramaları, şişmiş toplam süre) temizlemenizi,
belirli noktalardan iz kesmenizi ve birden fazla GPX dosyasını birleştirmenizi
sağlayan bir Flutter uygulaması. Tek kod tabanından Android uygulaması olarak
derlenir; Flutter'ın doğası gereği iOS/masaüstü/web hedefleri de daha sonra
`flutter create --platforms <hedef> .` ile kolayca eklenebilir.

## Hemen dene

Her push'ta GitHub Actions otomatik olarak derler:

- **Android APK**: [Releases sayfasından "latest" derlemeyi indir](../../releases/latest)
  (`app-release.apk`), telefonuna kopyala ve kur (bilinmeyen kaynaklardan
  yükleme izni gerekebilir).
- **Web (iPhone dahil)**: `https://<kullanıcı-adı>.github.io/GPX_Edit/`
  adresinde canlı — Safari'de açıp "Ana Ekrana Ekle" ile bir uygulama
  simgesi gibi kullanabilirsin. (İlk kurulumda depo ayarlarından
  `Settings → Pages → Source: Deploy from a branch → gh-pages` seçilmesi
  gerekir; bkz. aşağıdaki "Canlı yayına alma" bölümü.)

## Özellikler

- **İçe aktarma**: Bir veya birden fazla `.gpx` dosyasını cihazdan seçip
  içeri aktarma (`file_picker`).
- **Otomatik anomali tespiti**: Ardışık noktalar arasındaki hız
  (haversine mesafe / zaman) hesaplanır; ayarlanabilir bir eşiğin (varsayılan
  150 km/s) üzerindeki sıçramalar "anomali" olarak işaretlenir ve harita ile
  hız grafiğinde kırmızı gösterilir. Tek dokunuşla tüm anomaliler kaldırılabilir.
- **Manuel kesme**: Aralık kaydırıcısı (RangeSlider) ile bir nokta aralığı
  seçip ya "Bu Aralığı Sil" ya da "Sadece Bu Aralığı Tut" ile izi
  düzenleyebilirsiniz.
- **Birleştirme**: Ana ekranda birden fazla izi seçip (uzun basarak) tek bir
  izde birleştirebilirsiniz; zaman damgasına göre sıralama isteğe bağlıdır.
- **Geri al**: Her düzenleme adımı geri alınabilir (iz bazlı undo geçmişi).
- **Dışa aktar / paylaş**: Düzenlenmiş iz, geçerli bir GPX 1.1 dosyası olarak
  paylaşım sayfası üzerinden dışa aktarılabilir.
- **Harita ↔ zaman çizelgesi senkronizasyonu**: Haritada bir noktaya
  dokunmak hız grafiğinde o anı işaretler; grafikte dokunup sürüklemek
  haritada o noktayı vurgular.
- **Sürüm ve güncelleme kontrolü**: Ana ekrandaki ⓘ simgesi sürüm numarası
  ve geliştirici bilgisini gösterir. Android'de (sideload/APK) uygulama
  açılışta GitHub Releases'teki en güncel sürümü kontrol eder; daha yeni
  bir sürüm varsa ekranın üstünde "Güncelle" bandı çıkar.
- **Kalıcı depolama**: İçe aktarılan/düzenlenen izler cihazda (SharedPreferences)
  saklanır; uygulamayı kapatıp açmak veya web sayfasını yenilemek izleri
  silmez.

## Mimari

```
lib/
  models/           GpxPoint, GpxTrack — saf veri sınıfları
  services/
    gpx_parser.dart     GPX XML -> List<GpxTrack>
    gpx_writer.dart     List<GpxTrack> -> GPX XML
    track_analyzer.dart hız/mesafe hesaplama, anomali tespiti, istatistikler
    track_editor.dart   kesme/aralık silme/birleştirme (saf fonksiyonlar)
  state/
    app_state.dart      Provider ile uygulama durumu + undo geçmişi
  screens/
    home_screen.dart        iz listesi, içe aktarma, birleştirme
    track_editor_screen.dart harita + hız grafiği + kesme araçları
  utils/              geo_utils (haversine), format_utils
```

`services/` altındaki tüm mantık saf Dart'tır (Flutter widget'larına bağımlı
değildir) ve `test/` altında birim testleriyle kapsanmıştır — bu sayede
Android SDK'sı olmadan bile `flutter test` ile doğrulanabilir.

**Kapsam notu:** Uygulama `<trk>`/`<trkseg>` (ve dosyada iz yoksa `<rte>`)
üzerinde çalışır; waypoint (`<wpt>`) düzenleme desteklenmez. Bir dosyadaki
birden fazla `<trkseg>`, içe aktarımda tek bir nokta listesine düzleştirilir.

## Geliştirme ortamını kurma

```bash
flutter pub get
flutter analyze
flutter test
```

Uygulamayı bağlı bir Android cihaz/emülatörde çalıştırmak için:

```bash
flutter run
```

## Android APK/AAB derleme

Bu depoda `android/` klasörü hazır durumda; sadece yerel makinenizde Android
SDK + Android Studio (veya sadece komut satırı araçları) kurulu olması
yeterli:

```bash
# Test APK (imzasız, doğrudan cihaza kurulabilir)
flutter build apk --release

# Google Play için App Bundle
flutter build appbundle --release
```

Üretilen dosya `build/app/outputs/flutter-apk/app-release.apk` altında olur.
Play Store'a yüklemeden önce `android/app/build.gradle.kts` içinde
`applicationId` değerini kendi paket adınızla güncelleyip bir imzalama
anahtarı (keystore) ile derlemeniz gerekir — bkz.
[Flutter: Android'de imzalama](https://docs.flutter.dev/deployment/android#signing-the-app).

> Not: Bu geliştirme oturumunun çalıştığı konteynerde Android SDK'sı kurulu
> değildi (kurumsal ağ politikası `dl.google.com`'u engelliyor), bu yüzden APK
> derlemesi bu oturumda yerel olarak doğrulanamadı. Bunun yerine tüm iş
> mantığı (`flutter analyze`, `flutter test`, `flutter build web`) buradan
> doğrulandı; gerçek APK derlemesi aşağıdaki GitHub Actions workflow'u
> tarafından (Android SDK'sı önceden kurulu GitHub runner'larında) yapılıyor.

## Canlı yayına alma (GitHub Actions)

`.github/workflows/build-and-release.yml`, `main` ve `claude/**` dallarına
her push'ta otomatik olarak çalışır ve:

1. `flutter analyze` + `flutter test` çalıştırır,
2. `flutter build apk --release` ile APK'yı derleyip **`latest` etiketli bir
   GitHub Release**'e ekler (indirme linki her zaman sabit kalır:
   `Releases → latest → app-release.apk`),
3. `flutter build web --release` ile web sürümünü derleyip `gh-pages`
   dalına yayınlar.

**Tek seferlik kurulum:** Web sürümünün bir adrese sahip olması için depo
ayarlarından bir kere Pages'i açman gerekiyor (GitHub API üzerinden bu ayarı
değiştirmek mümkün değil, elle yapılması gerekiyor):
`Settings → Pages → Build and deployment → Source: Deploy from a branch →
Branch: gh-pages / (root) → Save`. Bundan sonra her push'ta otomatik güncellenir.

## Android APK'nın güncelleme olarak kurulabilmesi (imzalama)

Android, bir APK'yı "güncelleme" olarak kabul etmek için imzalama
sertifikasının önceki kurulumla aynı olmasını şart koşar. `key.properties`
deposunda yoksa CI, geçici bir "debug" anahtarıyla imzalar — ve her taze
GitHub Actions runner'ı kendi rastgele debug anahtarını ürettiği için, bu
anahtarla imzalanan her derleme farklı bir sertifikaya sahip olur. Sonuç:
yeni bir APK indirip kurmaya çalıştığında Android bunu "farklı bir uygulama"
sanıp reddeder, önce eskisini kaldırman gerekir (ve bu da uygulamanın
verilerini siler).

Bunu kalıcı olarak çözmek için depoya **eklenmeyen**, sadece GitHub Actions
secret'ları olarak saklanan sabit bir imzalama anahtarı kullanılıyor. Tek
seferlik kurulum:

`Settings → Secrets and variables → Actions → New repository secret` ile şu
4 secret'ı ekle (değerleri ayrıca iletildi):

- `ANDROID_KEYSTORE_BASE64`
- `ANDROID_KEYSTORE_PASSWORD`
- `ANDROID_KEY_PASSWORD`
- `ANDROID_KEY_ALIAS`

Bu secret'lar eklendikten sonraki ilk derleme yine bir kereliğine
eski/farklı imzayla çakışacağı için elle kurulması gerekir, ama **ondan
sonraki her sürüm** aynı sertifikayla imzalanacağından telefonda "Güncelle"
diyerek üzerine kurulabilecek.

## Anomali tespiti nasıl çalışıyor?

Her ardışık nokta çifti için mesafe (haversine) ve zaman farkına göre hız
hesaplanır. Hız, ayarlanabilir eşiği (iz düzenleme ekranındaki kaydırıcı,
30–400 km/s) aşarsa o segment "anomali" sayılır — tipik olarak GPS'in kısa
süreliğine bir uçak/araç konumunu kaydetmesi ya da kayıt duraklatılıp çok
uzakta devam etmesi gibi durumları yakalar. "Anomalileri Otomatik Kaldır"
butonu bu noktaları izden çıkarır; mesafe ve süre istatistikleri anında
yeniden hesaplanır.
