// lib/services/session_provider.dart
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'supabase_service.dart';

class SessionNotifier extends StateNotifier<AccountModel?> {
  SessionNotifier() : super(null) {
    _restore();
  }

  Future<void> _restore() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('oau_session');
    if (raw != null) {
      try {
        state = AccountModel.fromMap(jsonDecode(raw));
      } catch (_) {}
    }
  }

  Future<String?> login(String id, String password, String role) async {
    final user = await SupabaseService().authenticate(id, password, role);
    if (user == null) return 'Invalid credentials. Please check and try again.';
    state = user;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('oau_session', jsonEncode({
      'id': user.id, 'role': user.role, 'name': user.name,
      'level': user.level, 'dept': user.dept,
      'bus': user.bus, 'plate': user.plate, 'title': user.title,
    }));
    return null; // null = success
  }

  Future<void> logout() async {
    state = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('oau_session');
  }
}

final sessionProvider = StateNotifierProvider<SessionNotifier, AccountModel?>(
  (ref) => SessionNotifier(),
);
