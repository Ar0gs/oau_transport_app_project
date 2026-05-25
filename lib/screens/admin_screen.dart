// lib/screens/admin_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:latlong2/latlong.dart';
import '../services/supabase_service.dart';
import '../services/session_provider.dart';
import 'student_screen.dart' show busesStreamProvider, requestsStreamProvider;

final statsStreamProvider = StreamProvider<Map<String, int>>((ref) {
  return SupabaseService().watchStats();
});

class AdminScreen extends ConsumerStatefulWidget {
  const AdminScreen({super.key});
  @override
  ConsumerState<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends ConsumerState<AdminScreen> {
  static const green  = Color(0xFF06C167);
  static const black  = Color(0xFF0A0A0A);
  static const card   = Color(0xFF1A1A1A);
  static const border = Color(0x14FFFFFF);
  static const muted  = Color(0xFF888888);

  final MapController _mapCtrl = MapController();
  BusModel? _selectedBus;

  @override
  Widget build(BuildContext context) {
    final session    = ref.watch(sessionProvider);
    final busesAsync = ref.watch(busesStreamProvider);
    final reqAsync   = ref.watch(requestsStreamProvider);
    final statsAsync = ref.watch(statsStreamProvider);

    if (session == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => context.go('/'));
      return const SizedBox.shrink();
    }

    final buses    = busesAsync.valueOrNull ?? [];
    final requests = reqAsync.valueOrNull ?? [];
    final stats    = statsAsync.valueOrNull ?? {};
    final active   = buses.where((b) => b.isActive).length;
    final waiting  = requests.where((r) => r.status == 'waiting').length;

    return Scaffold(
      backgroundColor: black,
      body: Stack(
        children: [
          // ── MAP ──────────────────────────────────────────────────────────
          FlutterMap(
            mapController: _mapCtrl,
            options: const MapOptions(
              initialCenter: LatLng(7.5185, 4.5253),
              initialZoom: 15.0,
            ),
            children: [
              TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.oau.transit'),
              MarkerLayer(markers: [
                ...buses.where((b) => b.isActive).map((bus) => Marker(
                  point: LatLng(bus.lat, bus.lng), width: 40, height: 40,
                  child: GestureDetector(
                    onTap: () => setState(() => _selectedBus = bus),
                    child: Container(
                      decoration: BoxDecoration(
                        color: _statusColor(bus.status), shape: BoxShape.circle,
                        border: Border.all(
                          color: _selectedBus?.id == bus.id ? Colors.white : Colors.transparent,
                          width: 2.5,
                        ),
                        boxShadow: [BoxShadow(color: _statusColor(bus.status).withValues(alpha: 0.4), blurRadius: 8)],
                      ),
                      child: const Icon(Icons.directions_bus, size: 20, color: Colors.white),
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
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: green.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text('ADMIN', style: GoogleFonts.spaceGrotesk(
                    fontSize: 10, fontWeight: FontWeight.w800, color: green)),
                ),
                const Spacer(),
                Text(session.name.split(' ').first,
                  style: GoogleFonts.outfit(fontSize: 13, color: muted)),
              ]),
            ),
          ),

          // ── SELECTED BUS POPUP ────────────────────────────────────────────
          if (_selectedBus != null)
            Positioned(
              top: MediaQuery.of(context).padding.top + 70,
              left: 14, right: 14,
              child: _BusPopup(
                bus: _selectedBus!,
                onClose: () => setState(() => _selectedBus = null),
              ),
            ),

          // ── STATS + FLEET SHEET ───────────────────────────────────────────
          DraggableScrollableSheet(
            initialChildSize: 0.28,
            minChildSize: 0.18,
            maxChildSize: 0.80,
            snap: true,
            snapSizes: const [0.28, 0.80],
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

                  // Stats row
                  Row(children: [
                    _StatChip(label: 'Active Buses', value: '$active', color: green),
                    const SizedBox(width: 8),
                    _StatChip(label: 'Waiting Requests', value: '$waiting', color: const Color(0xFFFFB800)),
                    const SizedBox(width: 8),
                    _StatChip(label: 'Students Served', value: '${stats['students_served'] ?? 0}', color: const Color(0xFF4B9EFF)),
                  ]),

                  const SizedBox(height: 20),

                  // Fleet list
                  Text('Fleet Status', style: GoogleFonts.spaceGrotesk(
                    fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white)),
                  const SizedBox(height: 10),
                  ...buses.map((bus) => _FleetTile(bus: bus,
                    selected: _selectedBus?.id == bus.id,
                    onTap: () {
                      setState(() => _selectedBus = bus);
                      _mapCtrl.move(LatLng(bus.lat, bus.lng), 16);
                    },
                  )),

                  const SizedBox(height: 20),

                  // Ride requests
                  Text('Ride Requests', style: GoogleFonts.spaceGrotesk(
                    fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white)),
                  const SizedBox(height: 10),
                  ...requests.where((r) => r.status != 'completed').map((r) => _RequestTile(request: r)),
                  if (requests.isEmpty)
                    Text('No pending requests.', style: GoogleFonts.outfit(fontSize: 13, color: muted)),

                  const SizedBox(height: 24),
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

  Color _statusColor(String s) => switch (s) {
    'idle'              => const Color(0xFF06C167),
    'en_route_pickup'   => const Color(0xFFFFB800),
    'en_route_delivery' => const Color(0xFF4B9EFF),
    _                   => Colors.grey,
  };
}

class _StatChip extends StatelessWidget {
  final String label, value;
  final Color color;
  const _StatChip({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(value, style: GoogleFonts.spaceGrotesk(
          fontSize: 22, fontWeight: FontWeight.w900, color: color)),
        Text(label, style: GoogleFonts.outfit(fontSize: 10, color: Colors.white70)),
      ]),
    ),
  );
}

class _FleetTile extends StatelessWidget {
  final BusModel bus;
  final bool selected;
  final VoidCallback onTap;
  const _FleetTile({required this.bus, required this.selected, required this.onTap});

  Color get _color => switch (bus.status) {
    'idle'              => const Color(0xFF06C167),
    'en_route_pickup'   => const Color(0xFFFFB800),
    'en_route_delivery' => const Color(0xFF4B9EFF),
    _                   => Colors.grey,
  };

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: selected ? _color.withValues(alpha: 0.08) : const Color(0xFF1A1A1A),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: selected ? _color.withValues(alpha: 0.4) : const Color(0x14FFFFFF)),
      ),
      child: Row(children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: _color, shape: BoxShape.circle)),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(bus.id, style: GoogleFonts.spaceGrotesk(
            fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white)),
          Text(bus.driverName, style: GoogleFonts.outfit(fontSize: 11, color: const Color(0xFF888888))),
        ])),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(bus.statusLabel, style: GoogleFonts.outfit(fontSize: 11, color: _color)),
          Text('${bus.passengers}/${bus.capacity}',
            style: GoogleFonts.outfit(fontSize: 11, color: const Color(0xFF888888))),
        ]),
      ]),
    ),
  );
}

