import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hero_of_the_assaignments/app_colors.dart';
import 'package:hero_of_the_assaignments/course_store.dart';
import 'package:hero_of_the_assaignments/main.dart';
import 'package:hero_of_the_assaignments/models.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('hero stages change every five levels and stop at stage five', () {
    final store = CourseStore();
    for (final (xp, expectedStage) in [
      (0, 1),
      (20, 1),
      (25, 2),
      (50, 3),
      (75, 4),
      (100, 5),
      (150, 5),
    ]) {
      store.courses = [
        Course(
          name: 'Dungeon',
          quests: List.generate(
            xp,
            (_) =>
                const Quest(name: 'Mob', type: QuestType.mob, completed: true),
          ),
        ),
      ];
      expect(store.heroStage, expectedStage, reason: '$xp XP');
    }
    store.dispose();
  });

  test('dungeon rewards round up and old saved dungeons stay active', () {
    final oldCourse = Course.fromJson({
      'name': 'Old dungeon',
      'quests': [
        {'name': 'Done', 'type': 'mob', 'completed': true},
        {'name': 'Unfinished', 'type': 'boss', 'completed': false},
      ],
    });
    expect(oldCourse.completed, isFalse);
    expect(oldCourse.completionBonus, 2);
    expect(oldCourse.completionPenalty, 2);
    final store = CourseStore();
    store.courses = [
      Course(name: oldCourse.name, quests: oldCourse.quests, completed: true),
    ];
    expect(store.totalXp, 1);
    store.dispose();
  });

  test('a deadline closes a dungeon while the app is running', () async {
    final store = CourseStore();
    await store.load();
    final deadline = DateTime.now().add(const Duration(milliseconds: 600));
    final saved = await store.save([
      Course(
        name: 'Timed dungeon',
        deadline: deadline,
        quests: [const Quest(name: 'Boss', type: QuestType.boss)],
      ),
    ]);
    expect(saved, isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    expect(store.courses.single.expired, isTrue);
    expect(store.courses.single.completed, isTrue);
    expect(store.totalXp, -2);
    final preferences = await SharedPreferences.getInstance();
    final stored =
        jsonDecode(preferences.getString(CourseStore.storageKey)!) as List;
    expect(stored.single['expired'], isTrue);
    store.dispose();
  });

  testWidgets('expired deadlines stay locked after loading', (tester) async {
    final past = DateTime.now().subtract(const Duration(minutes: 1));
    final courses = [
      Course(
        name: 'Closed dungeon',
        deadline: past,
        quests: [
          const Quest(name: 'Done', type: QuestType.mob, completed: true),
          const Quest(name: 'Missed', type: QuestType.miniboss),
        ],
      ),
      Course(
        name: 'Open dungeon',
        quests: [
          Quest(name: 'Expired quest', type: QuestType.boss, deadline: past),
        ],
      ),
    ];
    SharedPreferences.setMockInitialValues({
      CourseStore.storageKey: jsonEncode(
        courses.map((c) => c.toJson()).toList(),
      ),
    });
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    final home = tester.widget<Scaffold>(find.byType(Scaffold).first);
    expect(home.backgroundColor, mainBackground);
    expect(find.text('2 XP total · 2 / 5 XP to next level'), findsOneWidget);
    await tester.tap(find.text('Closed dungeon'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Scaffold>(find.byType(Scaffold).last).backgroundColor,
      dungeonBackground,
    );
    expect(find.text('Dungeon closed'), findsOneWidget);
    expect(find.text('Reopen dungeon'), findsNothing);
    expect(
      find.text('Deadline passed. This dungeon cannot be reopened.'),
      findsOneWidget,
    );
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open dungeon'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Deadline passed'), findsOneWidget);
    expect(
      tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).onChanged,
      isNull,
    );
    expect(find.byTooltip('Edit deadline for Expired quest'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    final preferences = await SharedPreferences.getInstance();
    final stored =
        jsonDecode(preferences.getString(CourseStore.storageKey)!) as List;
    expect(stored[0]['expired'], isTrue);
    expect(stored[1]['quests'][0]['expired'], isTrue);
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    expect(find.text('2 XP total · 2 / 5 XP to next level'), findsOneWidget);
  });

  testWidgets('future dungeon and quest deadlines can be removed', (
    tester,
  ) async {
    final future = DateTime.now().add(const Duration(days: 3));
    final course = Course(
      name: 'Timed',
      deadline: future,
      quests: [Quest(name: 'Quest', type: QuestType.mob, deadline: future)],
    );
    SharedPreferences.setMockInitialValues({
      CourseStore.storageKey: jsonEncode([course.toJson()]),
    });
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Timed'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit dungeon deadline'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove deadline'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit deadline for Quest'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove deadline'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final preferences = await SharedPreferences.getInstance();
    final stored =
        jsonDecode(preferences.getString(CourseStore.storageKey)!) as List;
    expect(stored.single.containsKey('deadline'), isFalse);
    expect(stored.single['quests'][0].containsKey('deadline'), isFalse);
  });

  testWidgets('a dungeon can be created with a date and time', (tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add dungeon'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Deadline dungeon');
    await tester.tap(find.text('Set deadline'));
    await tester.pumpAndSettle();
    final today = DateTime.now();
    final tomorrow = DateTime(today.year, today.month, today.day + 1);
    if (tomorrow.month != today.month) {
      await tester.tap(find.byTooltip('Next month'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('${tomorrow.day}').last);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Due:'), findsOneWidget);
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    final preferences = await SharedPreferences.getInstance();
    final stored =
        jsonDecode(preferences.getString(CourseStore.storageKey)!) as List;
    final deadline = DateTime.parse(stored.single['deadline'] as String)
        .toLocal();
    expect(deadline.year, tomorrow.year);
    expect(deadline.month, tomorrow.month);
    expect(deadline.day, tomorrow.day);
  });

  testWidgets('early completion locks quests and reopening reverses XP', (
    tester,
  ) async {
    final course = Course(
      name: 'Dungeon',
      quests: [const Quest(name: 'Final', type: QuestType.boss)],
    );
    SharedPreferences.setMockInitialValues({
      CourseStore.storageKey: jsonEncode([course.toJson()]),
    });
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dungeon'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('About quest types'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Mob: a normal assignment'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Complete dungeon'));
    await tester.pumpAndSettle();
    expect(find.text('Darn, not everything was completed 😞'), findsOneWidget);
    expect(
      find.textContaining('Unfinished quest penalty: -2 XP'),
      findsOneWidget,
    );
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Add quest'), findsOneWidget);
    await tester.tap(find.text('Complete dungeon'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Complete'));
    await tester.pumpAndSettle();
    expect(find.text('Reopen dungeon'), findsOneWidget);
    expect(find.text('Add quest'), findsNothing);
    expect(
      tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).onChanged,
      isNull,
    );
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Level 1'), findsOneWidget);
    expect(find.text('-2 XP total · 0 / 5 XP to next level'), findsOneWidget);
    expect(find.textContaining('Dungeon completed ·'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    expect(find.text('-2 XP total · 0 / 5 XP to next level'), findsOneWidget);
    await tester.tap(find.text('Dungeon'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reopen dungeon'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Final'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Complete dungeon'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Bonus: +5 XP'), findsOneWidget);
    await tester.tap(find.text('Complete'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('8 XP total · 3 / 5 XP to next level'), findsOneWidget);
    await tester.tap(find.text('Dungeon'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reopen dungeon'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('3 XP total · 3 / 5 XP to next level'), findsOneWidget);
  });

  testWidgets('creates and completes a quest and restores it after restart', (
    tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    expect(find.text('Hero stage 1'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Level 1')).dy,
      greaterThan(tester.getTopLeft(find.text('Hero stage 1')).dy),
    );
    expect(
      find.text('No dungeons yet. Add your first dungeon!'),
      findsOneWidget,
    );

    await tester.tap(find.text('Add dungeon'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Mobile development');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mobile development'));
    await tester.pumpAndSettle();

    for (final type in QuestType.values) {
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Image &&
              widget.image is AssetImage &&
              (widget.image as AssetImage).assetName == type.image,
        ),
        findsOneWidget,
      );
    }

    expect(
      find.text('No quests yet. Add your first assignment!'),
      findsOneWidget,
    );
    await tester.tap(find.text('Add quest'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Final project');
    await tester.tap(find.byType(DropdownButtonFormField<QuestType>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Boss').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Boss · 3 XP'), findsOneWidget);
    expect(find.text('Boss: 1'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Image &&
            widget.image is AssetImage &&
            (widget.image as AssetImage).assetName == QuestType.boss.image,
      ),
      findsNWidgets(2),
    );

    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();
    expect(find.text('1 / 1 quests completed'), findsOneWidget);
    expect(find.text('Final project'), findsNothing);
    expect(find.text('Boss: 0'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.textContaining('1 / 1 quests completed'), findsOneWidget);
    expect(find.text('3 XP total · 3 / 5 XP to next level'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mobile development'));
    await tester.pumpAndSettle();
    expect(find.text('Final project'), findsNothing);
    await tester.tap(find.text('Completed quests (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Final project'), findsOneWidget);
    expect(find.textContaining('Boss · 3 XP'), findsOneWidget);
    expect(
      tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
      isTrue,
    );
  });

  testWidgets('XP adds across courses, levels up, and decreases on undo', (
    tester,
  ) async {
    final courses = [
      Course(
        name: 'Course one',
        quests: [
          Quest(name: 'Done mob', type: QuestType.mob, completed: true),
          Quest(name: 'Mid test', type: QuestType.miniboss),
          Quest(name: 'Final', type: QuestType.boss),
        ],
      ),
      Course(
        name: 'Course two',
        quests: [
          Quest(name: 'Done boss', type: QuestType.boss, completed: true),
        ],
      ),
    ];
    SharedPreferences.setMockInitialValues({
      CourseStore.storageKey: jsonEncode(
        courses.map((c) => c.toJson()).toList(),
      ),
    });
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    expect(find.text('Level 1'), findsOneWidget);
    expect(find.text('4 XP total · 4 / 5 XP to next level'), findsOneWidget);
    await tester.tap(find.text('Course one'));
    await tester.pumpAndSettle();
    expect(find.text('Done mob'), findsNothing);
    expect(find.text('Mob: 0'), findsOneWidget);
    expect(find.text('Miniboss: 1'), findsOneWidget);
    expect(find.text('Boss: 1'), findsOneWidget);
    await tester.tap(find.text('Mid test'));
    await tester.pumpAndSettle();
    expect(find.text('Mid test'), findsNothing);
    expect(find.text('Final'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Level 2'), findsOneWidget);
    expect(find.text('6 XP total · 1 / 5 XP to next level'), findsOneWidget);

    await tester.tap(find.text('Course one'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Completed quests (2)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mid test'));
    await tester.pumpAndSettle();
    expect(find.text('Mid test'), findsOneWidget);
    expect(find.text('Miniboss: 1'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Level 1'), findsOneWidget);
    expect(find.text('4 XP total · 4 / 5 XP to next level'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    expect(find.text('4 XP total · 4 / 5 XP to next level'), findsOneWidget);
  });

  testWidgets('exactly 5 XP reaches level 2', (tester) async {
    final course = Course(
      name: 'Course',
      quests: [
        Quest(name: 'Mid test', type: QuestType.miniboss, completed: true),
        Quest(name: 'Final', type: QuestType.boss, completed: true),
      ],
    );
    SharedPreferences.setMockInitialValues({
      CourseStore.storageKey: jsonEncode([course.toJson()]),
    });
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    expect(find.text('Level 2'), findsOneWidget);
    expect(find.text('5 XP total · 0 / 5 XP to next level'), findsOneWidget);
  });

  testWidgets('hero drawing changes at level 6 and reverts on undo', (
    tester,
  ) async {
    final course = Course(
      name: 'Dungeon',
      quests: [
        ...List.generate(
          24,
          (index) =>
              Quest(name: 'Done $index', type: QuestType.mob, completed: true),
        ),
        const Quest(name: 'Last mob', type: QuestType.mob),
      ],
    );
    SharedPreferences.setMockInitialValues({
      CourseStore.storageKey: jsonEncode([course.toJson()]),
    });

    Finder heroImage(String asset) => find.byWidgetPredicate(
      (widget) =>
          widget is Image &&
          widget.image is AssetImage &&
          (widget.image as AssetImage).assetName == asset,
    );

    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    expect(heroImage('assets/hero/stage_1.png'), findsOneWidget);
    await tester.tap(find.text('Dungeon'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Last mob'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Level 6'), findsOneWidget);
    expect(heroImage('assets/hero/stage_2.png'), findsOneWidget);

    await tester.tap(find.text('Dungeon'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Completed quests (25)'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Last mob'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Last mob'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Level 5'), findsOneWidget);
    expect(heroImage('assets/hero/stage_1.png'), findsOneWidget);
  });

  testWidgets('rejects empty course and quest names', (tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add dungeon'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a name'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Course');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Course'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add quest'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '   ');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a name'), findsOneWidget);
  });

  testWidgets('shows an error instead of overwriting unreadable data', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      CourseStore.storageKey: 'not json',
    });
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    expect(
      find.text('Could not load saved dungeons. Please try again.'),
      findsOneWidget,
    );
    expect(find.text('Add dungeon'), findsNothing);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString(CourseStore.storageKey), 'not json');
  });
}
