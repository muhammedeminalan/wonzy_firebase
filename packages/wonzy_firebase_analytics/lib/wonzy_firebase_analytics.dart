/// Firebase Analytics with typed events that are checked before they are sent.
library;

export 'package:wonzy_firebase_core/wonzy_firebase_core.dart'
    show FireError, FireFailure, FireResult, FireResultChaining, FireSuccess;

export 'src/analytics_error.dart'
    show AnalyticsError, AnalyticsErrorCode, AnalyticsResult;
export 'src/analytics_event.dart' show AnalyticsEvent;
export 'src/wonzy_analytics.dart' show WonzyAnalytics;