class _RequestTile extends StatelessWidget {
  final RideRequest request;
  const _RequestTile({required this.request});

  Color get _color => switch (request.status) {
    'dispatched' || 'delivering' => const Color(0xFF06C167),
    'pending_bus'                => const Color(0xFFFFB800),
    _                            => const Color(0xFF888888),
  };

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xFF1A1A1A),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0x14FFFFFF)),
    ),
    child: Row(children: [
      Icon(Icons.location_on_outlined, color: _color, size: 16),
      const SizedBox(width: 8),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(request.location, style: GoogleFonts.spaceGrotesk(
          fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white)),
        Text('${(request.students).length} students • ${request.status.replaceAll('_', ' ')}',
          style: GoogleFonts.outfit(fontSize: 11, color: const Color(0xFF888888))),
      ])),
      if (request.assignedBus != null)
        Text(request.assignedBus!, style: GoogleFonts.outfit(fontSize: 11, color: _color)),
    ]),
  );
}

class _BusPopup extends StatelessWidget {
  final BusModel bus;
  final VoidCallback onClose;
  const _BusPopup({required this.bus, required this.onClose});

  Color get _color => switch (bus.status) {
    'idle'              => const Color(0xFF06C167),
    'en_route_pickup'   => const Color(0xFFFFB800),
    'en_route_delivery' => const Color(0xFF4B9EFF),
    _                   => Colors.grey,
  };

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: const Color(0xFF111111),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: _color.withValues(alpha: 0.4)),
      boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.6), blurRadius: 20)],
    ),
    child: Row(children: [
      Icon(Icons.directions_bus, color: _color, size: 22),
      const SizedBox(width: 10),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${bus.id} • ${bus.plate}', style: GoogleFonts.spaceGrotesk(
          fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white)),
        Text('${bus.driverName}  •  ${bus.passengers}/${bus.capacity} pax',
          style: GoogleFonts.outfit(fontSize: 12, color: const Color(0xFF888888))),
        Text(bus.statusLabel, style: GoogleFonts.outfit(fontSize: 12, color: _color)),
      ])),
      GestureDetector(
        onTap: onClose,
        child: const Icon(Icons.close, color: Color(0xFF888888), size: 18),
      ),
    ]),
  );
}
