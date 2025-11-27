
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:uuid/uuid.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/client.dart';
import '../models/waiting_room.dart';
import '../models/waiting_room_timestamp.dart';
import '../services/sqlite_service.dart';
import '../services/supabase_service.dart';
import '../services/sync_service.dart';
import 'dart:math';
import 'dart:convert';

class ClientProvider with ChangeNotifier {
  final SQLiteService _sqliteService;
  final SupabaseService _supabaseService;
  final SyncService _syncService;

  List<Client> _clients = [];
  List<WaitingRoom> _waitingRooms = [];
  bool _isLoading = false;
  bool _isOnline = false;
  String? _currentRoomId;

  List<Client> get clients => List.unmodifiable(_clients);
  List<WaitingRoom> get waitingRooms => List.unmodifiable(_waitingRooms);
  bool get isLoading => _isLoading;
  bool get isOnline => _isOnline;
  String? get currentRoomId => _currentRoomId;

  ClientProvider({
    required SQLiteService sqliteService,
    required SupabaseService supabaseService,
    required SyncService syncService,
  })  : _sqliteService = sqliteService,
        _supabaseService = supabaseService,
        _syncService = syncService;

  Future<void> initialize() async {
    await _init();
  }

  Future<void> _init() async {
    print('🚀 Initialisation ClientProvider...');
    
    // Étape 1: Charger depuis SQLite
    await loadWaitingRooms();
    print('📍 Étape 1: ${_waitingRooms.length} salles chargées depuis SQLite');
    
    // Étape 2: Si vide, essayer de synchroniser depuis Supabase
    if (_waitingRooms.isEmpty) {
      print('⚠️ Aucune salle locale, tentative de sync Supabase...');
      try {
        await _syncService.syncWaitingRooms();
        await loadWaitingRooms();
        print('✅ ${_waitingRooms.length} salles synchronisées depuis Supabase');
      } catch (e) {
        print('❌ Erreur sync Supabase: $e');
      }
    }
    
    // Étape 3: Si ENCORE vide, créer des salles par défaut
    if (_waitingRooms.isEmpty) {
      print('🔧 Création de salles par défaut...');
      await _createDefaultWaitingRooms();
      await loadWaitingRooms();
      print('✅ ${_waitingRooms.length} salles créées par défaut');
    }
    
    // Étape 4: Charger les clients
    await loadClients();
    print('👥 ${_clients.length} clients chargés');
    
    // Étape 5: Monitorer connectivité
    _monitorConnectivity();
    print('🌐 Monitoring de connectivité activé');
  }

  // NOUVELLE MÉTHODE: Créer des salles par défaut
  Future<void> _createDefaultWaitingRooms() async {
    final defaultRooms = [
      WaitingRoom(
        id: '550e8400-e29b-41d4-a716-446655440001',
        name: 'Salle A - Centre-ville',
        latitude: 48.8566,
        longitude: 2.3522,
      ),
      WaitingRoom(
        id: '550e8400-e29b-41d4-a716-446655440002',
        name: 'Salle B - Nord',
        latitude: 48.8700,
        longitude: 2.3800,
      ),
      WaitingRoom(
        id: '550e8400-e29b-41d4-a716-446655440003',
        name: 'Salle C - Sud',
        latitude: 48.8400,
        longitude: 2.3200,
      ),
    ];

    // Sauvegarder localement d'abord
    for (var room in defaultRooms) {
      await _sqliteService.insertWaitingRoom(room);
      print('💾 Salle créée: ${room.name}');
    }

    // Si online, essayer de les envoyer vers Supabase
    if (await _syncService.isOnline()) {
      try {
        for (var room in defaultRooms) {
          await _supabaseService.addWaitingRoom(room);
        }
        print('☁️ Salles synchronisées avec Supabase');
      } catch (e) {
        print('⚠️ Impossible de synchroniser avec Supabase: $e');
      }
    }
  }

  // Surveiller la connectivité
  void _monitorConnectivity() {
    _syncService.connectivityStream.listen((online) async {
      _isOnline = online;
      notifyListeners();

      if (online) {
        print('🌐 Connexion rétablie, synchronisation...');
        await synchronize();
      }
    });

    // Vérifier l'état initial
    _syncService.isOnline().then((online) {
      _isOnline = online;
      notifyListeners();
    });
  }

