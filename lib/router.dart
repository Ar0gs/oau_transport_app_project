// lib/router.dart
import 'package:go_router/go_router.dart';
import 'screens/login_screen.dart';
import 'screens/student_screen.dart';
import 'screens/driver_screen.dart';
import 'screens/admin_screen.dart';

final appRouter = GoRouter(
  initialLocation: '/',
  routes: [
    GoRoute(path: '/',         builder: (ctx, state) => const LoginScreen()),
    GoRoute(path: '/student',  builder: (ctx, state) => const StudentScreen()),
    GoRoute(path: '/driver',   builder: (ctx, state) => const DriverScreen()),
    GoRoute(path: '/admin',    builder: (ctx, state) => const AdminScreen()),
  ],
);
