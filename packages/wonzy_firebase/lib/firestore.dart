/// Cloud Firestore with typed results.
library;

export 'core.dart';
export 'src/firestore/fire_config.dart' show FireConfig, PageProbe;
export 'src/firestore/fire_doc.dart' show FireDoc;
export 'src/firestore/firestore_error.dart'
    show FirestoreError, FirestoreErrorCode, FirestoreResult, TransactionAbort;
export 'src/firestore/meta_fields.dart' show MetaFields;
export 'src/firestore/write_receipt.dart'
    show AddReceipt, WriteReceipt, WriteStatus;
