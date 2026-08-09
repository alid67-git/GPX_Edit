# GPX Editör

GPS izlerinizdeki anlamsız/hatalı noktaları (ör. bir uçağa binerken cihazın
kaydettiği alakasız konum sıçramaları, şişmiş toplam süre) temizlemenizi,
belirli noktalardan iz kesmenizi ve birden fazla GPX dosyasını birleştirmenizi
sağlayan bir Flutter uygulaması. Tek kod tabanından Android uygulaması olarak
derlenir; Flutter'ın doğası gereği iOS/masaüstü/web hedefleri de daha sonra
`flutter create --platforms <hedef> .` ile kolayca eklenebilir.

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
> değildi, bu yüzden APK derlemesi burada doğrulanamadı. Bunun yerine tüm iş
> mantığı (`flutter analyze`, `flutter test`) buradan doğrulandı; APK
> derlemesini Android SDK'sı kurulu bir makinede/CI'da çalıştırmanız yeterli.

## Anomali tespiti nasıl çalışıyor?

Her ardışık nokta çifti için mesafe (haversine) ve zaman farkına göre hız
hesaplanır. Hız, ayarlanabilir eşiği (iz düzenleme ekranındaki kaydırıcı,
30–400 km/s) aşarsa o segment "anomali" sayılır — tipik olarak GPS'in kısa
süreliğine bir uçak/araç konumunu kaydetmesi ya da kayıt duraklatılıp çok
uzakta devam etmesi gibi durumları yakalar. "Anomalileri Otomatik Kaldır"
butonu bu noktaları izden çıkarır; mesafe ve süre istatistikleri anında
yeniden hesaplanır.
