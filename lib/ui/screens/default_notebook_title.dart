/// The first `Notebook N` (N from 1) that no existing notebook already has.
String nextNumberedTitle(String Function(int n) format, Iterable<String> existing) {
  final taken = {for (final t in existing) t.trim().toLowerCase()};
  var n = 1;
  while (taken.contains(format(n).toLowerCase())) {
    n++;
  }
  return format(n);
}
