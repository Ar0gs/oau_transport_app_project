// lib/screens/driver_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'dart:async';
import '../services/supabase_service.dart';
import '../services/session_provider.dart';
import 'student_screen.dart' show busesStreamProvider, requestsStreamProvider;

class DriverScreen extends ConsumerStatefulWidget {
  const DriverScreen({super.key});
  @override
  ConsumerState<DriverScreen> createState() => _DriverScreenState();
}

class _DriverScreenState extends ConsumerState<DriverScreen> {
  static const green  = Color(0xFF06C167);
  static const black  = Color(0xFF0A0A0A);
  static const card   = Color(0xFF1A1A1A);
  static const border = Color(0x14FFFFFF);
  static const muted  = Color(0xFF888888);
  static const gold   = Color(0xFFFFB800);

  final MapController _mapCtrl = MapController();
  StreamSubscription<Position>? _locSub;
  Position? _myPosition;
  bool _sharingLocation = false;

  @override
  void initState() {
    super.initState();
    _tryGetLocation();
  }

  @override
  void dispose() {
    _stopSharing();
    super.dispose();
  }

  Future<void> _tryGetLocation() async {
    try {
      final perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) await Geolocator.requestPermission();
      final pos = await Geolocator.getCurrentPosition();
      if (mounted) setState(() => _myPosition = pos);
    } catch (_) {}
  }

  void _startSharing(String busId) {
    if (_sharingLocation) return;
    setState(() => _sharingLocation = true);

    _locSub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: 5),
    ).listen((pos) async {
      setState(() => _myPosition = pos);
      await SupabaseService().updateBus(busId, {
        'lat': pos.latitude,
        'lng': pos.longitude,
        'status': 'idle',
      });
    });
  }

  void _stopSharing() {
    _locSub?.cancel();
    _locSub = null;
    setState(() => _sharingLocation = false);
  }

  Future<void> _updateStatus(String busId, String status) async {
    await SupabaseService().updateBus(busId, {'status': status});
  }

  @override
  Widget build(BuildContext context) {
    final session    = ref.watch(sessionProvider);
    final busesAsync = ref.watch(busesStreamProvider);

    if (session == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => context.go('/'));
      return const SizedBox.shrink();
    }

    final buses  = busesAsync.valueOrNull ?? [];
    final myBus  = buses.where((b) => b.id == session.bus).firstOrNull;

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
            ),
            children: [
              TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.oau.transit'),
              MarkerLayer(markers: [
                ...buses.where((b) => b.isActive && b.id != session.bus).map((bus) => Marker(
                  point: LatLng(bus.lat, bus.lng), width: 34, height: 34,
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF4B9EFF), shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 1.5),
                    ),
                    child: const Icon(Icons.directions_bus, size: 16, color: Colors.white),
                  ),
                )),
                if (myBus != null) Marker(
                  point: LatLng(myBus.lat, myBus.lng), width: 44, height: 44,
                  child: Container(
                    decoration: BoxDecoration(
                      color: green, shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2.5),
                      boxShadow: [BoxShadow(color: green.withValues(alpha: 0.5), blurRadius: 10)],
                    ),
                    child: const Icon(Icons.directions_bus, size: 22, color: Colors.white),
                  ),
                ),
                if (_myPosition != null) Marker(
                  point: LatLng(_myPosition!.latitude, _myPosition!.longitude),
                  width: 18, height: 18,
                  child: Container(
                    decoration: BoxDecoration(
                      color: gold, shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                  ),
                ),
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
                Text('Driver', style: GoogleFonts.outfit(fontSize: 12, color: muted)),
                const Spacer(),
                // Live indicator
                if (_sharingLocation)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0x1F06C167),
                      borderRadius: BorderRadius.circular(100),
                      border: Border.all(color: green.withValues(alpha: 0.4)),
                    ),
                    child: Row(children: [
                      const _BlinkDot(color: green),
                      const SizedBox(width: 5),
                      Text('LIVE', style: GoogleFonts.spaceGrotesk(
                        fontSize: 11, fontWeight: FontWeight.w800, color: green)),
                    ]),
                  ),
              ]),
            ),
          ),

          // ── BOTTOM SHEET ─────────────────────────────────────────────────
          DraggableScrollableSheet(
            initialChildSize: 0.30,
            minChildSize: 0.22,
            maxChildSize: 0.70,
            snap: true,
            snapSizes: const [0.30, 0.70],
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
                  // Bus info
                  if (myBus != null) ...[
                    Text(myBus.id, style: GoogleFonts.spaceGrotesk(
                      fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white)),
                    Text('${myBus.plate}  •  ${myBus.route ?? "No route"}',
                      style: GoogleFonts.outfit(fontSize: 13, color: muted)),
                    const SizedBox(height: 16),

                    // Status badge
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: card,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: border),
                      ),
                      child: Row(children: [
                        const Icon(Icons.people_outline, color: muted, size: 18),
                        const SizedBox(width: 8),
                        Text('${myBus.passengers} / ${myBus.capacity} passengers',
                          style: GoogleFonts.outfit(fontSize: 14, color: Colors.white)),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: _statusColor(myBus.status).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(myBus.statusLabel,
                            style: GoogleFonts.outfit(fontSize: 12, color: _statusColor(myBus.status))),
                        ),
                      ]),
                    ),

                    const SizedBox(height: 14),

                    // Location sharing toggle
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () => _sharingLocation
                            ? _stopSharing()
                            : _startSharing(myBus.id),
                        icon: Icon(_sharingLocation ? Icons.location_off : Icons.location_on),
                        label: Text(_sharingLocation ? 'Stop Sharing Location' : 'Go Live — Share Location'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _sharingLocation ? const Color(0xFF1A1A1A) : green,
                          foregroundColor: _sharingLocation ? const Color(0xFFFF4B4B) : Colors.black,
                        ),
                      ),
                    ),

                    const SizedBox(height: 10),

                    // Status controls
                    Row(children: [
                      Expanded(child: _StatusBtn(
                        label: 'Picking Up',
                        color: gold,
                        active: myBus.status == 'en_route_pickup',
                        onTap: () => _updateStatus(myBus.id, 'en_route_pickup'),
                      )),
                      const SizedBox(width: 8),
                      Expanded(child: _StatusBtn(
                        label: 'Delivering',
                        color: const Color(0xFF4B9EFF),
                        active: myBus.status == 'en_route_delivery',
                        onTap: () => _updateStatus(myBus.id, 'en_route_delivery'),
                      )),
                      const SizedBox(width: 8),
                      Expanded(child: _StatusBtn(
                        label: 'Idle',
                        color: green,
                        active: myBus.status == 'idle',
                        onTap: () => _updateStatus(myBus.id, 'idle'),
                      )),
                    ]),
                  ] else ...[
                    Text('Bus Not Found', style: GoogleFonts.spaceGrotesk(
                      fontSize: 18, fontWeight: FontWeight.w700, color: Colors.white)),
                    const SizedBox(height: 8),
                    Text('Your bus (${session.bus}) was not found. Contact admin.',
                      style: GoogleFonts.outfit(fontSize: 13, color: muted)),
                  ],

                  const SizedBox(height: 24),
                  Text('All Active Buses', style: GoogleFonts.spaceGrotesk(
                    fontSize: 14, fontWeight: FontWeight.w700, color: muted)),
                  const SizedBox(height: 8),
                  ...buses.where((b) => b.isActive).map((b) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(children: [
                      Container(width: 8, height: 8, decoration: BoxDecoration(
                        color: _statusColor(b.status), shape: BoxShape.circle)),
                      const SizedBox(width: 8),
                      Text(b.id, style: GoogleFonts.outfit(fontSize: 13, color: Colors.white)),
                      const SizedBox(width: 6),
                      Text(b.statusLabel, style: GoogleFonts.outfit(fontSize: 11, color: muted)),
                    ]),
                  )),

                  const SizedBox(height: 24),
                  TextButton(
                    onPressed: () async {
                      if (session.bus != null) await _updateStatus(session.bus!, 'offline');
                      _stopSharing();
                      await ref.read(sessionProvider.notifier).logout();
                      if (mounted) context.go('/');
                    },
                    child: Text('Go Offline & Sign Out', style: GoogleFonts.outfit(color: muted)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _statusColor(String status) => switch (status) {
    'idle'              => const Color(0xFF06C167),
    'en_route_pickup'   => const Color(0xFFFFB800),
    'en_route_delivery' => const Color(0xFF4B9EFF),
    _                   => Colors.grey,
  };
}

class _StatusBtn extends StatelessWidget {
  final String label;
  final Color color;
  final bool active;
  final VoidCallback onTap;
  const _StatusBtn({required this.label, required this.color, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: active ? color.withValues(alpha: 0.2) : const Color(0xFF1A1A1A),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: active ? color : const Color(0x14FFFFFF)),
        ),
        child: Text(label, textAlign: TextAlign.center,
          style: GoogleFonts.outfit(fontSize: 12, color: active ? color : const Color(0xFF888888))),
      ),
    );
  }
}

class _BlinkDot extends StatefulWidget {
  final Color color;
  const _BlinkDot({required this.color});
  @override
  State<_BlinkDot> createState() => _BlinkDotState();
}

class _BlinkDotState extends State<_BlinkDot> with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(seconds: 1))
      ..repeat(reverse: true);
  }
  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _ctrl,
    child: Container(width: 6, height: 6, decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle)),
  );
}
