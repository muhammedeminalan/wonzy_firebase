/// What the packages of wonzy_firebase have in common.
///
/// An app does not import this library: every package exports what it uses.
library;

export 'src/fire_error.dart' show FireError;
export 'src/fire_result.dart'
    show FireFailure, FireResult, FireResultChaining, FireSuccess;
export 'src/page_result.dart' show PageCursor, PageResult;
