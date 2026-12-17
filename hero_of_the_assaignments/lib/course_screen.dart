import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'course_store.dart';
import 'dialogs.dart';
import 'models.dart';

class CourseScreen extends StatelessWidget {
  const CourseScreen({super.key, required this.store, required this.index});
  final CourseStore store;
  final int index;

  Future<void> addQuest(BuildContext context) async {
    final result = await showDialog<Quest>(
      context: context,
      builder: (_) => const QuestDialog(),
    );
    if (result == null || !context.mounted) return;
    final course = store.courses[index];
    if (course.completed || course.expired) {
      showSaveError(context);
      return;
    }
    final updated = [...store.courses];
    updated[index] = course.copyWith(quests: [...course.quests, result]);
    final saved = await store.save(updated);
    if (!saved && context.mounted) showSaveError(context);
  }

  Future<void> toggleQuest(
    BuildContext context,
    int questIndex,
    bool value,
  ) async {
    final course = store.courses[index];
    final quests = [...course.quests];
    final quest = quests[questIndex];
    if (course.completed || course.expired || quest.expired) return;
    quests[questIndex] = quest.copyWith(completed: value);
    final updated = [...store.courses];
    updated[index] = course.copyWith(quests: quests);
    final saved = await store.save(updated);
    if (!saved && context.mounted) showSaveError(context);
  }

