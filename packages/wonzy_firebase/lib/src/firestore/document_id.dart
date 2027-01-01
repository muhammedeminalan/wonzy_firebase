import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:wonzy_firebase/src/firestore/firestore_error.dart';

final _reserved = RegExp(r'^__.*__$');

/// Whether [id] can be the id of a document.
///
/// Ids often come from a link or a QR code, so they are checked before a path
/// is built from them: an id with a `/` would point to another document.
///
/// See https://firebase.google.com/docs/firestore/quotas#limits.
bool isValidDocumentId(String id) =>
    id.isNotEmpty &&
    id != '.' &&
    id != '..' &&
    !id.contains('/') &&
    !_reserved.hasMatch(id) &&
    utf8.encode(id).length <= 1500;

/// The document [id] of [collection].
///
/// Throws a [FirestoreError] for an invalid id. Call it inside a guarded call,
/// which turns that into a failure before anything reaches the SDK.
DocumentReference<T> documentAt<T>(
  CollectionReference<T> collection,
  String id,
) => isValidDocumentId(id)
    ? collection.doc(id)
    : throw FirestoreError(
        FirestoreErrorCode.invalidArgument,
        message: 'Not a document id: "$id"',
        path: collection.path,
      );
