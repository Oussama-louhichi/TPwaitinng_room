import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'supabase_service.dart';
import 'sqlite_service.dart';
import 'package:flutter/foundation.dart';

class SyncService {
  final SupabaseService _supabaseService = SupabaseService();
  final SQLiteService _sqliteService = SQLiteService();

  // Vérifier la connexion Internet
  Future<bool> isOnline() async {
    final connectivityResult = await Connectivity().checkConnectivity();
    return connectivityResult != ConnectivityResult.none;
  }

  // Flux de connexion
  Stream<bool> get connectivityStream => 
    Connectivity().onConnectivityChanged
      .map((result) => result != ConnectivityResult.none);

  // Synchroniser les waiting rooms depuis Supabase vers SQLite
  Future<List<String>> syncWaitingRooms() async {
    if (!await isOnline()) return [];

    try {
      print('🔄 Récupération des salles depuis Supabase...');
      // 1. Récupérer les salles de Supabase
      final supabaseRooms = await _supabaseService.fetchWaitingRooms();
      print('📥 ${supabaseRooms.length} salles récupérées depuis Supabase');
      
      // 2. Récupérer les salles locales pour comparaison
      final localRooms = await _sqliteService.getWaitingRooms();
      print('💾 ${localRooms.length} salles enregistrées localement');
      
      final List<String> syncedIds = [];
      int updatedCount = 0;
      int newCount = 0;

      // 3. Mettre à jour ou insérer les salles
      for (var room in supabaseRooms) {
        try {
          // Vérifier si la salle existe déjà localement
          final exists = localRooms.any((r) => r.id == room.id);
          
          if (exists) {
            // Mettre à jour la salle existante
            await _sqliteService.updateWaitingRoom(room);
            updatedCount++;
          } else {
            // Insérer la nouvelle salle
            await _sqliteService.insertWaitingRoom(room);
            newCount++;
          }
          syncedIds.add(room.id);
        } catch (e) {
          print('⚠️ Erreur lors de la synchronisation de la salle ${room.id}: $e');
          // Continuer avec les autres salles en cas d'erreur
        }
      }
      
      print('✅ Synchronisation terminée: $newCount nouvelles salles, $updatedCount mises à jour');
      return syncedIds;
    } catch (e) {
      print('❌ Erreur lors de la synchronisation des salles: $e');
      rethrow;
    }
  }

  // Synchroniser les clients locaux vers Supabase
  Future<List<String>> syncClientsToSupabase() async {
    if (!await isOnline()) {
      return [];
    }

    final syncedIds = <String>[];

    try {
      // Récupérer tous les clients locaux
      final localClients = await _sqliteService.getClients();

      for (var client in localClients) {
        try {
          // Vérifier si le client existe déjà sur Supabase
          final exists = await _supabaseService.clientExists(client.id);

          if (exists) {
            // Mettre à jour (Supabase a priorité mais on peut choisir)
            // Pour l'instant on ne fait rien si existe déjà
            print('Client ${client.id} existe déjà sur Supabase');
          } else {
            // Ajouter le nouveau client
            await _supabaseService.addClient(client);
            syncedIds.add(client.id);
            print('Client ${client.id} synchronisé avec succès');
          }
        } catch (e) {
          print('Erreur sync client ${client.id}: $e');
        }
      }
    } catch (e) {
      print('Erreur lors de la synchronisation: $e');
    }

    return syncedIds;
  }

  // Synchroniser les clients depuis Supabase vers SQLite
  Future<void> syncClientsFromSupabase() async {
    if (!await isOnline()) return;

    try {
      final supabaseClients = await _supabaseService.fetchClients();

      for (var client in supabaseClients) {
        await _sqliteService.insertClient(client);
      }
    } catch (e) {
      print('Erreur sync clients from Supabase: $e');
    }
  }

  // Synchroniser les clients (alias pour compatibilité)
  Future<List<String>> syncClients() async {
    final syncedToSupabase = await syncClientsToSupabase();
    await syncClientsFromSupabase();
    return syncedToSupabase;
  }

  // Méthode factice pour la file d'attente de suppression (simplifiée pour l'instant)
  Future<List<String>> processDeleteQueue() async {
    // Implémentation simplifiée - dans une vraie app, on gérerait une file d'attente
    return [];
  }

  // Synchronisation complète (bidirectionnelle)
  Future<List<String>> fullSync() async {
    if (!await isOnline()) {
      return [];
    }

    final syncedIds = <String>[];
    
    try {
      // Sync waiting rooms
      syncedIds.addAll(await syncWaitingRooms());
      
      // Sync clients
      syncedIds.addAll(await syncClients());
      
      return syncedIds;
    } catch (e) {
      print('Erreur lors de la synchronisation complète: $e');
      rethrow;
    }
  }
}