  Future<void> toggleDungeon(BuildContext context) async {
    final course = store.courses[index];
    if (course.expired) return;
    if (!course.completed) {
      final hasUnfinished = course.quests.any((quest) => !quest.completed);
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(
            hasUnfinished
                ? 'Darn, not everything was completed 😞'
                : 'Complete dungeon?',
          ),
          content: Text(
            'Bonus: +${course.completionBonus} XP\n'
            'Unfinished quest penalty: -${course.completionPenalty} XP\n\n'
            'Quests will be locked until you reopen the dungeon.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Complete'),
            ),
          ],
        ),
      );
      if (confirmed != true || !context.mounted) return;
    }

    if (store.courses[index] != course) {
      showSaveError(context);
      return;
    }
    final updated = [...store.courses];
    updated[index] = course.copyWith(completed: !course.completed);
    final saved = await store.save(updated);
    if (!saved && context.mounted) showSaveError(context);
  }

  Future<void> editDeadline(BuildContext context, {int? questIndex}) async {
    final course = store.courses[index];
    final quest = questIndex == null ? null : course.quests[questIndex];
    if (course.expired ||
        (quest != null && (course.completed || quest.expired))) {
      return;
    }
    final result = await showDialog<({DateTime? deadline})>(
      context: context,
      builder: (_) => DeadlineDialog(
        deadline: quest?.deadline ?? (quest == null ? course.deadline : null),
      ),
    );
    if (result == null || !context.mounted) return;
    if (store.courses[index] != course) {
      showSaveError(context);
      return;
    }
    final updated = [...store.courses];
    if (quest == null) {
      updated[index] = course.copyWith(
        deadline: result.deadline,
        clearDeadline: result.deadline == null,
      );
    } else {
      final quests = [...course.quests];
      quests[questIndex!] = quest.copyWith(
        deadline: result.deadline,
        clearDeadline: result.deadline == null,
      );
      updated[index] = course.copyWith(quests: quests);
    }
    final saved = await store.save(updated);
    if (!saved && context.mounted) showSaveError(context);
  }

  void showQuestHelp(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Quest types'),
        content: const Text(
          'Mob: a normal assignment (1 XP).\n\n'
          'Miniboss: a small test (2 XP).\n\n'
          'Boss: a final assignment or test (3 XP).',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final course = store.courses[index];
        final completed = course.quests.where((q) => q.completed).length;
        final activeQuests = course.quests.indexed
            .where((entry) => !entry.$2.completed)
            .toList();
        final completedQuests = course.quests.indexed
            .where((entry) => entry.$2.completed)
            .toList();
        Widget questTile((int, Quest) entry) {
          final (questIndex, quest) = entry;
          return CheckboxListTile(
            secondary: Container(
              color: buttonColor,
              child: Image.asset(
                quest.type.image,
                width: 40,
                height: 40,
                excludeFromSemantics: true,
              ),
            ),
            title: Row(
              children: [
                Expanded(child: Text(quest.name)),
                if (!course.completed && !quest.expired)
                  IconButton(
                    tooltip: 'Edit deadline for ${quest.name}',
                    onPressed: store.busy
                        ? null
                        : () => editDeadline(context, questIndex: questIndex),
                    icon: const Icon(Icons.event),
                  ),
              ],
            ),
            subtitle: Text(
              '${quest.type.label} · ${quest.type.xp} XP\n'
              '${quest.expired ? 'Deadline passed' : deadlineLabel(context, quest.deadline)}',
            ),
            value: quest.completed,
            onChanged: store.busy || course.completed || quest.expired
                ? null
                : (value) => toggleQuest(context, questIndex, value ?? false),
          );
        }

        return Scaffold(
          backgroundColor: dungeonBackground,
          appBar: AppBar(
            backgroundColor: dungeonBackground,
            title: Text(course.name),
            actions: [
              if (!course.expired)
                IconButton(
                  tooltip: 'Edit dungeon deadline',
                  onPressed: store.busy ? null : () => editDeadline(context),
                  icon: const Icon(Icons.event),
                ),
              IconButton(
                tooltip: 'About quest types',
                onPressed: () => showQuestHelp(context),
                icon: const Icon(Icons.info_outline),
              ),
            ],
          ),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (store.deadlineError != null)
                DeadlineErrorBanner(store: store),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$completed / ${course.quests.length} quests completed',
                    ),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: course.quests.isEmpty
                          ? 0
                          : completed / course.quests.length,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: QuestType.values.map((type) {
                        final remaining = activeQuests
                            .where((entry) => entry.$2.type == type)
                            .length;
                        return Expanded(
                          child: Column(
                            children: [
                              Container(
                                decoration: BoxDecoration(
                                  color: buttonColor,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Image.asset(
                                  type.image,
                                  width: 56,
                                  height: 56,
                                  excludeFromSemantics: true,
                                ),
                              ),
                              Text(
                                '${type.label}: $remaining',
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.only(bottom: 80),
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        course.expired
                            ? 'Deadline passed. This dungeon cannot be reopened.'
                            : deadlineLabel(context, course.deadline),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: OutlinedButton.icon(
                        onPressed: store.busy || course.expired
                            ? null
                            : () => toggleDungeon(context),
                        icon: Icon(
                          course.completed ? Icons.lock_open : Icons.check,
                        ),
                        label: Text(
                          course.expired
                              ? 'Dungeon closed'
                              : course.completed
                              ? 'Reopen dungeon'
                              : 'Complete dungeon',
                        ),
                      ),
                    ),
                    if (course.completed && !course.expired)
                      const Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          'Dungeon completed. Reopen it to change quests.',
                        ),
                      ),
                    if (course.quests.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(
                          child: Text(
                            'No quests yet. Add your first assignment!',
                          ),
                        ),
                      )
                    else if (activeQuests.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(child: Text('No active quests.')),
                      )
                    else
                      ...activeQuests.map(questTile),
                    if (completedQuests.isNotEmpty)
                      ExpansionTile(
                        title: Text('Completed quests ($completed)'),
                        subtitle: Text(
                          course.completed
                              ? 'Reopen the dungeon to undo completion'
                              : 'Open to view or undo eligible quests',
                        ),
                        children: completedQuests.map(questTile).toList(),
                      ),
                  ],
                ),
              ),
            ],
          ),
          floatingActionButton: course.completed
              ? null
              : FloatingActionButton.extended(
                  onPressed: store.busy ? null : () => addQuest(context),
                  icon: const Icon(Icons.add),
                  label: const Text('Add quest'),
                ),
        );
      },
    );
  }
}
