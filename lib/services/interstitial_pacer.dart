/// Decides when a finished task may be followed by a full-screen ad.
class InterstitialPacer {
  final int tasksPerAd;
  final Duration minGap;
  final DateTime Function() now;

  /// Tasks finished since the last full-screen ad.
  int tasks;
  DateTime? _lastShown;

  InterstitialPacer({
    required this.tasksPerAd,
    required this.minGap,
    this.tasks = 0,
    this.now = DateTime.now,
  });

  /// Records a finished task. A [major] one, such as an export, counts as a
  /// whole round.
  void completed({bool major = false}) {
    tasks += major ? tasksPerAd : 1;
    if (tasks > tasksPerAd) tasks = tasksPerAd;
  }

  bool get isDue {
    final last = _lastShown;
    return tasks >= tasksPerAd &&
        (last == null || now().difference(last) >= minGap);
  }

  void shown() {
    tasks = 0;
    _lastShown = now();
  }
}
