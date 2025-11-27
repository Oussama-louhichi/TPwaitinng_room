import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:waiting_room_app/providers/client_provider.dart';
import 'package:waiting_room_app/screens/room_list_screen.dart';
import 'package:waiting_room_app/screens/visualisation_page.dart';
import 'package:waiting_room_app/services/sqlite_service.dart';
import 'package:waiting_room_app/services/supabase_service.dart';
import 'package:waiting_room_app/services/sync_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Configuration Supabase
  await Supabase.initialize(
    url: 'https://afcnlpbnouoihnkyzjqt.supabase.co',
    anonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImFmY25scGJub3VvaWhua3l6anF0Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3NjAyMDAxOTYsImV4cCI6MjA3NTc3NjE5Nn0.HC4FhyHwJe8hBp6O1lD0timfMBXbz9wgB8jCyemb3Lg',
  );

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider(create: (_) => SQLiteService()),
        Provider(create: (_) => SupabaseService()),
        Provider(create: (_) => SyncService()),
        ChangeNotifierProvider(
          create: (context) => ClientProvider(
            sqliteService: context.read<SQLiteService>(),
            supabaseService: context.read<SupabaseService>(),
            syncService: context.read<SyncService>(),
          )..initialize(),
        ),
      ],
      child: MaterialApp(
        title: 'Gestion des Salles d\'Attente',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          primarySwatch: Colors.blue,
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        ),
        routes: {
          '/visualisation': (context) => const VisualisationPage(),
        },
        home: const RoomListScreen(),
      ),
    );
  }
}