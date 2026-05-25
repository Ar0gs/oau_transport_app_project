// lib/services/supabase_service.dart
// OAU Transit — Supabase Service Layer
// Mirrors backend.js so every web change is instantly reflected here via Realtime

import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';

// ─── CONFIG ────────────────────────────────────────────────────────────────
// Paste your values from Supabase Dashboard → Settings → API
// These MUST match what's in backend.js
const String supabaseUrl     = 'https://ljfaqadyitxyweazjpjx.supabase.co';
const String supabaseAnonKey = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImxqZmFxYWR5aXR4eXdlYXpqcGp4Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzkzOTQ2NTYsImV4cCI6MjA5NDk3MDY1Nn0.cK7bdxqEAR8A5u4EZk2M0wZAF3sF1f3HQTIv23d8oSs';

// ─── CAMPUS LOCATIONS ───────────────────────────────────────────────────────
class OauLocation {
  final String name;
  final double lat;
  final double lng;
  final String icon;
  const OauLocation(this.name, this.lat, this.lng, this.icon);
}

const Map<String, OauLocation> oauLocations = {
  'Main Gate':                   OauLocation('Main Gate',                   7.5115, 4.5212, '🚪'),
  'Hezekiah Oluwasanmi Library': OauLocation('Hezekiah Oluwasanmi Library', 7.5185, 4.5238, '📚'),
  'Faculty of Science':          OauLocation('Faculty of Science',          7.5202, 4.5255, '🔬'),
  'Faculty of Arts':             OauLocation('Faculty of Arts',             7.5178, 4.5275, '🎨'),
  'Faculty of Law':              OauLocation('Faculty of Law',              7.5165, 4.5290, '⚖️'),
  'Faculty of Education':        OauLocation('Faculty of Education',        7.5220, 4.5220, '🎓'),
  'Sports Complex':              OauLocation('Sports Complex',              7.5142, 4.5260, '🏟️'),
  'Moremi Hall':                 OauLocation('Moremi Hall',                 7.5230, 4.5245, '🏠'),
  'Angola Hall':                 OauLocation('Angola Hall',                 7.5210, 4.5290, '🏠'),
  'Fajuyi Hall':                 OauLocation('Fajuyi Hall',                 7.5155, 4.5300, '🏠'),
  'OAUTHC Hospital':             OauLocation('OAUTHC Hospital',             7.5110, 4.5250, '🏥'),
  'Mozambique Hall':             OauLocation('Mozambique Hall',             7.5240, 4.5270, '🏠'),
};

// ─── MODELS ─────────────────────────────────────────────────────────────────
class BusModel {
  final String id;
  final String driverName;
  final String plate;
  final double lat;
  final double lng;
  final String status; // offline | idle | en_route_pickup | en_route_delivery
  final int capacity;
  final int passengers;
  final String? route;
  final String? destination;
  final int? tripStudents;
  final int lastUpdate;

  BusModel({
    required this.id,
    required this.driverName,
    required this.plate,
    required this.lat,
    required this.lng,
    required this.status,
    required this.capacity,
    required this.passengers,
    this.route,
    this.destination,
    this.tripStudents,
    required this.lastUpdate,
  });

  factory BusModel.fromMap(Map<String, dynamic> m) => BusModel(
    id:          m['id'] as String,
    driverName:  m['driver_name'] as String? ?? '',
    plate:       m['plate'] as String? ?? '',
    lat:         (m['lat'] as num).toDouble(),
    lng:         (m['lng'] as num).toDouble(),
    status:      m['status'] as String? ?? 'offline',
    capacity:    (m['capacity'] as num?)?.toInt() ?? 30,
    passengers:  (m['passengers'] as num?)?.toInt() ?? 0,
    route:       m['route'] as String?,
    destination: m['destination'] as String?,
    tripStudents:(m['trip_students'] as num?)?.toInt(),
    lastUpdate:  (m['last_update'] as num?)?.toInt() ?? 0,
  );

  String get statusLabel {
    switch (status) {
      case 'idle': return 'Available';
      case 'en_route_pickup': return 'En Route (Pickup)';
      case 'en_route_delivery': return 'Delivering';
      default: return 'Offline';
    }
  }

  bool get isActive => status != 'offline';
}

class RideRequest {
  final String id;
  final String location;
  final String? destination;
  final List<dynamic> students;
  final String status;
  final String? assignedBus;
  final int? dispatchTime;

  RideRequest({
    required this.id,
    required this.location,
    this.destination,
    required this.students,
    required this.status,
    this.assignedBus,
    this.dispatchTime,
  });

