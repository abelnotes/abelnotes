/// Now, for a date that gets saved. In UTC the text carries its zone; local
/// time does not, and a device in another zone reads another instant.
DateTime stampNow() => DateTime.now().toUtc();
