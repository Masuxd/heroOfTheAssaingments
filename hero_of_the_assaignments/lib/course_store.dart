import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

class CourseStore extends ChangeNotifier {
  static const storageKey = 'courses';
  static const xpPerLevel = 5;
  List<Course> courses = [];
  bool loading = true;
  bool saving = false;
  String? loadError;
  String? deadlineError;
  Timer? _deadlineTimer;
  bool _disposed = false;

  bool get busy => saving || deadlineError != null;

  bool _isDue(DateTime? deadline, bool expired, DateTime now) =>
      !expired && deadline != null && !deadline.isAfter(now);

  bool _hasDue(List<Course> values, DateTime now) => values.any(
    (course) =>
        _isDue(course.deadline, course.expired, now) ||
        course.quests.any(
          (quest) => _isDue(quest.deadline, quest.expired, now),
        ),
  );

  List<Course> _expire(List<Course> values, DateTime now) => values.map((
    course,
  ) {
    final expired = _isDue(course.deadline, course.expired, now);
    return course.copyWith(
      expired: course.expired || expired,
      completed: course.completed || expired,
      quests: course.quests.map((quest) {
        return quest.copyWith(
          expired: quest.expired || _isDue(quest.deadline, quest.expired, now),
        );
      }).toList(),
    );
  }).toList();

  Future<bool> _write(List<Course> values) async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.setString(
      storageKey,
      jsonEncode(values.map((course) => course.toJson()).toList()),
    );
  }

  void _scheduleDeadlines() {
    _deadlineTimer?.cancel();
    if (_disposed || deadlineError != null || loadError != null) return;
    DateTime? next;
    for (final course in courses) {
      final dates = [
        if (!course.expired && course.deadline != null) course.deadline!,
        for (final quest in course.quests)
          if (!quest.expired && quest.deadline != null) quest.deadline!,
      ];
      for (final date in dates) {
        if (next == null || date.isBefore(next)) next = date;
      }
    }
    if (next != null) {
      final delay = next.difference(DateTime.now());
      _deadlineTimer = Timer(
        delay.isNegative ? Duration.zero : delay,
        refreshDeadlines,
      );
    }
  }

  Future<void> refreshDeadlines() async {
    if (_disposed || loading || saving || loadError != null) return;
    final now = DateTime.now();
    if (!_hasDue(courses, now)) {
      deadlineError = null;
      _scheduleDeadlines();
      notifyListeners();
      return;
    }
    saving = true;
    deadlineError = null;
    notifyListeners();
    try {
      final updated = _expire(courses, now);
      if (!await _write(updated)) {
        throw const FormatException('Could not save expired deadlines');
      }
      courses = updated;
    } on Exception {
      deadlineError =
          'Could not save deadline changes. Retry before continuing.';
    } finally {
      saving = false;
      if (!_disposed) {
        _scheduleDeadlines();
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _deadlineTimer?.cancel();
    super.dispose();
  }

  int get totalXp => courses.fold(
    0,
    (total, course) =>
        total +
        course.completedXp +
        (course.completed
            ? course.completionBonus - course.completionPenalty
            : 0),
  );

  int get level => totalXp < 0 ? 1 : totalXp ~/ xpPerLevel + 1;
  int get levelProgress => totalXp < 0 ? 0 : totalXp % xpPerLevel;
  int get heroStage => ((level - 1) ~/ 5 + 1).clamp(1, 5);

  Future<void> load() async {
    loading = true;
    loadError = null;
    notifyListeners();
    try {
      final preferences = await SharedPreferences.getInstance();
      final saved = preferences.getString(storageKey);
      if (saved != null) {
        final decoded = jsonDecode(saved);
        if (decoded is! List) {
          throw const FormatException('Invalid course list');
        }
        courses = decoded.map((value) {
          if (value is! Map<String, dynamic>) {
            throw const FormatException('Invalid course data');
          }
          return Course.fromJson(value);
        }).toList();
      } else {
        courses = [];
      }
      if (_hasDue(courses, DateTime.now())) {
        final updated = _expire(courses, DateTime.now());
        if (!await _write(updated)) {
          throw const FormatException('Could not save expired deadlines');
        }
        courses = updated;
      }
    } on Exception {
      loadError = 'Could not load saved dungeons. Please try again.';
    } on TypeError {
      loadError = 'Could not load saved dungeons. Please try again.';
    }
    loading = false;
    if (!_disposed) {
      _scheduleDeadlines();
      notifyListeners();
    }
  }

  Future<bool> save(List<Course> updated) async {
    if (busy || loading || loadError != null) return false;
    if (_hasDue(courses, DateTime.now())) {
      await refreshDeadlines();
      return false;
    }
    if (_hasDue(updated, DateTime.now())) return false;
    saving = true;
    notifyListeners();
    try {
      final saved = await _write(updated);
      if (!saved) return false;
      courses = updated;
      return true;
    } on Exception {
      return false;
    } finally {
      saving = false;
      if (!_disposed) {
        _scheduleDeadlines();
        notifyListeners();
      }
    }
  }
}
