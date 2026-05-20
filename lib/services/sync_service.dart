// lib/services/sync_service.dart

import 'dart:convert';
import 'package:uuid/uuid.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

// IMPORTANT: Update these imports to match your actual project folder structure!
import '../models/daily_report_model.dart';
import '../services/database_helper.dart';
import '../models/user_model.dart';

class SyncService {
  static final SyncService _instance = SyncService._internal();

  factory SyncService() {
    return _instance;
  }

  SyncService._internal();

  final supabase = Supabase.instance.client;

  Future<void> _checkAndSync() async {
    final results = await Connectivity().checkConnectivity();
    if (results.contains(ConnectivityResult.mobile) ||
        results.contains(ConnectivityResult.wifi)) {
      syncAllPendingReports();
    }
  }

  // Background listener to sync data to supabase
  void initializeAutoSync() {
    debugPrint("📡 Initializing Auto-Sync Listener...");

    // 1. Check on App Startup
    _checkAndSync();

    // 2. Listen for Network Changes while the app is open
    // Note: Newer versions of connectivity_plus return a List of states
    Connectivity().onConnectivityChanged.listen((
      List<ConnectivityResult> results,
    ) {
      if (results.contains(ConnectivityResult.mobile) ||
          results.contains(ConnectivityResult.wifi)) {
        debugPrint(
          "🌍 Internet connection detected! Triggering background sync...",
        );
        syncAllPendingReports();
      }
    });
  }

  // ==========================================
  // INSTANT SYNC - Attempt instant sync but if it fails, it keeps the record in the local storage
  // ==========================================
  Future<bool> syncReportToCloud(DailyReportModel report) async {
    try {
      debugPrint("🚀 Attempting instant sync for report: ${report.reportId}");

      await _pushSingleReportToSupabase(report);

      // If successful, delete it from the SQLite database
      final db = await DatabaseHelper.instance.database;
      await db.delete(
        'local_reports',
        where: 'report_id = ?',
        whereArgs: [report.reportId],
      );

      debugPrint("✅ Instant sync successful!");
      return true;
    } catch (e) {
      debugPrint("⚠️ Instant sync failed, keeping in local storage. Error: $e");
      return false;
    }
  }

  // ==========================================
  // BATCH SYNC - To loop through SQLite when the internet comes back.
  // ==========================================
  Future<void> syncAllPendingReports() async {
    debugPrint("=== BATCH SYNC STARTED ===");

    final db = await DatabaseHelper.instance.database;
    final List<Map<String, dynamic>> localData = await db.query(
      'local_reports',
    );

    if (localData.isEmpty) {
      debugPrint("No reports pending synchronization.");
      return;
    }

    debugPrint("Found ${localData.length} local report(s) to sync.");

    for (var row in localData) {
      try {
        // Rebuild the Dart object from the SQLite JSON strings
        final report = _decodeReportFromSqlite(row);

        // Push to Supabase
        await _pushSingleReportToSupabase(report);

        // If successful, delete from SQLite
        await db.delete(
          'local_reports',
          where: 'report_id = ?',
          whereArgs: [report.reportId],
        );
        debugPrint(
          "✅ Report ${report.reportId} synced and removed from local cache.",
        );
      } catch (e) {
        debugPrint("❌ Sync failed for report ${row['report_id']}: $e");
      }
    }
    debugPrint("=== BATCH SYNC FINISHED ===");
  }

  // ==========================================
  // HELPER METHODS
  // ==========================================

  /// The relational logic to insert data into Supabase tables
  Future<void> _pushSingleReportToSupabase(DailyReportModel report) async {
    // A. Insert parent report
    await supabase.from('daily_reports').insert({
      'id': report.reportId,
      'project_id': report.selectedProjectId,
      'date': report.date.toIso8601String(),
      'author_id': report.author.userId, // Adjust based on your AppUser model
      'tasks_completed': report.tasksCompleted,
    });

    // B. Insert labor logs
    if (report.laborEntries.isNotEmpty) {
      final laborPayload = report.laborEntries
          .map(
            (labor) => {
              'report_id': report.reportId,
              'staff_id': labor.staffId,
              'hours_worked': labor.hoursWorked,
            },
          )
          .toList();
      await supabase.from('labor_logs').insert(laborPayload);
    }

    // C. Insert equipment logs
    if (report.equipments.isNotEmpty) {
      final equipmentPayload = report.equipments
          .map(
            (eq) => {
              'report_id': report.reportId,
              'equipment_id': eq.isInternal ? eq.equipmentId : null,
              'manual_name': eq.isInternal ? null : eq.equipmentName,
              'renter_name': eq.renterName,
            },
          )
          .toList();
      await supabase.from('equipment_logs').insert(equipmentPayload);
    }
  }

  /// Decodes the SQLite row (where lists are JSON strings) into our Dart model
  DailyReportModel _decodeReportFromSqlite(Map<String, dynamic> row) {
    return DailyReportModel(
      reportId: row['report_id'],
      date: DateTime.parse(row['date']),

      // Decode nested objects from JSON
      author: row['author'] != null
          ? AppUser.fromJson(jsonDecode(row['author']))
          : AppUser(
              userId: const Uuid().v4(),
              username: "tifaky",
              fullName: "tifaky",
            ),

      selectedProjectId: row['project_id'],
      siteName: row['site_name'],

      // Decode lists of strings
      tasksCompleted: List<String>.from(jsonDecode(row['tasks_completed'])),

      // Decode lists of objects
      laborEntries:
          (jsonDecode(row['labor_entries']) as List) // FIXED: was labor_logs
              .map((e) => LaborEntry.fromJson(e))
              .toList(),
      equipments: (jsonDecode(row['equipments']) as List)
          .map((e) => Equipment.fromJson(e))
          .toList(),
      consumableMaterials: (jsonDecode(row['consumable_materials']) as List)
          .map((e) => MaterialEntry.fromJson(e))
          .toList(),
      transportLogs: (jsonDecode(row['transport_logs']) as List)
          .map((e) => TransportLog.fromJson(e))
          .toList(),

      // NOTE: If you have consumable_materials or transport_logs, decode them here too!
    );
  }
}
