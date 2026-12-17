enum QuestType {
  mob('Mob', 'assets/enemies/mob.png', 1),
  miniboss('Miniboss', 'assets/enemies/miniboss.png', 2),
  boss('Boss', 'assets/enemies/boss.png', 3);

  const QuestType(this.label, this.image, this.xp);
  final String label;
  final String image;
  final int xp;
}

DateTime? readDeadline(Map<String, dynamic> json) {
  final value = json['deadline'];
  if (value == null) return null;
  if (value is! String) throw const FormatException('Invalid deadline');
  final deadline = DateTime.tryParse(value);
  if (deadline == null) throw const FormatException('Invalid deadline');
  return deadline;
}

class Quest {
  const Quest({
    required this.name,
    required this.type,
    this.completed = false,
    this.deadline,
    this.expired = false,
  });

  final String name;
  final QuestType type;
  final bool completed;
  final DateTime? deadline;
  final bool expired;

  Quest copyWith({
    bool? completed,
    DateTime? deadline,
    bool clearDeadline = false,
    bool? expired,
  }) => Quest(
    name: name,
    type: type,
    completed: completed ?? this.completed,
    deadline: clearDeadline ? null : deadline ?? this.deadline,
    expired: expired ?? this.expired,
  );

  Map<String, Object> toJson() => {
    'name': name,
    'type': type.name,
    'completed': completed,
    if (deadline != null) 'deadline': deadline!.toUtc().toIso8601String(),
    'expired': expired,
  };

  factory Quest.fromJson(Map<String, dynamic> json) {
    final name = json['name'];
    final type = json['type'];
    final completed = json['completed'];
    final expired = json.containsKey('expired') ? json['expired'] : false;
    if (name is! String ||
        type is! String ||
        completed is! bool ||
        expired is! bool) {
      throw const FormatException('Invalid quest data');
    }
    return Quest(
      name: name,
      type: QuestType.values.firstWhere(
        (value) => value.name == type,
        orElse: () => throw const FormatException('Invalid quest type'),
      ),
      completed: completed,
      deadline: readDeadline(json),
      expired: expired,
    );
  }
}

class Course {
  const Course({
    required this.name,
    this.quests = const [],
    this.completed = false,
    this.deadline,
    this.expired = false,
  });

  final String name;
  final List<Quest> quests;
  final bool completed;
  final DateTime? deadline;
  final bool expired;

  Course copyWith({
    List<Quest>? quests,
    bool? completed,
    DateTime? deadline,
    bool clearDeadline = false,
    bool? expired,
  }) => Course(
    name: name,
    quests: quests ?? this.quests,
    completed: completed ?? this.completed,
    deadline: clearDeadline ? null : deadline ?? this.deadline,
    expired: expired ?? this.expired,
  );

  int get completedXp => quests
      .where((quest) => quest.completed)
      .fold(0, (total, quest) => total + quest.type.xp);
  int get unfinishedXp => quests
      .where((quest) => !quest.completed)
      .fold(0, (total, quest) => total + quest.type.xp);
  int get completionBonus => (completedXp * 3 + 1) ~/ 2;
  int get completionPenalty => (unfinishedXp + 1) ~/ 2;

  Map<String, Object> toJson() => {
    'name': name,
    'quests': quests.map((quest) => quest.toJson()).toList(),
    'completed': completed,
    if (deadline != null) 'deadline': deadline!.toUtc().toIso8601String(),
    'expired': expired,
  };

  factory Course.fromJson(Map<String, dynamic> json) {
    final name = json['name'];
    final quests = json['quests'];
    final completed = json.containsKey('completed') ? json['completed'] : false;
    final expired = json.containsKey('expired') ? json['expired'] : false;
    if (name is! String ||
        quests is! List ||
        completed is! bool ||
        expired is! bool) {
      throw const FormatException('Invalid course data');
    }
    return Course(
      name: name,
      quests: quests.map((value) {
        if (value is! Map<String, dynamic>) {
          throw const FormatException('Invalid quest data');
        }
        return Quest.fromJson(value);
      }).toList(),
      completed: completed,
      deadline: readDeadline(json),
      expired: expired,
    );
  }
}
