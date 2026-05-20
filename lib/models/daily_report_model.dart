import 'dart:convert';

import '../models/user_model.dart';
import 'package:easy_localization/easy_localization.dart';

// Climate options

enum EmploymentType { internal, external }

enum WeatherCondition { sunny, mild, rainy }

extension WeatherConditionExtension on WeatherCondition {
  String get translatedName {
    switch (this) {
      case WeatherCondition.sunny:
        return 'report.climate.sunny'.tr();
      case WeatherCondition.mild:
        return 'report.climate.mild'.tr();
      case WeatherCondition.rainy:
        return 'report.climate.rainy'.tr();
    }
  }
}

// External Equipment class
class Equipment {
  String? equipmentId;
  String equipmentName;
  bool isInternal; // true for internal, false for external
  String? renterName;

  Equipment({
    this.equipmentId,
    required this.equipmentName,
    this.isInternal = true,
    this.renterName,
  });

  // For Supabase
  Map<String, dynamic> toJson() => {
    'equipment_id': isInternal ? equipmentId : null,
    'equipment_name': equipmentName,
    'is_internal': isInternal,
    'renter_name': renterName,
  };

  // For SQLite
  Map<String, dynamic> toSqliteJson() => {
    'equipment_id': equipmentId,
    'equipment_name': equipmentName,
    'is_internal': isInternal,
    'renter_name': renterName,
  };

  // From SQLite
  factory Equipment.fromJson(Map<String, dynamic> json) => Equipment(
    equipmentId: json['equipment_id'],
    equipmentName: json['equipment_name'],
    isInternal: json['is_internal'] == true || json['is_internal'] == 1,
    renterName: json['renter_name'],
  );
}

class TransportLog {
  String type; // "8x4" or "6x4"
  int tripCount;
  String workDescription; // "Site debris", "Material delivery", etc.

  TransportLog({
    required this.type,
    required this.tripCount,
    required this.workDescription,
  });

  // For Database/JSON conversion
  Map<String, dynamic> toJson() => {
    'type': type,
    'trip_count': tripCount,
    'work_description': workDescription,
  };

  // For SQLite (Identical to Supabase in this case, but good for standardization)
  Map<String, dynamic> toSqliteJson() => {
    'type': type,
    'trip_count': tripCount,
    'work_description': workDescription,
  };

  // From SQLite
  factory TransportLog.fromJson(Map<String, dynamic> json) => TransportLog(
    type: json['type'],
    tripCount: json['trip_count'],
    workDescription: json['work_description'],
  );
}

class MaterialEntry {
  final String? materialId;
  final String name;
  final double quantity;
  final String source;

  MaterialEntry({
    this.materialId,
    required this.name,
    required this.quantity,
    required this.source,
  });

  // 1. For Supabase
  Map<String, dynamic> toJson() => {
    'material_id': materialId,
    'name': name,
    'quantity': quantity,
    'source': source,
  };

  // 2. For SQLite
  Map<String, dynamic> toSqliteJson() => {
    'material_id': materialId,
    'name': name,
    'quantity': quantity,
    'source': source,
  };

  // 3. From SQLite
  factory MaterialEntry.fromJson(Map<String, dynamic> json) => MaterialEntry(
    materialId: json['material_id'],
    name: json['name'],
    quantity: (json['quantity'] ?? 0)
        .toDouble(), // Safe fallback for SQLite numbers
    source: json['source'],
  );
}

class LaborEntry {
  final String? staffId; // The UUID from the 'staff' table
  final String fullName; // For UI display
  final EmploymentType type;
  final double hoursWorked; // Matches DECIMAL(4,2) in DB
  final String? agencyName;

  LaborEntry({
    this.staffId,
    required this.fullName,
    required this.type,
    this.hoursWorked = 8.0,
    this.agencyName,
  });

  // 1. For Supabase
  Map<String, dynamic> toJson() => {
    'staff_id': staffId,
    'hours_worked': hoursWorked,
  };

