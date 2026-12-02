import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'firebase_options.dart';
import 'providers/auth_provider.dart';
import 'providers/dashboard_provider.dart';
import 'providers/exam_provider.dart';
import 'providers/gamification_provider.dart';
import 'providers/library_provider.dart';
import 'providers/mistake_provider.dart';
import 'providers/note_provider.dart';
import 'providers/planner_provider.dart';
import 'providers/pomodoro_provider.dart';
import 'providers/study_circle_provider.dart';
import 'providers/subject_provider.dart';
import 'providers/task_provider.dart';
import 'providers/reminder_provider.dart';
import 'providers/ai_provider.dart';
import 'core/widgets/notification_sync.dart';
import 'services/fcm_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  await FcmService.instance.init();
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProxyProvider<AuthProvider, DashboardProvider>(
          create: (_) => DashboardProvider(),
          update: (_, auth, dashboard) {
            final provider = dashboard ?? DashboardProvider();
            final uid = auth.isAuthenticated ? auth.profile?.id : null;
            FcmService.instance.bindUser(uid);
            provider.bindUser(uid);
            return provider;
          },
        ),
        ChangeNotifierProxyProvider<AuthProvider, SubjectProvider>(
          create: (_) => SubjectProvider(),
          update: (_, auth, subjects) {
            final provider = subjects ?? SubjectProvider();
            final uid = auth.isAuthenticated ? auth.profile?.id : null;
            FcmService.instance.bindUser(uid);
            provider.bindUser(uid);
            return provider;
          },
        ),
        ChangeNotifierProxyProvider<AuthProvider, TaskProvider>(
          create: (_) => TaskProvider(),
          update: (_, auth, tasks) {
            final provider = tasks ?? TaskProvider();
            final uid = auth.isAuthenticated ? auth.profile?.id : null;
            FcmService.instance.bindUser(uid);
            provider.bindUser(uid);
            return provider;
          },
        ),
        ChangeNotifierProxyProvider<AuthProvider, ExamProvider>(
          create: (_) => ExamProvider(),
          update: (_, auth, exams) {
            final provider = exams ?? ExamProvider();
            final uid = auth.isAuthenticated ? auth.profile?.id : null;
            FcmService.instance.bindUser(uid);
            provider.bindUser(uid);
            return provider;
          },
        ),
        ChangeNotifierProxyProvider<AuthProvider, ReminderProvider>(
          create: (_) => ReminderProvider(),
          update: (_, auth, reminders) {
            final provider = reminders ?? ReminderProvider();
            final uid = auth.isAuthenticated ? auth.profile?.id : null;
            FcmService.instance.bindUser(uid);
            provider.bindUser(uid);
            return provider;
          },
        ),
        ChangeNotifierProxyProvider<AuthProvider, PomodoroProvider>(
          create: (_) => PomodoroProvider(),
          update: (_, auth, pomodoro) {
            final provider = pomodoro ?? PomodoroProvider();
            final uid = auth.isAuthenticated ? auth.profile?.id : null;
            FcmService.instance.bindUser(uid);
            provider.bindUser(uid);
            return provider;
          },
        ),
        ChangeNotifierProxyProvider<AuthProvider, LibraryProvider>(
          create: (_) => LibraryProvider(),
          update: (_, auth, library) {
            final provider = library ?? LibraryProvider();
            final uid = auth.isAuthenticated ? auth.profile?.id : null;
            FcmService.instance.bindUser(uid);
            provider.bindUser(uid);
            return provider;
          },
        ),
        ChangeNotifierProxyProvider3<AuthProvider, TaskProvider, ExamProvider,
            PlannerProvider>(
          create: (_) => PlannerProvider(),
          update: (_, auth, tasks, exams, planner) {
            final provider = planner ?? PlannerProvider();
            provider.bindUser(
              uid: auth.isAuthenticated ? auth.profile?.id : null,
              tasks: tasks.tasks,
              exams: exams.exams,
              studyStartMinutes: PlannerProvider.parseHm(
                auth.profile?.preferredStudyStart,
              ),
              studyEndMinutes: PlannerProvider.parseHm(
                auth.profile?.preferredStudyEnd,
              ),
            );
            return provider;
          },
        ),
        ChangeNotifierProxyProvider<AuthProvider, AiProvider>(
          create: (_) => AiProvider(),
          update: (_, auth, ai) {
            final provider = ai ?? AiProvider();
            final uid = auth.isAuthenticated ? auth.profile?.id : null;
            FcmService.instance.bindUser(uid);
            provider.bindUser(uid);
            return provider;
          },
        ),
        ChangeNotifierProxyProvider<AuthProvider, NoteProvider>(
          create: (_) => NoteProvider(),
          update: (_, auth, notes) {
            final provider = notes ?? NoteProvider();
            final uid = auth.isAuthenticated ? auth.profile?.id : null;
            FcmService.instance.bindUser(uid);
            provider.bindUser(uid);
            return provider;
          },
        ),
        ChangeNotifierProxyProvider<AuthProvider, MistakeProvider>(
          create: (_) => MistakeProvider(),
          update: (_, auth, mistakes) {
            final provider = mistakes ?? MistakeProvider();
            final uid = auth.isAuthenticated ? auth.profile?.id : null;
            FcmService.instance.bindUser(uid);
            provider.bindUser(uid);
            return provider;
          },
        ),
        ChangeNotifierProxyProvider<AuthProvider, StudyCircleProvider>(
          create: (_) => StudyCircleProvider(),
          update: (_, auth, circles) {
            final provider = circles ?? StudyCircleProvider();
            provider.bindUser(
              uid: auth.isAuthenticated ? auth.profile?.id : null,
              userName: auth.displayName,
              email: auth.email,
              photoBase64: auth.photoBase64,
              photoUrl: auth.photoUrl,
            );
            return provider;
          },
        ),
        ChangeNotifierProxyProvider4<AuthProvider, TaskProvider, ExamProvider,
            NoteProvider, GamificationProvider>(
          create: (_) => GamificationProvider(),
          update: (_, auth, tasks, exams, notes, gamification) {
            final provider = gamification ?? GamificationProvider();
            provider.bind(
              uid: auth.isAuthenticated ? auth.profile?.id : null,
              dailyGoalMinutes: auth.profile?.dailyStudyGoal ?? 120,
              tasks: tasks.tasks,
              exams: exams.exams,
              notes: notes.notes,
            );
            return provider;
          },
        ),
      ],
      child: const NotificationSync(child: FocusFlowApp()),
    ),
  );
}


