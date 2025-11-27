import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/client_provider.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:fl_chart/fl_chart.dart';

class VisualisationPage extends StatefulWidget {
  const VisualisationPage({Key? key}) : super(key: key);

  @override
  State<VisualisationPage> createState() => _VisualisationPageState();
}

class _VisualisationPageState extends State<VisualisationPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Visualisation'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Carte', icon: Icon(Icons.map)),
            Tab(text: 'Statistiques', icon: Icon(Icons.bar_chart)),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // Onglet Carte
          _buildMapTab(context),
          // Onglet Statistiques
          _buildStatsTab(context),
        ],
      ),
    );
  }

  Widget _buildMapTab(BuildContext context) {
    final rooms = context.watch<ClientProvider>().waitingRooms;
    if (rooms.isEmpty) {
      return const Center(child: Text('Aucune salle à afficher sur la carte.'));
    }
    final center = LatLng(rooms.first.latitude, rooms.first.longitude);
    return FlutterMap(
      options: MapOptions(
        center: center,
        zoom: 13,
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png',
          subdomains: const ['a', 'b', 'c'],
          userAgentPackageName: 'com.example.waiting_room_app',
        ),
        MarkerLayer(
          markers: [
            for (final room in rooms)
              Marker(
                width: 80,
                height: 80,
                point: LatLng(room.latitude, room.longitude),
                child: Tooltip(
                  message: room.name,
                  child: const Icon(Icons.location_on, color: Colors.red, size: 36),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildStatsTab(BuildContext context) {
    final provider = context.watch<ClientProvider>();
    final rooms = provider.waitingRooms;
    final clients = provider.clients;
    if (rooms.isEmpty) {
      return const Center(child: Text('Aucune salle pour afficher des statistiques.'));
    }
    // Compter le nombre de clients par salle
    final Map<String, int> clientsPerRoom = {for (var room in rooms) room.name: 0};
    for (var client in clients) {
      final room = rooms.firstWhere((r) => r.id == client.waitingRoomId, orElse: () => rooms.first);
      clientsPerRoom[room.name] = (clientsPerRoom[room.name] ?? 0) + 1;
    }
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: BarChart(
        BarChartData(
          alignment: BarChartAlignment.spaceAround,
          maxY: (clientsPerRoom.values.isEmpty ? 1 : (clientsPerRoom.values.reduce((a, b) => a > b ? a : b) + 1)).toDouble(),
          barTouchData: BarTouchData(enabled: true),
          titlesData: FlTitlesData(
            leftTitles: AxisTitles(
              sideTitles: SideTitles(showTitles: true),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (double value, TitleMeta meta) {
                  final idx = value.toInt();
                  if (idx >= 0 && idx < clientsPerRoom.keys.length) {
                    return Transform.rotate(
                      angle: -0.5,
                      child: Text(clientsPerRoom.keys.elementAt(idx), style: const TextStyle(fontSize: 10)),
                    );
                  }
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
          borderData: FlBorderData(show: false),
          barGroups: [
            for (var i = 0; i < clientsPerRoom.length; i++)
              BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: clientsPerRoom.values.elementAt(i).toDouble(),
                    color: Colors.blue,
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
