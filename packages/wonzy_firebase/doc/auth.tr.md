# Kullanıcı girişi

[English](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/auth.md) | **Türkçe**

```dart
import 'package:firebase_auth/firebase_auth.dart';
import 'package:wonzy_firebase/auth.dart';
```

```dart
final auth = WonzyAuth(FirebaseAuth.instance);
```

`auth.dart` ayrı bir import'tur, yani onu kullanmayan uygulamada daha az kod olur. `firebase_auth` plugin'i
ise bu paketi kullanan her uygulamanın bağımlılığıdır.

- [Giriş yapan kim?](#giriş-yapan-kim)
- [E-posta ve şifre](#e-posta-ve-şifre)
- [Misafirler](#misafirler)
- [Diğer giriş yolları](#diğer-giriş-yolları)
- [Telefon](#telefon)
- [Hesabı değiştirme ve silme](#hesabı-değiştirme-ve-silme)
- [İkinci faktör](#ikinci-faktör)
- [Roller](#roller)
- [Çıkış](#çıkış)
- [Ayarlar](#ayarlar)
- [Yanlış şifreler](#yanlış-şifreler)
- [Kodların anlamı](#kodların-anlamı)

## Giriş yapan kim?

```dart
auth.watchUser().listen((result) {
  switch (result) {
    case FireSuccess(data: final user?):
      print('Hello ${user.displayName}');
    case FireSuccess():
      print('Nobody is signed in.');
    case FireFailure(:final error):
      print('We do not know: ${error.code.name}');
  }
});
```

`watchUser` şu anki durumla başlar ve her değişiklikle devam eder. Hata da bir event'tir ve stream devam
eder: kimsenin giriş yapmadığı anlamına gelmez. `currentUser` aynı şeyi bir kez söyler. Bir `FireUser`'da
şunlar vardır:

| Özellik | Ne söyler? |
|---|---|
| `uid` | Hesabın id'si. Hiç değişmez, bu yüzden dokümanlarınızda onu kullanın |
| `email`, `isEmailVerified` | Adres ve kullanıcının e-postadaki linki açıp açmadığı |
| `displayName`, `photoUrl`, `phoneNumber` | Hesapta ne varsa o, ya da `null` |
| `isAnonymous` | Bu bir misafir |
| `providerIds` | Giriş yolları, örneğin `password` ya da `google.com` |
| `nativeUser` | Burada olmayan şeyler için SDK'nın `User`'ı. Çağrıları exception fırlatır. Bir testin oluşturduğu kullanıcıda `null` |

Bu, o anın görüntüsüdür: hesap değiştiğinde o değişmez. `reload` en yenisini sunucudan ister.

## E-posta ve şifre

```dart
final result = await auth.signInWithEmail(email: email, password: password);
final text = switch (result) {
  FireSuccess(:final data) => 'Hello ${data.email}',
  FireFailure(:final error) => switch (error.code) {
    AuthErrorCode.invalidCredentials => 'The address or the password is wrong.',
    AuthErrorCode.tooManyRequests => 'Too many attempts. Please wait.',
    AuthErrorCode.unavailable || AuthErrorCode.timeout => 'You seem to be offline.',
    _ => 'Something went wrong. Please try again.',
  },
};
```

Kodlar bir adresin hesabı olup olmadığını söylemez: yanlış şifre de bilinmeyen adres de
`invalidCredentials`'tır. Yukarıdaki gibi ikisi için de aynı metni gösterin, yoksa bunu uygulama söylemiş
olur. Yine de iki şey bunu ele verir: `userDisabled` ve kayıt olma, çünkü başarılı bir kayıt adresin boşta
olduğunu söyler.

Yeni bir hesap ve adresi doğrulayan e-posta:

```dart
final registered = await auth.registerWithEmail(
  email: email,
  password: password,
);
final problem = switch (registered.errorOrNull?.code) {
  null => null,
  AuthErrorCode.invalidEmail => 'This is not an email address.',
  AuthErrorCode.weakPassword => 'Please choose a longer password.',
  AuthErrorCode.invalidCredentials =>
    'We could not create this account. If you have one, sign in.',
  _ => 'Something went wrong. Please try again.',
};
if (registered.isSuccess) {
  final sent = await auth.sendEmailVerification();
  if (sent.isSuccess) print('Open the link that we have sent to you.');
}
```

Kullanıcı linki açtığında uygulamaya kimse haber vermez. Uygulama yeniden öne geldiğinde sorun:

```dart
final now = await auth.reload();
if (now.dataOrNull?.isEmailVerified ?? false) {
  print('Your address is verified.');
}
```

Security Rules bir saate kadar eski token'ı görür. Bir kural adrese bakıyorsa `getClaims(forceRefresh:
true)` da çağırın.

Unutulan bir şifre:

```dart
final sent = await auth.sendPasswordReset(email);
if (sent.isSuccess) {
  print('If there is an account, we have sent a link to it.');
}
```

Hesap olmasa da başarılı olur. `sendEmailVerification` çok sık çağrılırsa `tooManyRequests` ile başarısız
olur.

## Misafirler

```dart
final guest = await auth.signInAnonymously();
```

Bir misafirin id'si vardır ve kim olduğunu söylemeden önce de dokümanları olabilir. Çıkış yapmak hesabı
kalıcı olarak kaybettirir, bu yüzden misafirin önce bir giriş yolu
[bağlamasına](#hesabı-değiştirme-ve-silme) izin verin. Zaten misafir olan biri aynı misafir olarak kalır,
başka bir kullanıcının yerine ise yeni bir misafir geçer.

## Diğer giriş yolları

```dart
final google = await auth.signInWithProvider(FireProvider.google());
```

| | Android | iOS | macOS | Web | Windows |
|---|---|---|---|---|---|
| `FireProvider.google()` | Tarayıcı | Tarayıcı | Yok | Pop-up | Yok |
| `FireProvider.apple()` | Tarayıcı | Sistem | Sistem | Pop-up | Yok |
| `verifyPhoneNumber` | Var | Var | Yok | Var | Yok |
| `signInAnonymously` | Var | Var | Var | Var | Var |
| `signInWithCredential` | Var | Var | Var | Var | Var |

Tablo SDK'nın kodundan geliyor. Bunları henüz cihazlarda denemedik, bu yüzden pencere açan ya da SMS
gönderen çağrılar `@experimental` ile işaretli. Firebase dokümantasyonu tarayıcıda Google girişini yalnızca
web için anlatıyor. Sistemin kendi penceresiyle Google girişi için `google_sign_in` plugin'ini kullanın ve
token'ını verin:

```dart
final credential = FireCredential.google(idToken: idToken);
final withPlugin = await auth.signInWithCredential(credential);
```

Her sağlayıcının Firebase konsolunda etkinleştirilmesi gerekir ve kendi
[kurulumu](https://firebase.google.com/docs/auth/flutter/federated-auth) vardır.

iOS'ta `signInWithProvider`, Apple dışındaki her sağlayıcıda kodların çoğunu kaybeder: ikinci faktör, devre
dışı bir hesap ve ağın olmaması orada hep `unknown` olur, yani ikinci faktörü olan biri bu yolla giriş
yapamaz. `signInWithCredential`'da bu sorun yoktur.

İki tür kanıt vardır. `FireProvider`, kullanıcıya soran bir pencere açar. `FireCredential` ise uygulamanın
elinde zaten olan bir token ya da şifredir:

| Oluşturma | Ne için? |
|---|---|
| `FireProvider.google(scopes: [...])` | Google. `scopes`; ad, adres ve resimden fazlasını ister |
| `FireProvider.apple(scopes: [...])` | Apple. Başka `scopes` verilmezse adresi ve adı ister; Apple bunları yalnızca ilk seferde verir |
| `FireProvider.native(provider)` | SDK'nın diğer bütün provider'ları, örneğin `GithubAuthProvider()` |
| `FireCredential.email(email: ..., password: ...)` | Bir adres bağlamak ya da kullanıcının kim olduğunu yeniden kanıtlamak için |
| `FireCredential.google(idToken: ..., accessToken: ...)` | `google_sign_in` plugin'inin token'ı |
| `FireCredential.apple(idToken: ..., rawNonce: ...)` | Bir Apple plugin'inin token'ı. `rawNonce`, uygulamanın SHA-256 hash'ini Apple'a gönderdiği metindir |
| `FireCredential.native(credential)` | SDK'nın diğer bütün credential'ları |

İkisinde de `providerId` vardır, SDK'nın nesnesi de `nativeProvider` ya da `nativeCredential` içindedir.
Credential bir sırdır: onu ne saklayın ne de loglayın. Çoğu yalnızca bir kez kullanılabilir.

Bir pencereden ne beklenir:

```dart
if (google case FireFailure(:final error)) {
  final hint = switch (error.code) {
    AuthErrorCode.cancelled => null, // The user closed it. Say nothing.
    AuthErrorCode.popupBlocked => 'Please allow pop-ups for this page.',
    AuthErrorCode.accountExistsWithDifferentCredential =>
      'Sign in as you did before. You can add Google afterwards.',
    _ => 'Something went wrong. Please try again.',
  };
  if (hint != null) print(hint);
}
```

## Telefon

`verifyPhoneNumber` bir SMS gönderir ve bir `PhoneVerification` döndürür. Kullanıcının girdiği kod bundan
bir credential yapar:

```dart
switch (await auth.verifyPhoneNumber('+905551112233')) {
  case FireSuccess(data: final verification):
    final code = await askForCode(); // A screen of your app.
    final user = await auth.signInWithCredential(verification.withCode(code));
    if (user.errorOrNull?.code == AuthErrorCode.invalidVerificationCode) {
      print('The code is wrong.');
    }
  case FireFailure(:final error):
    print(
      error.code == AuthErrorCode.invalidPhoneNumber
          ? 'Please begin with the code of your country, such as +90.'
          : 'We could not send the message.',
    );
}
```

Mesajı yeniden göndermek için ilk doğrulamayı verin. O olmadan Android bir süre yeni mesaj göndermez:

```dart
final second = await auth.verifyPhoneNumber(phoneNumber, resend: verification);
```

| `PhoneVerification` özelliği | Ne söyler? |
|---|---|
| `automatic` | Bir future. Android'de telefon mesajı kendisi okuduğunda credential ile, yoksa 30 saniye sonra `null` ile tamamlanır. Diğer platformlarda hemen `null` ile. İkinci faktör için değildir |
| `verificationId` | SDK'nın bu mesaja verdiği ad. Android'in mesaja ihtiyacı olmadıysa `null`: o zaman mesaj gelmez, yani `automatic`'i kullanın ve kod sormayın |
| `resendToken` | Android'in yeni bir mesaj göndermek için ihtiyaç duyduğu şey. Onu `resend` kullanır |

Bir mesaj ücretli olabilir ve projenizin bunun için bir
[kuruluma](https://firebase.google.com/docs/auth/flutter/phone-auth) ihtiyacı vardır.

## Hesabı değiştirme ve silme

`linkWithProvider`, `linkWithCredential` ve `unlink`, birinin nasıl giriş yapabileceğini değiştirir. E-posta
adresi bağlayan bir misafir, hesabını ve verilerini korur:

```dart
final linked = await auth.linkWithCredential(
  FireCredential.email(email: email, password: password),
);
final withGoogle = await auth.linkWithProvider(FireProvider.google());
final without = await auth.unlink('google.com');
```

Başkasının kullandığı bir e-posta adresi, kayıt olurken olduğu gibi `invalidCredentials` ile başarısız olur.
Başka bir kullanıcının Google ya da Apple hesabı veya telefon numarası `credentialAlreadyInUse`, adresi
başka bir kullanıcıya ait olan bir hesap `accountExistsWithDifferentCredential` ile başarısız olur. Zaten
bağlı olan bir yol `providerAlreadyLinked`, bağlı olmayan bir yol için `unlink` `providerNotLinked` verir.
En az bir giriş yolu kalsın, yoksa kullanıcı geri dönemez.

```dart
final changed = await auth.changePassword(newPassword);
final asked = await auth.requestEmailChange(newEmail);
if (asked.isSuccess) {
  print('Open the link that we have sent to the new address.');
}
```

`changePassword` diğer bütün oturumları kapatır. `requestEmailChange`, kullanıcı linki açana kadar hiçbir
şeyi değiştirmez; açınca da bütün oturumları kapatır. Adres başka bir hesaba ait olduğunda da başarılı olur,
ama o zaman e-posta gönderilmez.

Son girişin üzerinden çok zaman geçtiyse Firebase bazı çağrıları reddeder. Kullanıcının kimliğini yeniden
doğrulayın ve çağrıyı tekrarlayın:

```dart
var deleted = await auth.deleteAccount();
if (deleted.errorOrNull?.code == AuthErrorCode.requiresRecentLogin) {
  final proof = FireCredential.email(email: email, password: password);
  final proved = await auth.reauthenticateWithCredential(proof);
  if (proved.isSuccess) deleted = await auth.deleteAccount();
}
```

Bu; `deleteAccount`, `changePassword` ve `requestEmailChange` için geçerlidir. Şifresi olmayan bir kullanıcı
için `reauthenticateWithProvider` sağlayıcının penceresini açar. Giriş yapmış olandan başka bir hesap
`userMismatch`, başka bir e-posta adresi ise yanlış şifre gibi `invalidCredentials` ile başarısız olur.
İkinci faktör varsa kanıt `secondFactorRequired` ile başarısız olur: [ikinci adımı](#ikinci-faktör) yapın,
sonra çağrıyı tekrarlayın.

`deleteAccount` yalnızca hesabı siler. Kullanıcının dokümanlarını ve dosyalarını da silmek için önce
kimliğini yeniden doğrulayın, sonra Security Rules'unuz onun kim olduğunu hâlâ bilirken bunları silin,
`deleteAccount`'u en son çağırın. Başka bir sırada, `requiresRecentLogin` geriye verisi silinmiş bir hesap
bırakır. Sign in with Apple kullanan bir uygulama Apple'ın token'ını da iptal etmelidir:
`nativeAuth.revokeTokenWithAuthorizationCode`.

## İkinci faktör

Hesap daha fazlasını istiyorsa, doğru şifreyle yapılan giriş `secondFactorRequired` ile başarısız olur.
`error.secondFactor`, devam etmek için gerekenleri taşıyan bir `SecondFactorChallenge`'dır:

```dart
Future<AuthResult<FireUser>> signInWithTwoSteps() async {
  final first = await auth.signInWithEmail(email: email, password: password);
  final challenge = first.errorOrNull?.secondFactor;
  if (challenge == null) return first;
  // With more than one factor, let the user choose.
  switch (challenge.factors.first) {
    case final PhoneSecondFactor factor:
      print('We send a message to ${factor.phoneNumber}.');
      switch (await auth.sendSecondFactorCode(challenge, factor: factor)) {
        case FireSuccess(data: final verification):
          return auth.confirmSecondFactorSms(
            challenge,
            verification: verification,
            smsCode: await askForCode(),
          );
        case FireFailure(:final error):
          return FireFailure(error);
      }
    case final TotpSecondFactor factor:
      return auth.confirmSecondFactorTotp(
        challenge,
        factor: factor,
        code: await askForCode(), // From the authenticator app.
      );
  }
}
```

Yanlış bir kod `invalidVerificationCode` ile başarısız olur ve kullanıcı aynı challenge ile yeniden
deneyebilir. iPhone ve Mac'lerde çevrimdışı olmak da bu kodu verir. Doğru kod da başarısız olursa yeniden
şifreyle başlayın. Bir `SecondFactor`'ın, kullanıcının ona verdiği bir `displayName`'i vardır, örneğin "İş
telefonu". `sendSecondFactorCode` da `verifyPhoneNumber` gibi `resend` alır.

`factors`, uygulama yeni bir faktör türünden eskiyse boş olabilir, o zaman `.first` exception fırlatır.
Örnek dışında `switch`'i `_` ile bitirin: sonraki bir sürüm başka bir `SecondFactor` ekleyebilir. Bunların
hiçbiri Windows'ta çalışmaz; web'de de `reauthenticateWithProvider`'dan sonra `secondFactor` gelmez.

Projenizin [Identity Platform](https://firebase.google.com/docs/auth/flutter/multi-factor)'a ihtiyacı
vardır, onun da kendi fiyatları vardır. Bu paket, hesaba ikinci faktör eklemeyi sarmaz: bunun için
`nativeUser?.multiFactor` kullanın. Challenge'ın `nativeResolver`'ı ve faktörün `nativeFactor`'ı SDK'nın
nesneleridir.

## Roller

`getClaims`, sunucunuzun verdiği custom claim'leri okur, örneğin bir rolü:

```dart
final claims = (await auth.getClaims()).dataOrNull;
if (claims?.isTrue('admin') ?? false) {
  print('You can see the admin page.');
}
final level = claims?.value<num>('level');
```

`AuthClaims`'te `isTrue`, beklediğiniz tiple `value` ve hepsini veren `all` vardır. Uygulama bunlarla bir
butonu gizleyebilir. Arkasındaki veriyi yalnızca Security Rules koruyabilir. Yeni verilmiş bir claim bir
saate kadar görünmeyebilir; `getClaims(forceRefresh: true)` ile yeni bir token isterseniz hemen gelir.

`getClaims`, saklanan token geçerli olduğu sürece çevrimdışıyken de çalışır. Windows'ta `firebase_auth`
7.2.0 ister, `reauthenticateWithCredential` ise 6.7.0. Testte claim'leri `AuthClaims({'admin': true})`
oluşturur.

## Çıkış

```dart
final signedOut = await auth.signOut();
```

Çevrimdışıyken de çalışır ve kimse giriş yapmamışken de başarılı olur. Dokümanları bir `FireCache`'te
tutuyorsanız `fire.clearCache()`'i de çağırın.

## Ayarlar

```dart
final withSettings = WonzyAuth(
  firebaseAuth,
  config: AuthConfig(
    timeout: const Duration(seconds: 20),
    onUnexpectedError: (error) => report(error, error.stackTrace),
  ),
);
```

| `AuthConfig` ayarı | Varsayılan | Ne yapar? |
|---|---|---|
| `timeout` | 15 saniye | Bir çağrı sunucuyu ne kadar bekler? Çağrının kendisi sürer: bir giriş sonradan yine de tamamlanabilir, bunu `watchUser` söyler. Kullanıcıyı bekleyen çağrıların sınırı yoktur |
| `onUnexpectedError` | Yok | `isUnexpected` olan her hatayı alır: `misconfigured`, `unsupportedPlatform` ve `unknown` |
| `throttle` | Yok | Bkz. [Yanlış şifreler](#yanlış-şifreler) |

`auth.nativeAuth`, burada olmayan şeyler için SDK'nın `FirebaseAuth`'udur. Çağrıları `FirebaseAuthException`
fırlatır.

## Yanlış şifreler

```dart
final patient = WonzyAuth(
  FirebaseAuth.instance,
  config: const AuthConfig(throttle: SignInThrottle()),
);
```

Aralarında 30 saniyeden az olan beş yanlış şifreden sonra adres bu cihazda 30 saniye kilitlenir. O zaman
hata, `retryAfter` içeren `lockedOut` olur. Bu, şifreyi elle deneyen birini yavaşlatır, bir güvenlik önlemi
değildir: uygulama yeniden başlatılınca kilit ortadan kalkar. Hesapları Firebase korur ve `tooManyRequests`
ile cevap verir. `SignInThrottle(maxFailures: 3, lockout: Duration(minutes: 1))` sayıları değiştirir:
`lockout` iki sürenin ikisidir. `WonzyAuth`'un `clock`'u ile bir test bu süreleri atlayabilir.

## Kodların anlamı

| Kod | Anlamı | Ne gösterilmeli? |
|---|---|---|
| `invalidCredentials` | Yanlış şifre, bilinmeyen adres, süresi dolmuş bir token ya da başka bir hesabın kullandığı bir adres. Bilerek tek kod | Hepsi için aynı metin |
| `invalidEmail`, `invalidPhoneNumber` | Metin bir adres ya da numara değil | Alanın yanında bir ipucu |
| `weakPassword` | Şifre projenin kurallarına uymuyor | Kurallar. Kural yoksa 6 karakter |
| `invalidVerificationCode` | Mesajdaki ya da uygulamadaki kod yanlış veya süresi dolmuş. iPhone ve Mac'lerdeki ikinci adımda diğer her şey de, örneğin ağın olmaması | Kullanıcı yeniden yazsın |
| `userDisabled` | Hesabı siz devre dışı bıraktınız | Size nasıl ulaşılacağı |
| `tooManyRequests`, `lockedOut` | Firebase ya da bu uygulama kullanıcıyı bekletiyor | Beklemesini isteyin. `lockedOut`'ta `retryAfter` vardır |
| `unavailable`, `timeout` | Sunucu cevap vermedi | Bağlantısını kontrol etmesini isteyin |
| `unauthenticated` | Kimse giriş yapmamış ya da oturum sona ermiş | Giriş ekranı |
| `requiresRecentLogin` | Bunun için son giriş çok eski | Kimliğini yeniden sorun |
| `userMismatch` | Kanıt başka bir hesaba ait | Doğru hesabı isteyin |
| `cancelled` | Kullanıcı pencereyi kapattı | Hiçbir şey |
| `popupBlocked` | Tarayıcı pencereyi engelledi | Pop-up'lara izin vermesini isteyin |
| `credentialAlreadyInUse` | Bu hesap ya da numara başka bir kullanıcıda | Onunla giriş yapmayı önerin |
| `accountExistsWithDifferentCredential` | Adresin, başka bir yolla giriş yapılan bir hesabı var | O yolu kullanmasını, sonra bağlamasını isteyin |
| `providerAlreadyLinked`, `providerNotLinked` | Bağlanacak ya da bağlantısı kaldırılacak bir şey yok | Hiçbir şey, ya da yolların listesini yeniden |
| `secondFactorRequired` | Şifre doğruydu, ikinci bir adım var | İkinci adım |
| `blockedByProject` | Projenizdeki bir fonksiyon hayır dedi ya da kayıt kapalı | Kendi metniniz |
| `misconfigured` | Konsolda ya da uygulamada bir şey eksik | Ne olduğunu `message` söyler. Onu düzeltin |
| `unsupportedPlatform` | Platformda böyle bir çağrı yok | Başka bir giriş yolu |
| `unknown` | Diğer her şey | `cause`'a bakın |

`message` ve `cause` yalnızca loglar içindir. Bir hesabın var olup olmadığını söyleyebilir, bir adres ya da
token içerebilirler.
