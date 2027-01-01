import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

// The SDK asks not to implement the class, which a stub has to.
// ignore: subtype_of_sealed_class
/// A reference that only has an identity.
class StubReference extends Fake
    implements DocumentReference<Map<String, dynamic>> {}
