/// The parts that every Firebase product in this package shares.
library;

export 'package:wonzy_firebase_core/wonzy_firebase_core.dart'
    show
        FireError,
        FireFailure,
        FireResult,
        FireResultChaining,
        FireSuccess,
        PageCursor,
        PageResult;

export 'src/core/fire_clock.dart' show FireClock, systemClock;
export 'src/core/retry_policy.dart' show RetryPolicy;
