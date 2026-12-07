import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/router/app_router.dart';
import 'core/theme/editorial_theme.dart';

class ToeicLearningApp extends StatelessWidget {
  const ToeicLearningApp({super.key});

  @override
  Widget build(BuildContext context) => ProviderScope(
    child: MaterialApp.router(
      title: 'TOEIC Learning',
      debugShowCheckedModeBanner: false,
      theme: EditorialTheme.light,
      routerConfig: appRouter,
    ),
  );
}
