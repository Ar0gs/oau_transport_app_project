// lib/screens/student_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import '../services/supabase_service.dart';
import '../services/session_provider.dart';

// ─── PROVIDERS ───────────────────────────────────────────────────────────────
final busesStreamProvider = StreamProvider<List<BusModel>>((ref) {
  return SupabaseService().watchBuses();
});

final requestsStreamProvider = StreamProvider<List<RideRequest>>((ref) {
  return SupabaseService().watchRequests();
});

// ─── SCREEN ──────────────────────────────────────────────────────────────────
class StudentScreen extends ConsumerStatefulWidget {
  const StudentScreen({super.key});
  @override
  ConsumerState<StudentScreen> createState() => _StudentScreenState();
}

class _StudentScreenState extends ConsumerState<StudentScreen>
    with TickerProviderStateMixin {
  static const green  = Color(0xFF06C167);
  static const black  = Color(0xFF0A0A0A);
  static const card   = Color(0xFF1A1A1A);
  static const border = Color(0x14FFFFFF);
  static const muted  = Color(0xFF888888);

  final MapController _mapCtrl = MapController();
  final bool _panelExpanded = false;
  String? _selectedPickup;
  String? _selectedDest;
  bool _requesting = false;
  String? _requestMsg;
  Position? _myPosition;
  final bool _tracking = false;
  final DraggableScrollableController _sheetCtrl = DraggableScrollableController();

  @override
  void initState() {
    super.initState();
    _tryGetLocation();
  }

  Future<void> _tryGetLocation() async {
    try {
      final perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        await Geolocator.requestPermission();
      }
      final pos = await Geolocator.getCurrentPosition();
      if (mounted) setState(() => _myPosition = pos);
    } catch (_) {}
  }

  Future<void> _requestRide() async {
    final session = ref.read(sessionProvider);
    if (session == null || _selectedPickup == null) return;

    setState(() { _requesting = true; _requestMsg = null; });
    try {
      await SupabaseService().submitRideRequest(
        location:    _selectedPickup!,
        studentId:   session.id,
        studentName: session.name,
        destination: _selectedDest,
      );
      setState(() => _requestMsg = '✅ Ride requested! A bus will be dispatched when enough students gather.');
    } catch (e) {
      setState(() => _requestMsg = '❌ Failed: ${e.toString()}');
    } finally {
      setState(() => _requesting = false);
    }
  }

  void _centerOnCampus() {
    _mapCtrl.move(const LatLng(7.5185, 4.5253), 15.5);
  }

  @override
  Widget build(BuildContext context) {
    final session  = ref.watch(sessionProvider);
    final busesAsync = ref.watch(busesStreamProvider);
    final reqAsync   = ref.watch(requestsStreamProvider);

    if (session == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => context.go('/'));
      return const SizedBox.shrink();
    }

    final buses    = busesAsync.valueOrNull ?? [];
    final requests = reqAsync.valueOrNull ?? [];
    final myReq    = requests.where((r) => (r.students).any((s) => s['id'] == session.id)).firstOrNull;

    return Scaffold(
      backgroundColor: black,
      body: Stack(
        children: [
          // ── MAP ──────────────────────────────────────────────────────────
          FlutterMap(
            mapController: _mapCtrl,
            options: const MapOptions(
              initialCenter: LatLng(7.5185, 4.5253),
              initialZoom: 15.5,
              minZoom: 13,
              maxZoom: 18,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.oau.transit',
              ),
              // Bus markers
              MarkerLayer(markers: [
                ...buses.where((b) => b.isActive).map((bus) => Marker(
                  point: LatLng(bus.lat, bus.lng),
                  width: 40, height: 40,
                  child: _BusMarker(bus: bus),
                )),
                // My location
                if (_myPosition != null) Marker(
                  point: LatLng(_myPosition!.latitude, _myPosition!.longitude),
                  width: 20, height: 20,
                  child: Container(
                    decoration: BoxDecoration(
                      color: green, shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                      boxShadow: [BoxShadow(color: green.withValues(alpha: 0.4), blurRadius: 8, spreadRadius: 2)],
                    ),
                  ),
                ),
                // Campus location pins
                ...oauLocations.entries.map((e) => Marker(
                  point: LatLng(e.value.lat, e.value.lng),
                  width: 36, height: 36,
                  child: GestureDetector(
                    onTap: () => setState(() => _selectedPickup = e.key),
                    child: _LocationPin(
                      emoji: e.value.icon,
                      selected: _selectedPickup == e.key,
                    ),
                  ),
                )),
              ]),
            ],
          ),

          // ── TOP BAR ──────────────────────────────────────────────────────
          Positioned(
            top: 0, left: 0, right: 0,
            child: Container(
              padding: EdgeInsets.only(
                top: MediaQuery.of(context).padding.top + 8,
                left: 16, right: 16, bottom: 12,
              ),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.9),
                border: const Border(bottom: BorderSide(color: border)),
              ),
              child: Row(children: [
                Text('OAU', style: GoogleFonts.spaceGrotesk(
                  fontSize: 18, fontWeight: FontWeight.w900, color: green)),
                Text('Transit', style: GoogleFonts.spaceGrotesk(
                  fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white)),
                const SizedBox(width: 8),
                Container(width: 1, height: 18, color: border),
                const SizedBox(width: 8),
                Text('Student', style: GoogleFonts.outfit(fontSize: 12, color: muted)),
                const Spacer(),
                _UserChip(name: session.name),
              ]),
            ),
          ),

          // ── MAP FABs ─────────────────────────────────────────────────────
          Positioned(
            top: MediaQuery.of(context).padding.top + 70,
            right: 14,
            child: Column(children: [
              _FabBtn(icon: Icons.my_location, onTap: () {
                if (_myPosition != null) {
                  _mapCtrl.move(LatLng(_myPosition!.latitude, _myPosition!.longitude), 16);
                }
              }),
              const SizedBox(height: 8),
              _FabBtn(icon: Icons.center_focus_strong, onTap: _centerOnCampus),
            ]),
          ),

          // ── ACTIVE REQUEST BANNER ─────────────────────────────────────
          if (myReq != null)
            Positioned(
              bottom: 200, left: 16, right: 16,
              child: _RequestBanner(request: myReq),
            ),

          // ── BOTTOM SHEET ─────────────────────────────────────────────────
          DraggableScrollableSheet(
            controller: _sheetCtrl,
            initialChildSize: 0.22,
            minChildSize: 0.15,
            maxChildSize: 0.75,
            snap: true,
            snapSizes: const [0.22, 0.75],
            builder: (ctx, scrollCtrl) => Container(
              decoration: BoxDecoration(
                color: const Color(0xFF111111),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                border: Border.all(color: border),
              ),
              child: ListView(
                controller: scrollCtrl,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
                children: [
                  Center(
                    child: Container(
                      margin: const EdgeInsets.only(top: 12, bottom: 16),
                      width: 40, height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFF555555),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Text('Request a Ride', style: GoogleFonts.spaceGrotesk(
                    fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white)),
                  const SizedBox(height: 4),
                  Text('Tap a pin on the map or select your pickup location',
                    style: GoogleFonts.outfit(fontSize: 12, color: muted)),
                  const SizedBox(height: 20),

                  // Pickup
                  _DropdownField(
                    label: '📍 Pickup Location',
                    value: _selectedPickup,
                    items: oauLocations.keys.toList(),
                    onChanged: (v) => setState(() => _selectedPickup = v),
                  ),
                  const SizedBox(height: 12),

                  // Destination
                  _DropdownField(
                    label: '🏁 Destination (optional)',
                    value: _selectedDest,
                    items: oauLocations.keys.toList(),
                    onChanged: (v) => setState(() => _selectedDest = v),
                  ),
                  const SizedBox(height: 20),

                  // Submit button
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: (_requesting || _selectedPickup == null) ? null : _requestRide,
                      child: _requesting
                          ? const SizedBox(width: 18, height: 18,
                              child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2))
                          : const Text('🚌 Request Bus'),
                    ),
                  ),

                  if (_requestMsg != null) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: green.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: green.withValues(alpha: 0.3)),
                      ),
                      child: Text(_requestMsg!, style: GoogleFonts.outfit(fontSize: 13, color: green)),
                    ),
                  ],

                  const SizedBox(height: 24),

                  // Active buses section
                  Text('🚌 Active Buses', style: GoogleFonts.spaceGrotesk(
                    fontSize: 15, fontWeight: FontWeight.w700, color: Colors.white)),
                  const SizedBox(height: 10),
                  ...buses.where((b) => b.isActive).map((b) => _BusTile(bus: b)),
                  if (buses.where((b) => b.isActive).isEmpty)
                    Text('No buses currently active.', style: GoogleFonts.outfit(
                      fontSize: 13, color: muted)),

                  const SizedBox(height: 20),

                  // Logout
                  TextButton(
                    onPressed: () async {
                      await ref.read(sessionProvider.notifier).logout();
                      if (mounted) context.go('/');
                    },
                    child: Text('Sign Out', style: GoogleFonts.outfit(color: muted)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── WIDGETS ─────────────────────────────────────────────────────────────────
class _BusMarker extends StatelessWidget {
  final BusModel bus;
  const _BusMarker({required this.bus});

  @override
  Widget build(BuildContext context) {
    final color = switch (bus.status) {
      'idle'               => const Color(0xFF06C167),
      'en_route_pickup'    => const Color(0xFFFFB800),
      'en_route_delivery'  => const Color(0xFF4B9EFF),
      _                    => Colors.grey,
    };
    return Tooltip(
      message: '${bus.id}\n${bus.statusLabel}',
      child: Container(
        decoration: BoxDecoration(
          color: color, shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2),
          boxShadow: [BoxShadow(color: color.withValues(alpha: 0.4), blurRadius: 6)],
        ),
        child: const Icon(Icons.directions_bus, size: 18, color: Colors.white),
      ),
    );
  }
}

class _LocationPin extends StatelessWidget {
  final String emoji;
  final bool selected;
  const _LocationPin({required this.emoji, required this.selected});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        color: selected ? const Color(0xFF06C167) : Colors.black.withValues(alpha: 0.8),
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? const Color(0xFF06C167) : Colors.white.withValues(alpha: 0.3),
          width: selected ? 2 : 1,
        ),
      ),
      padding: const EdgeInsets.all(4),
      child: Text(emoji, style: const TextStyle(fontSize: 16)),
    );
  }
}

