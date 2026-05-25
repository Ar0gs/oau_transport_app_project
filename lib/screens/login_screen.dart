// lib/screens/login_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/session_provider.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> with SingleTickerProviderStateMixin {
  String _role = 'student';
  final _idCtrl    = TextEditingController();
  final _passCtrl  = TextEditingController();
  bool _loading    = false;
  bool _obscure    = true;
  String? _error;

  late AnimationController _fadeCtrl;
  late Animation<double> _fadeAnim;

  static const green  = Color(0xFF06C167);
  static const black  = Color(0xFF0A0A0A);
  static const card   = Color(0xFF1A1A1A);
  static const border = Color(0x14FFFFFF);
  static const muted  = Color(0xFF888888);

  @override
  void initState() {
    super.initState();
    _fadeCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));
    _fadeAnim = CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOut);
    _fadeCtrl.forward();

    // Check existing session
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final session = ref.read(sessionProvider);
      if (session != null) _navigate(session.role);
    });
  }

  @override
  void dispose() {
    _fadeCtrl.dispose();
    _idCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  void _navigate(String role) {
    switch (role) {
      case 'student': context.go('/student'); break;
      case 'driver':  context.go('/driver');  break;
      case 'admin':   context.go('/admin');   break;
    }
  }

  Future<void> _login() async {
    final id   = _idCtrl.text.trim();
    final pass = _passCtrl.text;
    if (id.isEmpty || pass.isEmpty) {
      setState(() => _error = 'Please enter your ID and password.');
      return;
    }
    setState(() { _loading = true; _error = null; });
    final err = await ref.read(sessionProvider.notifier).login(id, pass, _role);
    if (!mounted) return;
    setState(() => _loading = false);
    if (err != null) {
      setState(() => _error = err);
    } else {
      _navigate(_role);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: black,
      body: SafeArea(
        child: FadeTransition(
          opacity: _fadeAnim,
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 24),
                // Logo
                Row(children: [
                  Text('OAU', style: GoogleFonts.spaceGrotesk(
                    fontSize: 32, fontWeight: FontWeight.w900, color: green)),
                  Text('Transit', style: GoogleFonts.spaceGrotesk(
                    fontSize: 32, fontWeight: FontWeight.w900, color: Colors.white)),
                ]),
                const SizedBox(height: 6),
                Text('Smart campus bus tracking', style: GoogleFonts.outfit(
                  fontSize: 14, color: muted)),

                const SizedBox(height: 48),

                // Role selector tabs
                Container(
                  decoration: BoxDecoration(
                    color: card,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: border),
                  ),
                  padding: const EdgeInsets.all(4),
                  child: Row(
                    children: [
                      _roleTab('student', '🎓 Student'),
                      _roleTab('driver',  '🚌 Driver'),
                      _roleTab('admin',   '🛡️ Admin'),
                    ],
                  ),
                ),

                const SizedBox(height: 28),

                // Hint card
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: green.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: green.withValues(alpha: 0.2)),
                  ),
                  child: _hintText(),
                ),

                const SizedBox(height: 24),

                // ID field
                TextField(
                  controller: _idCtrl,
                  style: GoogleFonts.outfit(color: Colors.white),
                  decoration: InputDecoration(
                    labelText: _role == 'student' ? 'Matric Number' : '${_role[0].toUpperCase()}${_role.substring(1)} ID',
                    prefixIcon: const Icon(Icons.person_outline, color: muted),
                  ),
                  textInputAction: TextInputAction.next,
                ),

                const SizedBox(height: 14),

                // Password field
                TextField(
                  controller: _passCtrl,
                  obscureText: _obscure,
                  style: GoogleFonts.outfit(color: Colors.white),
                  decoration: InputDecoration(
                    labelText: 'Password',
                    prefixIcon: const Icon(Icons.lock_outline, color: muted),
                    suffixIcon: IconButton(
                      icon: Icon(_obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: muted),
                      onPressed: () => setState(() => _obscure = !_obscure),
                    ),
                  ),
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _login(),
                ),

                if (_error != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0x1FFF4B4B),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0x59FF4B4B)),
                    ),
                    child: Row(children: [
                      const Icon(Icons.error_outline, color: Color(0xFFFF4B4B), size: 16),
                      const SizedBox(width: 8),
                      Expanded(child: Text(_error!, style: GoogleFonts.outfit(
                        color: const Color(0xFFFF4B4B), fontSize: 13))),
                    ]),
                  ),
                ],

                const SizedBox(height: 28),

                // Login button
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _loading ? null : _login,
                    child: _loading
                        ? const SizedBox(width: 20, height: 20,
                            child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2))
                        : Text('Sign In as ${_role[0].toUpperCase()}${_role.substring(1)}'),
                  ),
                ),

                const SizedBox(height: 40),

                // Footer
                Center(child: Text(
                  'Obafemi Awolowo University Transport System',
                  style: GoogleFonts.outfit(fontSize: 11, color: const Color(0xFF555555)),
                  textAlign: TextAlign.center,
                )),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _roleTab(String role, String label) {
    final active = _role == role;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() { _role = role; _error = null; }),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: active ? green : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(label, textAlign: TextAlign.center,
            style: GoogleFonts.spaceGrotesk(
              fontSize: 13, fontWeight: FontWeight.w700,
              color: active ? Colors.black : muted,
            ),
          ),
        ),
      ),
    );
  }

  Widget _hintText() {
    switch (_role) {
      case 'student':
        return Text('Demo: ID = student  •  Password = pass\nOr use matric 170405001–005',
          style: GoogleFonts.outfit(fontSize: 12, color: green));
      case 'driver':
        return Text('Demo: ID = driver1, driver2, driver3, driver4  •  Password = pass',
          style: GoogleFonts.outfit(fontSize: 12, color: green));
      default:
        return Text('Demo: ID = admin  •  Password = pass',
          style: GoogleFonts.outfit(fontSize: 12, color: green));
    }
  }
}
