import 'package:material_ui/material_ui.dart';

import 'course_store.dart';
import 'models.dart';

Future<Course?> askForName(BuildContext context, String title) {
  return showDialog<Course>(
    context: context,
    builder: (context) => NameDialog(title: title),
  );
}

class NameDialog extends StatefulWidget {
  const NameDialog({super.key, required this.title});
  final String title;

  @override
  State<NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<NameDialog> {
  final controller = TextEditingController();
  bool invalid = false;
  DateTime? deadline;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void submit() {
    final name = controller.text.trim();
    if (name.isEmpty) {
      setState(() => invalid = true);
      return;
    }
    if (deadline != null && !deadline!.isAfter(DateTime.now())) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Choose a future deadline.')),
      );
      return;
    }
    Navigator.pop(context, Course(name: name, deadline: deadline));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: controller,
              autofocus: true,
              maxLength: 100,
              decoration: InputDecoration(
                labelText: 'Name',
                errorText: invalid ? 'Enter a name' : null,
              ),
              onSubmitted: (_) => submit(),
            ),
            DeadlineField(
              deadline: deadline,
              onChanged: (value) => setState(() => deadline = value),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: submit, child: const Text('Add')),
      ],
    );
  }
}

String deadlineLabel(BuildContext context, DateTime? deadline) {
  if (deadline == null) return 'No deadline';
  final local = deadline.toLocal();
  final date = MaterialLocalizations.of(context).formatMediumDate(local);
  final time = MaterialLocalizations.of(context)
      .formatTimeOfDay(TimeOfDay.fromDateTime(local));
  return 'Due: $date $time';
}

class DeadlineField extends StatelessWidget {
  const DeadlineField({
    super.key,
    required this.deadline,
    required this.onChanged,
  });
  final DateTime? deadline;
  final ValueChanged<DateTime?> onChanged;

  Future<void> pick(BuildContext context) async {
    final now = DateTime.now();
    final initial = deadline != null && deadline!.isAfter(now)
        ? deadline!.toLocal()
        : now;
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 10),
    );
    if (date == null || !context.mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null || !context.mounted) return;
    final value = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    if (!value.isAfter(DateTime.now())) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Choose a future deadline.')),
      );
      return;
    }
    onChanged(value);
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(deadlineLabel(context, deadline)),
      Wrap(
        alignment: WrapAlignment.center,
        children: [
          TextButton(
            onPressed: () => pick(context),
            child: Text(deadline == null ? 'Set deadline' : 'Change deadline'),
          ),
          if (deadline != null)
            TextButton(
              onPressed: () => onChanged(null),
              child: const Text('Remove deadline'),
            ),
        ],
      ),
    ],
  );
}

class DeadlineDialog extends StatefulWidget {
  const DeadlineDialog({super.key, required this.deadline});
  final DateTime? deadline;

  @override
  State<DeadlineDialog> createState() => _DeadlineDialogState();
}

class _DeadlineDialogState extends State<DeadlineDialog> {
  late DateTime? deadline = widget.deadline;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Edit deadline'),
    content: DeadlineField(
      deadline: deadline,
      onChanged: (value) => setState(() => deadline = value),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          if (deadline != null && !deadline!.isAfter(DateTime.now())) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Choose a future deadline.')),
            );
            return;
          }
          Navigator.pop(context, (deadline: deadline));
        },
        child: const Text('Save'),
      ),
    ],
  );
}

void showSaveError(BuildContext context) {
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(
      content: Text(
        'Could not save changes. A deadline may have passed; please try again.',
      ),
    ),
  );
}

class DeadlineErrorBanner extends StatelessWidget {
  const DeadlineErrorBanner({super.key, required this.store});
  final CourseStore store;

  @override
  Widget build(BuildContext context) => MaterialBanner(
    content: Text(store.deadlineError!),
    actions: [
      TextButton(onPressed: store.refreshDeadlines, child: const Text('Retry')),
    ],
  );
}

class QuestDialog extends StatefulWidget {
  const QuestDialog({super.key});

  @override
  State<QuestDialog> createState() => _QuestDialogState();
}

class _QuestDialogState extends State<QuestDialog> {
  final controller = TextEditingController();
  QuestType type = QuestType.mob;
  bool invalid = false;
  DateTime? deadline;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add quest'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: controller,
              autofocus: true,
              maxLength: 100,
              decoration: InputDecoration(
                labelText: 'Assignment name',
                errorText: invalid ? 'Enter a name' : null,
              ),
            ),
            DropdownButtonFormField<QuestType>(
              initialValue: type,
              decoration: const InputDecoration(labelText: 'Quest type'),
              items: QuestType.values
                  .map(
                    (type) =>
                        DropdownMenuItem(value: type, child: Text(type.label)),
                  )
                  .toList(),
              onChanged: (value) {
                if (value != null) setState(() => type = value);
              },
            ),
            DeadlineField(
              deadline: deadline,
              onChanged: (value) => setState(() => deadline = value),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final name = controller.text.trim();
            if (name.isEmpty) {
              setState(() => invalid = true);
              return;
            }
            if (deadline != null && !deadline!.isAfter(DateTime.now())) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Choose a future deadline.')),
              );
              return;
            }
            Navigator.pop(
              context,
              Quest(name: name, type: type, deadline: deadline),
            );
          },
          child: const Text('Add'),
        ),
      ],
    );
  }
}
