import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

/// The Firestore emulator through its REST API.
///
/// A request without credentials is one of a signed out user, so the Security
/// Rules apply to it. To the token `owner` they do not apply.
final class FirestoreEmulator {
  /// Talks to the emulator at [host], such as `127.0.0.1:8080`.
  FirestoreEmulator(this.host);

  /// Where `firebase emulators:exec` started it, or `null` without one.
  static String? get runningHost =>
      Platform.environment['FIRESTORE_EMULATOR_HOST'];

  /// The address and port.
  final String host;

  /// Firebase never sends something of a `demo-` project to a real one.
  static const _project = 'projects/demo-wonzy-rules';
  static const _documents = '$_project/databases/(default)/documents';

  final _client = HttpClient();

  /// Closes the connections.
  void close() => _client.close(force: true);

  /// Replaces the Security Rules, and fails when they do not compile.
  Future<void> useRules(String rules) async {
    final (status, body) = await _send(
      'PUT',
      'emulator/v1/$_project:securityRules',
      {
        'rules': {
          'files': [
            {'name': 'firestore.rules', 'content': rules},
          ],
        },
      },
    );
    expect(status, 200, reason: '$body\n$rules');
    // A warning, for example about a function that nothing calls.
    expect(body, isNot(contains('issues')), reason: '$body\n$rules');
  }

  /// Deletes every document.
  Future<void> clear() async {
    final (status, body) = await _send(
      'DELETE',
      'emulator/v1/$_documents',
      null,
    );
    expect(status, 200, reason: '$body');
  }

  /// The full name of the document at [path].
  String nameOf(String path) => '$_documents/$path';

  /// Sends one [write] and returns the HTTP status: 200 when it was accepted,
  /// and 403 when the Security Rules rejected it.
  ///
  /// [user] is the id of who signed in.
  Future<int> commit(Map<String, Object?> write, {String? user}) async {
    final (status, body) = await _send('POST', 'v1/$_documents:commit', {
      'writes': [write],
    }, token: user == null ? null : _tokenOf(user));
    expect(status, anyOf(200, 403), reason: '$body');
    return status;
  }

  /// Sends one [write] like a server, whatever the rules say.
  Future<void> commitAsServer(Map<String, Object?> write) async {
    final (status, body) = await _send('POST', 'v1/$_documents:commit', {
      'writes': [write],
    }, token: 'owner');
    expect(status, 200, reason: '$body');
  }

  /// The emulator reads tokens without a signature, which Firebase rejects.
  static String _tokenOf(String user) {
    String encode(Object json) =>
        base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');
    final header = encode({'alg': 'none', 'typ': 'JWT'});
    return '$header.${encode({'sub': user, 'user_id': user})}.';
  }

  /// The fields of the document at [path], whatever the rules say.
  Future<Map<String, Object?>> fieldsOf(String path) async {
    final (status, body) = await _send(
      'GET',
      'v1/$_documents/$path',
      null,
      token: 'owner',
    );
    expect(status, 200, reason: '$body');
    return body['fields']! as Map<String, Object?>;
  }

  Future<(int, Map<String, Object?>)> _send(
    String method,
    String path,
    Object? body, {
    String? token,
  }) async {
    final request = await _client.openUrl(
      method,
      Uri.parse('http://$host/$path'),
    );
    if (token != null) request.headers.set('authorization', 'Bearer $token');
    if (body != null) {
      request.headers.contentType = ContentType.json;
      request.add(utf8.encode(jsonEncode(body)));
    }
    final response = await request.close();
    final text = await utf8.decodeStream(response);
    return (response.statusCode, jsonDecode(text) as Map<String, Object?>);
  }
}
