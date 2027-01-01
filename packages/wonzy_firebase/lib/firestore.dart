/// Cloud Firestore with typed results.
library;

export 'core.dart';
export 'src/firestore/field_rules.dart' show FieldRules;
export 'src/firestore/fire_config.dart' show FireConfig, PageProbe;
export 'src/firestore/fire_doc.dart' show FireDoc;
export 'src/firestore/firestore_error.dart'
    show FirestoreError, FirestoreErrorCode, FirestoreResult, TransactionAbort;
export 'src/firestore/meta_fields.dart' show MetaFields;
export 'src/firestore/wonzy_fire.dart'
    show
        AnyFieldRef,
        CollectionRef,
        CollectionWrites,
        DocFields,
        FieldChange,
        FieldRef,
        FireBatch,
        FireCache,
        FireFilter,
        FireOrder,
        FireQuery,
        FireTransaction,
        IntFieldChanges,
        ListFieldChanges,
        ListFieldRef,
        MapFieldRef,
        NumberFieldChanges,
        SoftDeleteCollectionRef,
        SoftDeleteTransactionCollection,
        SoftDeleteWrites,
        TimeFieldChanges,
        TransactionCollection,
        TypedCollection,
        TypedFields,
        TypedSoftDeleteCollection,
        WonzyFire;
export 'src/firestore/write_receipt.dart'
    show AddReceipt, WriteReceipt, WriteStatus;
