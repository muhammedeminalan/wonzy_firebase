# wonzy_firebase

[English](README.md) | **Türkçe**

Firebase SDK'larını saran açık kaynak bir Flutter paketi: exception yerine tipli sonuçlar, soft
delete, sayfalama, çevrimdışı olmayı hesaba katan yazma işlemleri ve sınıflarınızdan üretilen tipli
koleksiyonlar.

**[Nasıl kullanılır?](packages/wonzy_firebase/README.tr.md)**

| Paket | Ne için |
|---|---|
| [`wonzy_firebase`](packages/wonzy_firebase/README.tr.md) | Firestore, Auth, Storage, Functions, Remote Config |
| [`wonzy_firebase_generator`](packages/wonzy_firebase_generator/README.tr.md) | Sınıflarınızdan tipli koleksiyonlar ve Security Rules için alan listeleri |
| [`wonzy_firebase_messaging`](packages/wonzy_firebase_messaging/README.tr.md) | Push bildirimleri |
| [`wonzy_firebase_analytics`](packages/wonzy_firebase_analytics/README.tr.md) | Tipli event'ler |
| [`wonzy_firebase_database`](packages/wonzy_firebase_database/README.tr.md) | Realtime Database |
| [`wonzy_firebase_core`](packages/wonzy_firebase_core/README.tr.md) | Diğer paketlerin sonuç ve hata tipleri. Onlarla birlikte gelir |

> **0.8, pub.dev'deki ilk sürüm.** API'si 1.0 için düşünülen API. 1.0'a kadar 0.9 gibi bir sürüm
> onu yine de değiştirebilir.

| Sürüm | Ne getirdi |
|---|---|
| 0.1 | Firestore runtime'ı |
| 0.2 | Tipli koleksiyonlar için kod üretimi |
| 0.3 | Birleştirilmiş filtreler, aggregate sorgular, toplu yazma, canlı sayfalar, maliyet için observer, alan sınırları |
| 0.4 | Modellerinizin alanlarını Security Rules'a yazan komut, testler için bellekte çalışan Firestore, mevcut bir uygulamayı taşıma rehberleri |
| 0.5 | Auth: e-posta, Google, Apple, telefon, misafir kullanıcı, ikinci faktör ve hesap işlemleri |
| 0.6 | Storage: ilerlemesi izlenen ve duraklatılabilen yükleme, indirme, listeleme, boyut ve tip kuralları |
| 0.7 | Cloud Functions ve Remote Config, Messaging, Analytics ve Realtime Database paketleri, App Check ve Crashlytics rehberleri |
| 0.8 | Gerçek bir uygulama pakete taşındıktan sonra, 1.0 için düşünülen API |
| 1.0 | Yayındaki bir uygulama 0.8'i kullandıktan sonra. Bkz. [yol haritası](docs/roadmap.md) |

Kararların gerekçesi [tasarım dokümanında](docs/design.md). Paketi Firestore emülatörüyle denemek için
[örnek uygulamayı](packages/wonzy_firebase/example) çalıştırın. [Benchmark'lar](docs/benchmarks.md)
paketin hızını düz `cloud_firestore` ile karşılaştırıyor. Bu sayfalar İngilizce.

## Katkı

Katkılarınızı bekliyoruz: [CONTRIBUTING.md](CONTRIBUTING.md) ile başlayın. Issue ve pull request'ler
İngilizce yazılıyor. Güvenlik açıklarını [SECURITY.md](SECURITY.md) dosyasında anlatıldığı gibi
bildirin.

## Lisans

[MIT](LICENSE). Google ile bağlantılı değildir, Google tarafından onaylanmamıştır.
