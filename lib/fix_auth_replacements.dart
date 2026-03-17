// This file documents the auth replacement pattern needed
// All instances of: _supabase.auth.currentUser?.id
// Should be replaced with: AuthService.getCurrentUserId()

// The issue is that on mobile, after app restart, Supabase.auth.currentUser is null
// even though Firebase has the session. AuthService.getCurrentUserId() handles both cases:
// 1. Returns Supabase user ID if session exists
// 2. Falls back to Firebase UID aliased as user ID
// 3. Restores Supabase session if credentials are saved

// Files affected:
// - lib/services/document_service.dart (11 instances)
// - lib/services/folder_service.dart (4 instances)
// - lib/services/feedback_service.dart (5 instances)
// - lib/services/activity_service.dart (7 instances)
// - lib/services/user_preference_service.dart (2 instances)
