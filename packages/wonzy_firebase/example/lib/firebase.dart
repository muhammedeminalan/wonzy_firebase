import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

/// Connects to the Firestore emulator of a project that does not exist.
///
/// The `demo-` prefix makes sure that nothing can reach a real project. An app
/// of your own calls `Firebase.initializeApp` with the options that
/// `flutterfire configure` writes, and no emulator.
Future<FirebaseFirestore> connectToEmulator() async {
  await Firebase.initializeApp(
    options: const FirebaseOptions(
      apiKey: 'demo',
      appId: '1:123456789012:ios:abcdef0123456789abcdef',
      messagingSenderId: '123456789012',
      projectId: 'demo-wonzy-firebase',
    ),
  );
  return FirebaseFirestore.instance..useFirestoreEmulator('localhost', 8080);
}
