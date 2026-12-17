import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'course_screen.dart';
import 'course_store.dart';
import 'dialogs.dart';

class CoursesScreen extends StatelessWidget {
  const CoursesScreen({super.key, required this.store});
  final CourseStore store;

  Future<void> addCourse(BuildContext context) async {
    final course = await askForName(context, 'Add dungeon');
    if (course == null || !context.mounted) return;
    final saved = await store.save([...store.courses, course]);
    if (!saved && context.mounted) showSaveError(context);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) => Scaffold(
        backgroundColor: mainBackground,
        appBar: AppBar(
          backgroundColor: mainBackground,
          title: const Text('Your dungeons'),
        ),
        body: store.loading
            ? const Center(child: CircularProgressIndicator())
            : store.loadError != null
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(store.loadError!),
                    TextButton(
                      onPressed: store.load,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              )
            : Column(
                children: [
                  if (store.deadlineError != null)
                    DeadlineErrorBanner(store: store),
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            color: buttonColor,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Image.asset(
                            'assets/hero/stage_${store.heroStage}.png',
                            width: 120,
                            height: 120,
                            semanticLabel: 'Hero stage ${store.heroStage}',
                          ),
                        ),
                        Text('Hero stage ${store.heroStage}'),
                      ],
                    ),
                  ),
                  Expanded(
                    child: store.courses.isEmpty
                        ? const Center(
                            child: Text(
                              'No dungeons yet. Add your first dungeon!',
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.only(bottom: 80),
                            itemCount: store.courses.length,
                            itemBuilder: (context, index) {
                              final course = store.courses[index];
                              final completed = course.quests
                                  .where((q) => q.completed)
                                  .length;
                              return Card(
                                child: ListTile(
                                  leading: const Icon(Icons.menu_book),
                                  title: Text(course.name),
                                  subtitle: Text(
                                    '${course.completed ? 'Dungeon completed · ' : ''}'
                                    '$completed / ${course.quests.length} quests completed\n'
                                    '${course.expired ? 'Deadline passed' : deadlineLabel(context, course.deadline)}',
                                  ),
                                  trailing: const Icon(Icons.chevron_right),
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute<void>(
                                      builder: (_) => CourseScreen(
                                        store: store,
                                        index: index,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
        bottomNavigationBar: store.loading || store.loadError != null
            ? null
            : SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Level ${store.level}',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      Text(
                        '${store.totalXp} XP total · '
                        '${store.levelProgress} / '
                        '${CourseStore.xpPerLevel} XP to next level',
                      ),
                      const SizedBox(height: 8),
                      LinearProgressIndicator(
                        value: store.levelProgress / CourseStore.xpPerLevel,
                      ),
                    ],
                  ),
                ),
              ),
        floatingActionButton: store.loading || store.loadError != null
            ? null
            : FloatingActionButton.extended(
                onPressed: store.busy ? null : () => addCourse(context),
                icon: const Icon(Icons.add),
                label: const Text('Add dungeon'),
              ),
      ),
    );
  }
}