  factory RideRequest.fromMap(Map<String, dynamic> m) => RideRequest(
    id:          m['id'] as String,
    location:    m['location'] as String,
    destination: m['destination'] as String?,
    students:    (m['students'] as List<dynamic>?) ?? [],
    status:      m['status'] as String? ?? 'waiting',
    assignedBus: m['assigned_bus'] as String?,
    dispatchTime:(m['dispatch_time'] as num?)?.toInt(),
  );
}

class AccountModel {
  final String id;
  final String role;
  final String name;
  final String? level;
  final String? dept;
  final String? bus;
  final String? plate;
  final String? title;

  AccountModel({
    required this.id,
    required this.role,
    required this.name,
    this.level,
    this.dept,
    this.bus,
    this.plate,
    this.title,
  });

  factory AccountModel.fromMap(Map<String, dynamic> m) => AccountModel(
    id:    m['id'] as String,
    role:  m['role'] as String,
    name:  m['name'] as String,
    level: m['level'] as String?,
    dept:  m['dept'] as String?,
    bus:   m['bus'] as String?,
    plate: m['plate'] as String?,
    title: m['title'] as String?,
  );
}

// ─── SUPABASE SERVICE ───────────────────────────────────────────────────────
class SupabaseService {
  static final SupabaseService _instance = SupabaseService._();
  factory SupabaseService() => _instance;
  SupabaseService._();

  SupabaseClient get _db => Supabase.instance.client;

  // ── AUTH ──────────────────────────────────────────────────────────────────
  Future<AccountModel?> authenticate(String id, String password, String role) async {
    final res = await _db
        .from('accounts')
        .select()
        .eq('id', id)
        .eq('password', password)
        .eq('role', role)
        .maybeSingle();
    if (res == null) return null;
    return AccountModel.fromMap(res);
  }

  // ── BUSES — one-time fetch ─────────────────────────────────────────────────
  Future<List<BusModel>> getBuses() async {
    final data = await _db.from('buses').select();
    return (data as List).map((m) => BusModel.fromMap(m)).toList();
  }

  // ── BUSES — real-time stream ───────────────────────────────────────────────
  // Every bus location update from ANY client (web or app) shows up here
  Stream<List<BusModel>> watchBuses() {
    return _db
        .from('buses')
        .stream(primaryKey: ['id'])
        .map((rows) => rows.map(BusModel.fromMap).toList());
  }

  // ── BUSES — update (driver) ────────────────────────────────────────────────
  Future<void> updateBus(String busId, Map<String, dynamic> updates) async {
    updates['last_update'] = DateTime.now().millisecondsSinceEpoch;
    await _db.from('buses').update(updates).eq('id', busId);
  }

  // ── RIDE REQUESTS — real-time stream ──────────────────────────────────────
  Stream<List<RideRequest>> watchRequests() {
    return _db
        .from('ride_requests')
        .stream(primaryKey: ['id'])
        .map((rows) => rows.map(RideRequest.fromMap).toList());
  }

  // ── RIDE REQUEST — submit (student) ───────────────────────────────────────
  Future<void> submitRideRequest({
    required String location,
    required String studentId,
    required String studentName,
    String? destination,
  }) async {
    final student = {'id': studentId, 'name': studentName};

    // Upsert: if this location already has a request, add this student
    final existing = await _db
        .from('ride_requests')
        .select()
        .eq('location', location)
        .inFilter('status', ['waiting', 'pending_bus'])
        .maybeSingle();

    if (existing != null) {
      final List students = List.from(existing['students'] ?? []);
      // Avoid duplicates
      if (!students.any((s) => s['id'] == studentId)) {
        students.add(student);
        await _db
            .from('ride_requests')
            .update({'students': students, 'updated_at': DateTime.now().toIso8601String()})
            .eq('id', existing['id']);
      }
    } else {
      await _db.from('ride_requests').insert({
        'location': location,
        'destination': destination,
        'students': [student],
        'status': 'waiting',
      });
    }
  }

  // ── STATS — real-time stream ───────────────────────────────────────────────
  Stream<Map<String, int>> watchStats() {
    return _db
        .from('stats')
        .stream(primaryKey: ['key'])
        .map((rows) {
          final m = <String, int>{};
          for (final r in rows) { m[r['key'] as String] = (r['value'] as num).toInt(); }
          return m;
        });
  }

  // ── STUDENT PINS ──────────────────────────────────────────────────────────
  Future<void> upsertStudentPin(String studentId, String name, double lat, double lng) async {
    await _db.from('student_pins').upsert({
      'student_id': studentId,
      'name': name,
      'lat': lat,
      'lng': lng,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> removeStudentPin(String studentId) async {
    await _db.from('student_pins').delete().eq('student_id', studentId);
  }

  Stream<List<Map<String, dynamic>>> watchStudentPins() {
    return _db.from('student_pins').stream(primaryKey: ['student_id']);
  }
}
