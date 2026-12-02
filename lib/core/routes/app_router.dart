import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/analytics/analytics_screen.dart';
import '../../features/authentication/screens/auth_flip_screen.dart';
import '../../features/authentication/screens/forgot_password_screen.dart';
import '../../features/authentication/screens/profile_screen.dart';
import '../../features/authentication/screens/splash_screen.dart';
import '../../features/authentication/screens/verify_email_screen.dart';
import '../../features/dashboard/dashboard_screen.dart';
import '../../features/exams/exams_screen.dart';
import '../../features/gamification/achievements_screen.dart';
import '../../features/library/library_screen.dart';
import '../../features/mistakes/mistakes_screen.dart';
import '../../features/notes/notes_screen.dart';
import '../../features/planner/planner_screen.dart';
import '../../features/pomodoro/pomodoro_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../../features/study_circles/study_circle_detail_screen.dart';
import '../../features/study_circles/study_circles_screen.dart';
import '../../features/subjects/subject_detail_screen.dart';
import '../../features/subjects/subjects_screen.dart';
import '../../features/tasks/tasks_screen.dart';
import '../../features/reminders/reminders_screen.dart';
import '../../features/ai_assistant/ai_assistant_screen.dart';
import '../../navigation/app_shell.dart';
import '../../providers/auth_provider.dart';
import 'app_routes.dart';

CustomTransitionPage<void> _fadePage(GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 250),
    reverseTransitionDuration: const Duration(milliseconds: 200),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      return FadeTransition(
        opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
        child: FadeTransition(
          opacity: ReverseAnimation(
            CurvedAnimation(parent: secondaryAnimation, curve: Curves.easeIn),
          ),
          child: child,
        ),
      );
    },
  );
}


GoRoute _authSide(String path) {
  return GoRoute(
    path: path,
    pageBuilder: (context, state) =>
        const NoTransitionPage<void>(child: SizedBox.shrink()),
  );
}

GoRouter createAppRouter(AuthProvider auth) {
  return GoRouter(
    initialLocation: AppRoutes.home,
    refreshListenable: auth,
    redirect: (context, state) {
      final location = state.uri.path;
      final isSplash = location == AppRoutes.splash;
      final isAuthRoute = AppRoutes.authRoutes.contains(location);
      final isVerifyRoute = location == AppRoutes.verifyEmail;

      switch (auth.status) {
        case AuthStatus.unknown:
          if (isSplash) return null;
          return Uri(
            path: AppRoutes.splash,
            queryParameters: {'from': state.uri.toString()},
          ).toString();

        case AuthStatus.unauthenticated:
          return isAuthRoute ? null : AppRoutes.login;

        case AuthStatus.emailUnverified:
          return isVerifyRoute ? null : AppRoutes.verifyEmail;

        case AuthStatus.authenticated:
          if (isSplash) {
            final from = state.uri.queryParameters['from'];
            if (from != null && from.startsWith('/') && !from.startsWith('//')) {
              final fromPath = Uri.parse(from).path;
              if (fromPath != AppRoutes.splash &&
                  fromPath != AppRoutes.verifyEmail &&
                  !AppRoutes.authRoutes.contains(fromPath)) {
                return from;
              }
            }
            return AppRoutes.home;
          }
          if (isAuthRoute || isVerifyRoute) return AppRoutes.home;
          return null;
      }
    },
    routes: [
      GoRoute(path: '/', redirect: (context, state) => AppRoutes.home),
      GoRoute(
        path: AppRoutes.splash,
        builder: (context, state) => const SplashScreen(),
      ),
      ShellRoute(
        builder: (context, state, child) => AuthFlipScreen(
          showRegister: state.uri.path == AppRoutes.register,
        ),
        routes: [
          _authSide(AppRoutes.login),
          _authSide(AppRoutes.register),
        ],
      ),
      GoRoute(
        path: AppRoutes.forgotPassword,
        builder: (context, state) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: AppRoutes.verifyEmail,
        builder: (context, state) => const VerifyEmailScreen(),
      ),
      ShellRoute(
        builder: (context, state, child) =>
            AppShell(location: state.uri.path, child: child),
        routes: [
          GoRoute(
            path: AppRoutes.home,
            pageBuilder: (context, state) =>
                _fadePage(state, const DashboardScreen()),
          ),
          GoRoute(
            path: AppRoutes.planner,
            pageBuilder: (context, state) =>
                _fadePage(state, const PlannerScreen()),
          ),
          GoRoute(
            path: AppRoutes.focus,
            pageBuilder: (context, state) =>
                _fadePage(state, const PomodoroScreen()),
          ),
          GoRoute(
            path: AppRoutes.studyCircles,
            pageBuilder: (context, state) =>
                _fadePage(state, const StudyCirclesScreen()),
          ),
          GoRoute(
            path: '${AppRoutes.studyCircles}/:id',
            pageBuilder: (context, state) => _fadePage(
              state,
              StudyCircleDetailScreen(circleId: state.pathParameters['id']!),
            ),
          ),
          GoRoute(
            path: AppRoutes.notes,
            pageBuilder: (context, state) =>
                _fadePage(state, const NotesScreen()),
          ),
          GoRoute(
            path: AppRoutes.library,
            pageBuilder: (context, state) =>
                _fadePage(state, const LibraryScreen()),
          ),
          GoRoute(
            path: AppRoutes.mistakes,
            pageBuilder: (context, state) =>
                _fadePage(state, const MistakesScreen()),
          ),
          GoRoute(
            path: AppRoutes.progress,
            pageBuilder: (context, state) =>
                _fadePage(state, const AnalyticsScreen()),
          ),
          GoRoute(
            path: AppRoutes.subjects,
            pageBuilder: (context, state) =>
                _fadePage(state, const SubjectsScreen()),
          ),
          GoRoute(
            path: '${AppRoutes.subjects}/:id',
            pageBuilder: (context, state) => _fadePage(
              state,
              SubjectDetailScreen(subjectId: state.pathParameters['id']!),
            ),
          ),
          GoRoute(
            path: AppRoutes.tasks,
            pageBuilder: (context, state) =>
                _fadePage(state, const TasksScreen()),
          ),
          GoRoute(
            path: AppRoutes.exams,
            pageBuilder: (context, state) =>
                _fadePage(state, const ExamsScreen()),
          ),
          GoRoute(
            path: AppRoutes.reminders,
            pageBuilder: (context, state) =>
                _fadePage(state, const RemindersScreen()),
          ),
          GoRoute(
            path: AppRoutes.aiAssistant,
            pageBuilder: (context, state) =>
                _fadePage(state, const AiAssistantScreen()),
          ),
          GoRoute(
            path: AppRoutes.achievements,
            pageBuilder: (context, state) =>
                _fadePage(state, const AchievementsScreen()),
          ),
          GoRoute(
            path: AppRoutes.profile,
            pageBuilder: (context, state) =>
                _fadePage(state, const ProfileScreen()),
          ),
          GoRoute(
            path: AppRoutes.settings,
            pageBuilder: (context, state) =>
                _fadePage(state, const SettingsScreen()),
          ),
        ],
      ),
    ],
  );
}
