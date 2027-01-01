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

## Giriş yapan kim?

```dart
auth.watchUser().listen((result) {
  final user = result.dataOrNull;
  print(user == null ? 'Nobody is signed in.' : 'Hello ${user.displayName}');
});
```

`currentUser` aynı şeyi bir kez söyler. `getClaims`, rol gibi custom claim'leri okur. Uygulama bunlarla bir
butonu gizleyebilir. Arkasındaki veriyi yalnızca Security Rules koruyabilir.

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

Kayıt olma, giriş yapma ve şifre sıfırlama, bir adresin hesabı olup olmadığını asla söylemez. Yukarıdaki gibi
iki durum için de aynı metni gösterin, yoksa bunu uygulama söylemiş olur.

Diğer çağrılar: `registerWithEmail`, `sendEmailVerification`, `sendPasswordReset`, `changePassword` ve
`requestEmailChange`.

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

Tablo SDK'nın kodundan geliyor. Bunları henüz cihazlarda denemedik, bu yüzden pencere açan ya da SMS gönderen
çağrılar `@experimental` ile işaretli. Firebase dokümantasyonu tarayıcıda Google girişini yalnızca web için
anlatıyor. Sistemin kendi penceresiyle Google girişi için `google_sign_in` plugin'ini kullanın ve token'ını
verin:

```dart
final credential = FireCredential.google(idToken: idToken);
final withPlugin = await auth.signInWithCredential(credential);
```

Her sağlayıcının Firebase konsolunda etkinleştirilmesi gerekir ve kendi
[kurulumu](https://firebase.google.com/docs/auth/flutter/federated-auth) vardır.

## Hesabı değiştirme ve silme

`linkWithProvider`, `linkWithCredential` ve `unlink`, birinin nasıl giriş yapabileceğini değiştirir. E-posta
adresi bağlayan bir misafir, hesabını ve verilerini korur.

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

`deleteAccount` yalnızca hesabı siler. Kullanıcının dokümanlarını ve dosyalarını, Security Rules'unuz onun kim
olduğunu hâlâ bilirken, önceden silin.

## İkinci faktör

Hesap daha fazlasını istiyorsa, doğru şifreyle yapılan giriş `secondFactorRequired` ile hata verir. Devam
etmek için gereken şey `error.secondFactor` içindedir, kodu da `SecondFactorChallenge`'ın API
dokümantasyonundadır. Projenizin [Identity
Platform](https://firebase.google.com/docs/auth/flutter/multi-factor)'a ihtiyacı vardır, onun da kendi
fiyatları vardır. Bu paket, hesaba ikinci faktör eklemeyi sarmaz: bunun için `nativeUser.multiFactor`
kullanın.

## Yanlış şifreler

```dart
final patient = WonzyAuth(
  FirebaseAuth.instance,
  config: const AuthConfig(throttle: SignInThrottle()),
);
```

Beş yanlış şifreden sonra adres bu cihazda 30 saniye kilitlenir ve hata, `retryAfter` içeren `lockedOut`
olur. Bu, şifreyi elle deneyen birini yavaşlatır, bir güvenlik önlemi değildir: uygulama yeniden
başlatılınca kilit ortadan kalkar. Hesapları Firebase korur ve `tooManyRequests` ile cevap verir.
