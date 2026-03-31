import 'dart:async';
import 'dart:convert' show jsonEncode;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class LocalStorageService {
  static final LocalStorageService _instance = LocalStorageService._internal();
  static Database? _database;
  static bool _initialized = false;
  static final bool _isWebPlatform = kIsWeb;

  factory LocalStorageService() {
    return _instance;
  }

  LocalStorageService._internal();

  static Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    // Initialization will happen lazily when database is first accessed
  }

  Future<Database> get database async {
    if (_isWebPlatform) {
      throw Exception('LocalStorage not supported on web platform');
    }
    _database ??= await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    try {
      final dbPath = await getDatabasesPath();
      final path = join(dbPath, 'jayco_app.db');

      return await openDatabase(
        path,
        version: 1,
        onCreate: _onCreate,
      );
    } catch (e) {
      print('Error initializing database: $e');
      rethrow;
    }
  }

  Future<void> _onCreate(Database db, int version) async {
    // Feedback drafts table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS feedback_drafts (
        id TEXT PRIMARY KEY,
        comment_text TEXT NOT NULL,
        sentiment TEXT NOT NULL,
        attachment_paths TEXT,
        linked_documents TEXT,
        status TEXT DEFAULT 'pending_sync',
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    // Activities table (local cache only)
    await db.execute('''
      CREATE TABLE IF NOT EXISTS activities (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        action_type TEXT NOT NULL,
        action_description TEXT,
        metadata TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    print('DEBUG LOCAL_DB: Database initialized');
  }

  // =========================================================================
  // FEEDBACK DRAFTS
  // =========================================================================

  Future<void> saveFeedbackDraft({
    required String id,
    required String commentText,
    required String sentiment,
    required List<String> attachmentPaths,
    List<Map<String, dynamic>>? linkedDocuments,
  }) async {
    try {
      final db = await database;

      // Convert linked documents to JSON string for storage
      String? linkedDocsJson;
      if (linkedDocuments != null && linkedDocuments.isNotEmpty) {
        linkedDocsJson = jsonEncode(linkedDocuments);
      }

      await db.insert(
        'feedback_drafts',
        {
          'id': id,
          'comment_text': commentText,
          'sentiment': sentiment,
          'attachment_paths': attachmentPaths.join('|'),
          'linked_documents': linkedDocsJson,
          'status': 'pending_sync',
          'created_at': DateTime.now().toIso8601String(),
          'updated_at': DateTime.now().toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      print('DEBUG LOCAL_DB: Feedback draft saved: $id');
    } catch (e) {
      print('Error saving feedback draft: $e');
    }
  }

  Future<List<Map<String, dynamic>>> getPendingFeedbackDrafts() async {
    try {
      final db = await database;
      final result = await db.query(
        'feedback_drafts',
        where: 'status = ?',
        whereArgs: ['pending_sync'],
        orderBy: 'created_at DESC',
      );
      print(
          'DEBUG LOCAL_DB: Retrieved ${result.length} pending feedback drafts');
      return result;
    } catch (e) {
      print('Error getting pending feedback: $e');
      return [];
    }
  }

  Future<void> markFeedbackAsSynced(String id) async {
    try {
      final db = await database;
      await db.update(
        'feedback_drafts',
        {'status': 'synced', 'updated_at': DateTime.now().toIso8601String()},
        where: 'id = ?',
        whereArgs: [id],
      );
      print('DEBUG LOCAL_DB: Marked feedback as synced: $id');
    } catch (e) {
      print('Error marking feedback as synced: $e');
    }
  }

  Future<void> deleteFeedbackDraft(String id) async {
    try {
      final db = await database;
      await db.delete(
        'feedback_drafts',
        where: 'id = ?',
        whereArgs: [id],
      );
      print('DEBUG LOCAL_DB: Deleted feedback draft: $id');
    } catch (e) {
      print('Error deleting feedback draft: $e');
    }
  }

  // =========================================================================
  // ACTIVITIES
  // =========================================================================

  Future<void> logActivity({
    required String id,
    required String userId,
    required String actionType,
    required String description,
    Map<String, dynamic>? metadata,
  }) async {
    try {
      final db = await database;
      await db.insert(
        'activities',
        {
          'id': id,
          'user_id': userId,
          'action_type': actionType,
          'action_description': description,
          'metadata': metadata != null ? _encodeMap(metadata) : null,
          'created_at': DateTime.now().toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      print('DEBUG LOCAL_DB: Activity logged: $actionType - $description');
    } catch (e) {
      print('Error logging activity: $e');
    }
  }

  Future<List<Map<String, dynamic>>> getRecentActivities(
      {required String userId, int limit = 50}) async {
    try {
      final db = await database;
      final result = await db.query(
        'activities',
        where: 'user_id = ?',
        whereArgs: [userId],
        orderBy: 'created_at DESC',
        limit: limit,
      );
      return result;
    } catch (e) {
      print('Error getting activities: $e');
      return [];
    }
  }

  Future<void> clearActivities({required String userId}) async {
    try {
      final db = await database;
      await db.delete(
        'activities',
        where: 'user_id = ?',
        whereArgs: [userId],
      );
      print('DEBUG LOCAL_DB: Cleared activities for user: $userId');
    } catch (e) {
      print('Error clearing activities: $e');
    }
  }

  Future<void> deleteOldActivities({
    required String userId,
    required Duration olderThan,
  }) async {
    try {
      final db = await database;
      final cutoffDate = DateTime.now().subtract(olderThan);
      await db.delete(
        'activities',
        where: 'user_id = ? AND created_at < ?',
        whereArgs: [userId, cutoffDate.toIso8601String()],
      );
      print('DEBUG LOCAL_DB: Deleted old activities older than $olderThan');
    } catch (e) {
      print('Error deleting old activities: $e');
    }
  }

  String _encodeMap(Map<String, dynamic> map) {
    return map.entries.map((e) => '${e.key}=${e.value}').join('&');
  }

  Future<void> close() async {
    final db = _database;
    if (db != null) {
      await db.close();
      _database = null;
    }
  }
}
