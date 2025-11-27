import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/client_provider.dart';
import 'waiting_room_screen.dart';

class RoomListScreen extends StatelessWidget {
  const RoomListScreen({Key? key}) : super(key: key);

  Future<void> _showExportDialog(BuildContext context, String data, String title) async {
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(data),
        actions: [
          TextButton(
            child: const Text('Copy to Clipboard'),
            onPressed: () {
              Navigator.of(context).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Copied to Clipboard')),
              );
            },
          ),
          TextButton(
            child: const Text('Close'),
            onPressed: () {
              Navigator.of(context).pop();
            },
          ),
        ],
      ),
    );
  }

  Future<void> _showImportDialog(BuildContext context, String title, Function importFunction) async {
    final controller = TextEditingController();
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          maxLines: 10,
        ),
        actions: [
          TextButton(
            child: const Text('Import'),
            onPressed: () {
              importFunction(controller.text);
              Navigator.of(context).pop();
            },
          ),
          TextButton(
            child: const Text('Close'),
            onPressed: () {
              Navigator.of(context).pop();
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sélectionnez une Salle'),
        actions: [
          IconButton(
            icon: const Icon(Icons.bar_chart),
            tooltip: 'Visualisation',
            onPressed: () {
              Navigator.pushNamed(context, '/visualisation');
            },
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.import_export),
            tooltip: 'Exporter/Importer',
            onSelected: (value) async {
              final provider = context.read<ClientProvider>();
              if (value == 'export_clients_json') {
                final data = provider.exportClientsToJson();
                await _showExportDialog(context, data, 'Export Clients (JSON)');
              } else if (value == 'export_clients_csv') {
                final data = provider.exportClientsToCsv();
                await _showExportDialog(context, data, 'Export Clients (CSV)');
              } else if (value == 'import_clients_json') {
                await _showImportDialog(context, 'Importer Clients (JSON)', (input) => provider.importClientsFromJson(input));
              } else if (value == 'import_clients_csv') {
                await _showImportDialog(context, 'Importer Clients (CSV)', (input) => provider.importClientsFromCsv(input));
              } else if (value == 'export_rooms_json') {
                final data = provider.exportRoomsToJson();
                await _showExportDialog(context, data, 'Export Salles (JSON)');
              } else if (value == 'export_rooms_csv') {
                final data = provider.exportRoomsToCsv();
                await _showExportDialog(context, data, 'Export Salles (CSV)');
              } else if (value == 'import_rooms_json') {
                await _showImportDialog(context, 'Importer Salles (JSON)', (input) => provider.importRoomsFromJson(input));
              } else if (value == 'import_rooms_csv') {
                await _showImportDialog(context, 'Importer Salles (CSV)', (input) => provider.importRoomsFromCsv(input));
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'export_clients_json', child: Text('Exporter Clients (JSON)')),
              const PopupMenuItem(value: 'export_clients_csv', child: Text('Exporter Clients (CSV)')),
              const PopupMenuItem(value: 'import_clients_json', child: Text('Importer Clients (JSON)')),
              const PopupMenuItem(value: 'import_clients_csv', child: Text('Importer Clients (CSV)')),
              const PopupMenuDivider(),
              const PopupMenuItem(value: 'export_rooms_json', child: Text('Exporter Salles (JSON)')),
              const PopupMenuItem(value: 'export_rooms_csv', child: Text('Exporter Salles (CSV)')),
              const PopupMenuItem(value: 'import_rooms_json', child: Text('Importer Salles (JSON)')),
              const PopupMenuItem(value: 'import_rooms_csv', child: Text('Importer Salles (CSV)')),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => context.read<ClientProvider>().synchronize(),
          ),
        ],
      ),
      body: Consumer<ClientProvider>(
        builder: (context, provider, _) {
          if (provider.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          if (provider.waitingRooms.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('Aucune salle disponible'),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => provider.synchronize(),
                    child: const Text('Rafraîchir'),
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
            itemCount: provider.waitingRooms.length,
            itemBuilder: (context, index) {
              final room = provider.waitingRooms[index];
              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: ListTile(
                  title: Text(
                    room.name,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    '📍 ${room.latitude.toStringAsFixed(4)}, ${room.longitude.toStringAsFixed(4)}',
                  ),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => WaitingRoomScreen(roomId: room.id),
                      ),
                    );
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}