class _FabBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _FabBtn({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 42, height: 42,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.9),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0x14FFFFFF)),
        ),
        child: Icon(icon, size: 18, color: const Color(0xFF888888)),
      ),
    );
  }
}

class _UserChip extends StatelessWidget {
  final String name;
  const _UserChip({required this.name});

  @override
  Widget build(BuildContext context) {
    final initials = name.split(' ').take(2).map((w) => w.isNotEmpty ? w[0] : '').join();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: BorderRadius.circular(100),
        border: Border.all(color: const Color(0x14FFFFFF)),
      ),
      child: Row(children: [
        Container(
          width: 22, height: 22,
          decoration: const BoxDecoration(color: Color(0xFF06C167), shape: BoxShape.circle),
          child: Center(child: Text(initials, style: GoogleFonts.spaceGrotesk(
            fontSize: 9, fontWeight: FontWeight.w800, color: Colors.black))),
        ),
        const SizedBox(width: 6),
        Text(name.split(' ').first, style: GoogleFonts.outfit(fontSize: 12, color: Colors.white)),
      ]),
    );
  }
}

class _DropdownField extends StatelessWidget {
  final String label;
  final String? value;
  final List<String> items;
  final ValueChanged<String?> onChanged;
  const _DropdownField({
    required this.label, required this.value,
    required this.items, required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      decoration: InputDecoration(labelText: label),
      dropdownColor: const Color(0xFF1A1A1A),
      style: GoogleFonts.outfit(fontSize: 14, color: Colors.white),
      items: [
        const DropdownMenuItem<String>(value: null, child: Text('— Select —')),
        ...items.map((loc) => DropdownMenuItem(value: loc, child: Text(loc))),
      ],
      onChanged: onChanged,
    );
  }
}