  // 2. For SQLite (Saves everything so we can rebuild it)
  Map<String, dynamic> toSqliteJson() => {
    'staff_id': staffId,
    'full_name': fullName,
    'type': type.name,
    'hours_worked': hoursWorked,
    'agency_name': agencyName,
  };

  // 3. From SQLite
  factory LaborEntry.fromJson(Map<String, dynamic> json) {
    return LaborEntry(
      staffId: json['staff_id'],
      fullName: json['full_name'] ?? 'Unknown',
      // Find the enum from the string, default to the first one if it fails
      type: EmploymentType.values.firstWhere(
        (e) => e.name == json['type'],
        orElse: () => EmploymentType.values.first,
      ),
      hoursWorked: (json['hours_worked'] ?? 8.0).toDouble(),
      agencyName: json['agency_name'],
    );
  }
}

// Main Report Model
class DailyReportModel {
  // Metadata
  String reportId; // UUID for this report
  DateTime date;
  WeatherCondition climate;
  String siteName;
  String selectedProjectId; // UUID linking to the 'projects' table
  final AppUser author;

  // List of Strings (Simple)
  // List<String> internalManpower;
  List<String> imagePaths;
  List<String> tasksCompleted;
  List<MaterialEntry> consumableMaterials;

  // Lists of Objects (Complex)
  List<LaborEntry> laborEntries;
  List<Equipment> equipments;
  List<TransportLog> transportLogs;

  DailyReportModel({
    required this.reportId,
    required this.date,
    required this.siteName,
    required this.author,
    required this.selectedProjectId,
    this.climate = WeatherCondition.sunny, // Default
    this.laborEntries = const [],
    this.equipments = const [],
    this.consumableMaterials = const [],
    this.transportLogs = const [],
    this.imagePaths = const [],
    this.tasksCompleted = const [],
  });

  // --------------------------------------------------------
  // 1. FOR SUPABASE (Cloud Syncing)
  // Keeps lists as actual Dart Lists for text[] or relational inserts
  // --------------------------------------------------------
  Map<String, dynamic> toJson() {
    return {
      'report_id': reportId,
      'date': date.toIso8601String(),
      'author': author.toJson(),
      'climate': climate.name,
      'project_id': selectedProjectId,

      'labor_entries': laborEntries.map((e) => e.toJson()).toList(),
      'equipments': equipments.map((e) => e.toJson()).toList(),
      'consumable_materials': consumableMaterials
          .map((e) => e.toJson())
          .toList(),
      'transport_logs': transportLogs.map((e) => e.toJson()).toList(),
      'image_paths': imagePaths,
      'tasks_completed': tasksCompleted,
    };
  }

  // --------------------------------------------------------
  // 2. FOR SQLITE (Offline Local Saving)
  // Converts all lists to encoded strings using the internal toSqliteJson
  // --------------------------------------------------------
  Map<String, dynamic> toSqliteJson() {
    return {
      'report_id': reportId,
      'date': date.toIso8601String(),
      'author': jsonEncode(author.toJson()), // Store only the user JSON
      'climate': climate.name,
      'project_id': selectedProjectId,

      // FIXED: Now mapping using e.toSqliteJson() instead of e.toJson()
      'labor_entries': jsonEncode(
        laborEntries.map((e) => e.toSqliteJson()).toList(),
      ),
      'equipments': jsonEncode(
        equipments.map((e) => e.toSqliteJson()).toList(),
      ),
      'consumable_materials': jsonEncode(
        consumableMaterials.map((e) => e.toSqliteJson()).toList(),
      ),
      'transport_logs': jsonEncode(
        transportLogs.map((e) => e.toSqliteJson()).toList(),
      ),

      'image_paths': jsonEncode(imagePaths),
      'tasks_completed': jsonEncode(tasksCompleted),
    };
  }
}
