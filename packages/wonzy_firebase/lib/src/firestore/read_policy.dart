/// Where a read looks for its answer.
///
/// "The cache" is the local cache of the SDK, which has what this device has
/// read before. Documents that a collection keeps in memory because of a
/// `FireCache` belong to it here, until their time is over.
enum ReadPolicy {
  /// The server. The cache only when the server does not answer.
  ///
  /// The default. A document that is still in memory is used without asking the
  /// server.
  serverFirst,

  /// The server. Offline the read fails.
  ///
  /// For "pull to refresh", and after a change that this device did not make
  /// itself, such as that of a Cloud Function.
  serverOnly,

  /// The cache, whatever its age. The server only when the cache knows nothing.
  ///
  /// An answer of the cache costs nothing. That of a query can be incomplete:
  /// it has the documents that this device happens to know.
  cacheFirst,

  /// The cache. Costs nothing. Fails with `unavailable` when it knows nothing.
  cacheOnly,
}
