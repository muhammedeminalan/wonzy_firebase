/// Typed results, soft delete, pagination and offline-aware writes for
/// Cloud Firestore.
library;

export 'firestore.dart';
export 'src/annotations/annotations.dart'
    show
        FireCollection,
        FireField,
        FireId,
        FireModel,
        Max,
        MaxLength,
        Min,
        NotEmpty;
export 'src/codegen/codegen_version.dart' show wonzyCodegenV1;
export 'src/codegen/field_readers.dart' show FireMapReader, FireValueReader;
