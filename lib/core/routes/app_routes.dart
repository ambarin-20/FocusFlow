class AppRoutes {
  AppRoutes._();

  // Authentication
  static const splash = '/splash';
  static const login = '/login';
  static const register = '/register';
  static const forgotPassword = '/forgot-password';
  static const verifyEmail = '/verify-email';
  static const authRoutes = <String>{login, register, forgotPassword};

  // Bottom navigation
  static const home = '/home';
  static const planner = '/planner';
  static const focus = '/focus';
  static const studyCircles = '/study-circles';
  static const profile = '/profile';

  // Drawer & Modules
  static const notes = '/notes';
  static const mistakes = '/mistakes';
  static const library = '/library';
  static const progress = '/progress';
  static const subjects = '/subjects';
  static const tasks = '/tasks';
  static const exams = '/exams';
  static const reminders = '/reminders';
  static const aiAssistant = '/ai-assistant';
  static const achievements = '/achievements';
  static const settings = '/settings';
}
