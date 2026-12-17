import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'course_store.dart';
import 'courses_screen.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  final CourseStore store = CourseStore();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    store.load();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) store.refreshDeadlines();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Hero of the Assignments',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: mainBackground,
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: buttonColor,
            foregroundColor: buttonTextColor,
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            backgroundColor: buttonColor,
            foregroundColor: buttonTextColor,
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            backgroundColor: buttonColor,
            foregroundColor: buttonTextColor,
          ),
        ),
        iconButtonTheme: IconButtonThemeData(
          style: IconButton.styleFrom(
            backgroundColor: buttonColor,
            foregroundColor: buttonTextColor,
          ),
        ),
        floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: buttonColor,
          foregroundColor: buttonTextColor,
        ),
      ),
      home: CoursesScreen(store: store),
    );
  }
}
