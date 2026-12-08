import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/book_repository.dart';
import 'data/book_store.dart';
import 'ui/app_scope.dart';
import 'ui/home_screen.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // A device that will not give the app storage still grades rolls; the
  // home screen says nothing will be kept.
  BookRepository repository;
  try {
    repository = BookRepository(await SharedPreferences.getInstance());
  } on Exception {
    repository = BookRepository.unavailable();
  }
  final initial = await repository.load();
  runApp(FabricInspectionApp(store: BookStore(repository, initial)));
}

class FabricInspectionApp extends StatefulWidget {
  const FabricInspectionApp({required this.store, super.key});

  final BookStore store;

  @override
  State<FabricInspectionApp> createState() => _FabricInspectionAppState();
}

class _FabricInspectionAppState extends State<FabricInspectionApp> {
  @override
  void dispose() {
    widget.store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BookScope(
      notifier: widget.store,
      child: MaterialApp(
        title: '4-Point Fabric Inspection',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        home: const HomeScreen(),
      ),
    );
  }
}
