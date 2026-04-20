import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

class HelpCentersScreen extends StatefulWidget {
  const HelpCentersScreen({super.key});

  @override
  State<HelpCentersScreen> createState() => _HelpCentersScreenState();
}

class _HelpCentersScreenState extends State<HelpCentersScreen> {
  static const Color _primaryColor = Color(0xFF156B3B);

  // latlong2 uses LatLng exactly like Google Maps did
  static const LatLng _defaultCenter = LatLng(26.8467, 80.9462);

  final List<_HelpCenter> _centers = const [
    _HelpCenter(
      id: 'lucknow_csc_01',
      name: 'CSC Help Center - Hazratganj',
      address: '12, MG Road, Hazratganj, Lucknow, Uttar Pradesh 226001',
      phone: '+919999000001',
      position: LatLng(26.8505, 80.9490),
    ),
    _HelpCenter(
      id: 'lucknow_csc_02',
      name: 'Common Service Center - Aliganj',
      address: 'B-45, Aliganj, Lucknow, Uttar Pradesh 226024',
      phone: '+919999000002',
      position: LatLng(26.8785, 80.9990),
    ),
    _HelpCenter(
      id: 'lucknow_csc_03',
      name: 'Jan Seva Kendra - Gomti Nagar',
      address: '3/18, Vibhuti Khand, Gomti Nagar, Lucknow, Uttar Pradesh 226010',
      phone: '+919999000003',
      position: LatLng(26.8522, 81.0020),
    ),
    _HelpCenter(
      id: 'lucknow_csc_04',
      name: 'CSC Center - Indira Nagar',
      address: 'D-120, Indira Nagar, Lucknow, Uttar Pradesh 226016',
      phone: '+919999000004',
      position: LatLng(26.8835, 80.9985),
    ),
  ];

  Future<void> _showCenterDetails(_HelpCenter center) async {
    if (!mounted) {
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFF0F9FF),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (BuildContext sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE2E8F0),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  center.name,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  center.address,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.45,
                    color: Color(0xFF475569),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0F7F2),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Text(
                        'Nearby CSC Center',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF156B3B),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      center.phone,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () async {
                      final Uri uri = Uri.parse('tel:${center.phone}');
                      final bool launched = await launchUrl(uri);
                      if (!sheetContext.mounted) {
                        return;
                      }

                      if (!launched) {
                        ScaffoldMessenger.of(sheetContext).showSnackBar(
                          const SnackBar(
                            content: Text('Unable to open the dialer.'),
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.call_rounded),
                    label: const Text('Call Now'),
                    style: FilledButton.styleFrom(
                      backgroundColor: _primaryColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F9FF),
      appBar: AppBar(
        title: const Text('Help Centers'),
        backgroundColor: _primaryColor,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Find nearby CSC help centers',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'Tap a pin to see the address and call the center directly.',
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.45,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: FlutterMap(
                  options: MapOptions(
                    initialCenter: _defaultCenter,
                    initialZoom: 12.5,
                  ),
                  children: [
                    // This pulls the free map tiles from OpenStreetMap
                    TileLayer(
                      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.example.app',
                    ),
                    MarkerLayer(
                      markers: _centers.map((center) {
                        return Marker(
                          point: center.position,
                          width: 50,
                          height: 50,
                          child: GestureDetector(
                            onTap: () => _showCenterDetails(center),
                            child: const Icon(
                              Icons.location_pin,
                              size: 45,
                              color: Color(0xFFD32F2F), // Red pin
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HelpCenter {
  const _HelpCenter({
    required this.id,
    required this.name,
    required this.address,
    required this.phone,
    required this.position,
  });

  final String id;
  final String name;
  final String address;
  final String phone;
  final LatLng position;
}