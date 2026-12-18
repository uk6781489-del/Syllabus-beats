// change the map to <int, DateTime?>
final assignments = <int, DateTime?>{};
// ... existing logic ...

if (settings.panicMode) {
  for (final t in topics) {
    if (t.status != 2 && t.revisionStage == 0 && t.yieldLevel == 3) {
      assignments[t.id] = null;  // hide from queue
    }
  }
}
final name = await FlutterTimezone.getLocalTimezone();
tz.setLocalLocation(tz.getLocation(name));
final tzInfo = await FlutterTimezone.getLocalTimezone();
tz.setLocalLocation(tz.getLocation(tzInfo.identifier));