class _BusTile extends StatelessWidget {
  final BusModel bus;
  const _BusTile({required this.bus});

  @override
  Widget build(BuildContext context) {
    final statusColor = switch (bus.status) {
      'idle'              => const Color(0xFF06C167),
      'en_route_pickup'   => const Color(0xFFFFB800),
      'en_route_delivery' => const Color(0xFF4B9EFF),
      _                   => Colors.grey,
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0x14FFFFFF)),
      ),
      child: Row(children: [
        Container(
          width: 8, height: 8,
          decoration: BoxDecoration(color: statusColor, shape: BoxShape.circle),
        ),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(bus.id, style: GoogleFonts.spaceGrotesk(
            fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white)),
          Text(bus.driverName, style: GoogleFonts.outfit(fontSize: 11, color: const Color(0xFF888888))),
        ])),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(bus.statusLabel, style: GoogleFonts.outfit(fontSize: 11, color: statusColor)),
          Text('${bus.passengers}/${bus.capacity}',
            style: GoogleFonts.outfit(fontSize: 11, color: const Color(0xFF888888))),
        ]),
      ]),
    );
  }
}

class _RequestBanner extends StatelessWidget {
  final RideRequest request;
  const _RequestBanner({required this.request});

  @override
  Widget build(BuildContext context) {
    final statusColor = switch (request.status) {
      'dispatched' || 'delivering' => const Color(0xFF06C167),
      'pending_bus'                => const Color(0xFFFFB800),
      _                            => const Color(0xFF888888),
    };
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF111111),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: statusColor.withValues(alpha: 0.4)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.5), blurRadius: 20)],
      ),
      child: Row(children: [
        Icon(Icons.directions_bus, color: statusColor, size: 20),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Ride Active — ${request.location}',
            style: GoogleFonts.spaceGrotesk(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white)),
          Text(request.status.replaceAll('_', ' ').toUpperCase(),
            style: GoogleFonts.outfit(fontSize: 11, color: statusColor)),
        ])),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: statusColor.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text('${(request.students).length} students',
            style: GoogleFonts.outfit(fontSize: 11, color: statusColor)),
        ),
      ]),
    );
  }
}