  // Charger les clients depuis SQLite
  Future<void> loadClients() async {
    _isLoading = true;
    notifyListeners();
    try {
      _clients = await _sqliteService.getClients();
    } catch (e) {
      print('❌ Erreur chargement clients: $e');
    }
    _isLoading = false;
    notifyListeners();
  }

  // Exposé pour l'UI (WaitingRoomScreen)
  List<Client> getClients() => List.unmodifiable(_clients);

  // Exposé pour l'UI (WaitingRoomScreen)
  WaitingRoom? getCurrentRoom() {
    if (_currentRoomId == null) return null;
    try {
      return _waitingRooms.firstWhere((r) => r.id == _currentRoomId);
    } catch (_) {
      return null;
    }
  }

  // Charger les waiting rooms depuis SQLite
  Future<void> loadWaitingRooms() async {
    try {
      _waitingRooms = await _sqliteService.getWaitingRooms();
      notifyListeners();
    } catch (e) {
      print('❌ Erreur chargement waiting rooms: $e');
    }
  }

  // Obtenir la position actuelle (utilisé par addClient)
  Future<Position?> _getCurrentPosition() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return null;
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) return null;
      }
      if (permission == LocationPermission.deniedForever) return null;
      return await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
    } catch (e) {
      print("Erreur de géolocalisation: $e");
      return null;
    }
  }

  // Ajouter un client (signature harmonisée)
  Future<void> addClient(String name, [Position? position]) async {
    try {
      Position? pos = position;
      if (pos == null) {
        pos = await _getCurrentPosition();
        if (pos == null) throw Exception("Impossible d'obtenir la position");
      }
      print('🔍 Nombre de waiting_rooms disponibles: ${_waitingRooms.length}');
      final closestRoom = _findClosestWaitingRoom(pos.latitude, pos.longitude);
      if (closestRoom == null) {
        throw Exception("Aucune salle d'attente disponible");
      }
      print('📍 Salle la plus proche: ${closestRoom.name}');
      final client = Client(
        id: const Uuid().v4(),
        name: name,
        createdAt: DateTime.now(),
        lng: pos.longitude,
        lat: pos.latitude,
        waitingRoomId: closestRoom.id,
      );
      await _sqliteService.insertClient(client);
      print('💾 Client sauvegardé localement: ${client.name}');
      if (await _syncService.isOnline()) {
        try {
          await _supabaseService.addClient(client);
          print('☁️ Client synchronisé avec Supabase: ${client.name}');
        } catch (e) {
          print("⚠️ Impossible d'ajouter sur Supabase: $e");
        }
      }
      await loadClients();
    } catch (e) {
      print('❌ Erreur ajout client: $e');
      rethrow;
    }
  }


  // Modifier un client
  Future<void> updateClient(Client client) async {
    try {
      await _sqliteService.updateClient(client);

      if (await _syncService.isOnline()) {
        try {
          await _supabaseService.updateClient(client);
        } catch (e) {
          print('⚠️ Impossible de modifier sur Supabase: $e');
        }
      }

      await loadClients();
    } catch (e) {
      print('❌ Erreur modification client: $e');
      rethrow;
    }
  }

  // Supprimer un client
  Future<void> deleteClient(String id) async {
    try {
      await _sqliteService.deleteClient(id);

      if (await _syncService.isOnline()) {
        try {
          await _supabaseService.deleteClient(id);
        } catch (e) {
          print('⚠️ Impossible de supprimer sur Supabase: $e');
        }
      }

      await loadClients();
    } catch (e) {
      print('❌ Erreur suppression client: $e');
      rethrow;
    }
  }

  // Synchroniser
  Future<List<String>> synchronize() async {
    _isLoading = true;
    notifyListeners();
    try {
      final syncedIds = await _syncService.fullSync();
      await loadClients();
      await loadWaitingRooms();
      _isLoading = false;
      notifyListeners();
      return syncedIds;
    } catch (e) {
      print('❌ Erreur synchronisation: $e');
      _isLoading = false;
      notifyListeners();
      return [];
    }
  }

  // Trouver la waiting room la plus proche (Haversine)
  WaitingRoom? _findClosestWaitingRoom(double lat, double lng) {
    if (_waitingRooms.isEmpty) {
      print('⚠️ _findClosestWaitingRoom: Liste vide!');
      return null;
    }

    WaitingRoom? closest;
    double minDistance = double.infinity;

    for (var room in _waitingRooms) {
      final distance = _calculateDistance(lat, lng, room.latitude, room.longitude);
      print('📏 Distance vers ${room.name}: ${distance.toStringAsFixed(2)} km');
      
      if (distance < minDistance) {
        minDistance = distance;
        closest = room;
      }
    }

    return closest;
  }

  // Calcul de distance Haversine (en kilomètres)
  double _calculateDistance(double lat1, double lon1, double lat2, double lon2) {
    const double earthRadius = 6371; // Rayon de la Terre en km

    final dLat = _toRadians(lat2 - lat1);
    final dLon = _toRadians(lon2 - lon1);

    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_toRadians(lat1)) *
            cos(_toRadians(lat2)) *
            sin(dLon / 2) *
            sin(dLon / 2);

    final c = 2 * atan2(sqrt(a), sqrt(1 - a));

    return earthRadius * c;
  }

  double _toRadians(double degrees) {
    return degrees * pi / 180;
  }

  // Récupérer une waiting room par ID
  Future<WaitingRoom?> getWaitingRoomById(String id) async {
    return await _sqliteService.getWaitingRoomById(id);
  }

  // === EXPORT/IMPORT JSON/CSV ===
  // --- Clients ---
  String exportClientsToJson() {
    final list = _clients.map((c) => c.toJson()).toList();
    return JsonEncoder.withIndent('  ').convert(list);
  }

  Future<void> importClientsFromJson(String jsonStr) async {
    final List<dynamic> data = JsonDecoder().convert(jsonStr);
    for (var item in data) {
      final client = Client.fromJson(item as Map<String, dynamic>);
      await _sqliteService.insertClient(client);
    }
    await loadClients();
  }

  String exportClientsToCsv() {
    final header = 'id,name,created_at,lng,lat,waiting_room_id';
    final rows = _clients.map((c) =>
      '${c.id},${c.name},${c.createdAt.toIso8601String()},${c.lng},${c.lat},${c.waitingRoomId}'
    ).join('\n');
    return '$header\n$rows';
  }

  Future<void> importClientsFromCsv(String csvStr) async {
    final lines = csvStr.split('\n');
    for (var i = 1; i < lines.length; i++) {
      final cols = lines[i].split(',');
      if (cols.length < 6) continue;
      final client = Client(
        id: cols[0],
        name: cols[1],
        createdAt: DateTime.parse(cols[2]),
        lng: double.parse(cols[3]),
        lat: double.parse(cols[4]),
        waitingRoomId: cols[5],
      );
      await _sqliteService.insertClient(client);
    }
    await loadClients();
  }

  // --- WaitingRooms ---
  String exportRoomsToJson() {
    final list = _waitingRooms.map((r) => r.toJson()).toList();
    return JsonEncoder.withIndent('  ').convert(list);
  }

  Future<void> importRoomsFromJson(String jsonStr) async {
    final List<dynamic> data = JsonDecoder().convert(jsonStr);
    for (var item in data) {
      final room = WaitingRoom.fromJson(item as Map<String, dynamic>);
      await _sqliteService.insertWaitingRoom(room);
    }
    await loadWaitingRooms();
  }

  String exportRoomsToCsv() {
    final header = 'id,name,latitude,longitude';
    final rows = _waitingRooms.map((r) =>
      '${r.id},${r.name},${r.latitude},${r.longitude}'
    ).join('\n');
    return '$header\n$rows';
  }

  Future<void> importRoomsFromCsv(String csvStr) async {
    final lines = csvStr.split('\n');
    for (var i = 1; i < lines.length; i++) {
      final cols = lines[i].split(',');
      if (cols.length < 4) continue;
      final room = WaitingRoom(
        id: cols[0],
        name: cols[1],
        latitude: double.parse(cols[2]),
        longitude: double.parse(cols[3]),
      );
      await _sqliteService.insertWaitingRoom(room);
    }
    await loadWaitingRooms();
  }

}