# Crashlytics

[English](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/crashlytics.md) | **Türkçe**

[Crashlytics](https://firebase.google.com/docs/crashlytics), kullanıcılarınızın cihazlarındaki çökmeleri ve
hataları toplar. Bu paket ona bağımlı değildir, çünkü Crashlytics kurulur kurulmaz toplamaya başlar. Bu rehber
ikisini, kullanıcılarınızın verisini göndermeden birbirine bağlar.

Android, iOS ve macOS'ta çalışır; web, Windows ve Linux'ta çalışmaz.

## Kurulum

```sh
flutter pub add firebase_crashlytics
flutterfire configure
```

İkinci komutu atlamayın. Gradle'a Crashlytics plugin'ini o ekler. O olmadan Android uygulaması açılırken "The
Crashlytics build ID is missing" hatasıyla durur. Firebase'de
[kurulumun tamamı](https://firebase.google.com/docs/crashlytics/flutter/get-started) var,
[`--obfuscate` ya da `--split-debug-info` ile alınan build'ler](https://firebase.google.com/docs/crashlytics/flutter/get-deobfuscated-reports)
için de: sembolleri yükleyene kadar onların stack trace'leri okunamaz.

## Ne gönderilmemeli?

Crashlytics bir hatanın `toString()`'ini saklar. Bu paketin hataları için bu çok fazladır:

| Alan | Ne içerebilir |
|---|---|
| `message` | Bir dokümanın yolu, içindeki bir değer ya da bir e-posta adresinin hesabı olup olmadığı |
| `cause` | SDK'nın ya da `fromDoc`'unuzun fırlattığı şey: bir değer, bir e-posta adresi, bir sağlayıcının token'ı |
| `FirestoreError.path` | Id'ler, örneğin bir kullanıcınınki |
| `FirestoreError.reason` | `TransactionAbort`'a ne verdiyseniz |
| `FunctionsError.details` | Fonksiyonunuzun gönderdiği şey |
| `toString()` | `cause` ve `details` dışında hepsi |
| `code`, `stackTrace` | Kullanıcı verisi yok |

Diğer exception'lar daha iyi değildir. `Image.network` hata verdiğinde metinde bütün URL vardır ve bir
Storage URL'sinde token bulunur: token'a sahip olan herkes dosyayı okuyabilir. `FormatException` okunamayan
metni, `ArgumentError` yanlış değeri içerir.

Bu yüzden kodu ya da tipi ve stack trace'i gönderin, başka bir şey göndermeyin:

```dart
/// What may leave the device.
String withoutData(Object error) => switch (error) {
  FirestoreError(:final code) => 'FirestoreError.${code.name}',
  AuthError(:final code) => 'AuthError.${code.name}',
  StorageError(:final code) => 'StorageError.${code.name}',
  FunctionsError(:final code) => 'FunctionsError.${code.name}',
  RemoteConfigError(:final code) => 'RemoteConfigError.${code.name}',
  // Dart writes these texts, about types and numbers.
  TypeError() || RangeError() => '$error',
  _ => '${error.runtimeType}',
};

void report(FirebaseCrashlytics crashlytics, FireError error) {
  // For you: the message has the link that creates a missing index.
  if (kDebugMode) debugPrint('$error');
  crashlytics.recordError(withoutData(error), error.stackTrace).ignore();
}
```

Kendi hatalarınızı, metinlerinde veri yoksa `switch`'e ekleyin. `--obfuscate` ile alınan bir build'de diğer her
şeyin tipi birkaç rastgele harftir. Stack trace yine de doğru yere götürür.

## Çağrıların döndürdüğü hatalar

Hata döndüren bir çağrı uygulamayı çökertmez, bu yüzden Crashlytics onu kendiliğinden görmez.
`onUnexpectedError`, yalnızca eksik index gibi bug olan hatalarda çağrılır. Çevrimdışı olmak bunlardan biri
değildir:

```dart
final crashlytics = FirebaseCrashlytics.instance;
final fire = WonzyFire(
  FirebaseFirestore.instance,
  config: FireConfig(
    onUnexpectedError: (error) => report(crashlytics, error),
  ),
);
final auth = WonzyAuth(
  FirebaseAuth.instance,
  config: AuthConfig(
    onUnexpectedError: (error) => report(crashlytics, error),
  ),
);
```

`FunctionsConfig` ve `RemoteConfigOptions`'ta da aynı callback vardır.

`WonzyStorage`'da böyle bir callback yoktur. Hatayı aldığınız yerde kontrol edin:

```dart
final result = await storage.getDownloadUrl('clubs/$clubId/logo.png');
if (result case FireFailure(:final error) when error.isUnexpected) {
  report(crashlytics, error);
}
```

Bunlar konsolda "non-fatal" olarak görünür. Cihaz son sekizini saklar ve uygulamanın bir sonraki açılışında ya da
bir sonraki çökmeyle birlikte gönderir.

## Kimsenin yakalamadığı hatalar

Flutter'da bunlar için iki yer vardır. `FlutterError.onError`, widget'lar build, layout ve paint edilirken
fırlatılanları alır. `PlatformDispatcher.instance.onError` ise geri kalanı, örneğin `await` edilmemiş bir
future'ın hatasını:

```dart
void handleErrors(FirebaseCrashlytics crashlytics) {
  FlutterError.onError = (details) {
    // An image that could not be loaded, for example. Nothing is broken.
    if (details.silent) return;
    crashlytics
        .recordError(withoutData(details.exception), details.stack, fatal: true)
        .ignore();
  };
  PlatformDispatcher.instance.onError = (error, stackTrace) {
    crashlytics
        .recordError(withoutData(error), stackTrace, fatal: true)
        .ignore();
    return true;
  };
}
```

Firebase ilki için `recordFlutterFatalError` öneriyor. Onu kullanmayın: exception'ın metnini, ayrıca Flutter'ın
eklediği `context`'i ve bilgileri de gönderir. Bunlarda bir görselin URL'si ya da çoğu zaman bir doküman id'si
olan bir widget key'i bulunabilir.

`ignore()`'ları koruyun. Crashlytics'in kendisi hata verdiğinde future'ında kimsenin yakalamadığı bir hata olur.
Bu, ikinci handler'a gider, o da Crashlytics'i çağırır ve sonsuza kadar böyle sürer.

Bunu Firebase başladıktan sonra çağırın:

```dart
/// Crashlytics works on Android, iOS and macOS.
bool get hasCrashlytics =>
    !kIsWeb &&
    switch (defaultTargetPlatform) {
      TargetPlatform.android ||
      TargetPlatform.iOS ||
      TargetPlatform.macOS => true,
      _ => false,
    };

Future<void> start() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  if (hasCrashlytics && !kDebugMode) {
    handleErrors(FirebaseCrashlytics.instance);
  }
}
```

Debug build'de konsol hatanın tamamını mesajıyla birlikte gösterir, bu yüzden handler'lar orada devreye girmez.

## Kim kabul etti?

Crashlytics her kullanıcıdan, ilk açılıştan itibaren, bir kurulum id'siyle veri toplar. Kullanıcılarınızın önce
kabul etmesi gereken yerlerde bunu uygulamanın dosyalarında kapatın.

`android/app/src/main/AndroidManifest.xml`, `<application>` içinde:

```xml
<meta-data android:name="firebase_crashlytics_collection_enabled" android:value="false" />
```

`ios/Runner/Info.plist` ve `macos/Runner/Info.plist`:

```xml
<key>FirebaseCrashlyticsCollectionEnabled</key>
<false/>
```

Kullanıcı kabul ettiğinde `setCrashlyticsCollectionEnabled(true)` çağırın. Cihaz bunu hatırlar. `false` ise
uygulamanın bir sonraki açılışından itibaren geçerli olur. Kapalıyken raporlar cihazda kalır ve açıldığında
gönderilir. Kullanıcı bunu kabul etmediyse öncesinde `deleteUnsentReports()` çağırın.

`setUserIdentifier`, `setCustomKey` ve `log` her rapora ekleme yapar. Onlara asla bir ad, e-posta adresi ya da
doküman yolu vermeyin. Firebase Auth id'si de bir kişiye aittir: onu yalnızca gizlilik politikanız bunu
söylüyorsa gönderin.

## Deneyin

Release build'de bir butondan exception fırlatın ve uygulamayı yeniden başlatın. Rapor birkaç dakika sonra
konsolda olur. Bu paketten gelen bir tane görmek için, index'i olmayan iki alanda `where` ve `orderBy` çağırın:
`FirestoreError.failedPrecondition` olarak görünür.
