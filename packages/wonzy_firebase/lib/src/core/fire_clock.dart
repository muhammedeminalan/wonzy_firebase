/// Tells the current moment, in UTC.
///
/// Code that depends on the time takes one of these instead of asking the
/// system, so that a test decides what time it is.
typedef FireClock = DateTime Function();

/// The [FireClock] of the device: it jumps when the user changes the time.
///
/// The only place in this package that reads the time of the system.
DateTime systemClock() => DateTime.now().toUtc();
