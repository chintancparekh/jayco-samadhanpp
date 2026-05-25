# Supabase Configuration & DNS Resolution Troubleshooting

## Current Configuration Issue

### Error in Logs:
```
Failed host lookup: 'beidljmokokovnaxx.supabase.co'
```

### Configured URL in Code:
```
https://beidzljmokgokovpnaxx.supabase.co
```

⚠️ **POTENTIAL MISMATCH DETECTED**

The URL in error logs looks corrupted or different from the config. This suggests:
1. DNS resolution failure for the Supabase domain
2. Possible typo or corruption in the URL
3. Network environment blocking the domain

## Verification Steps (For User to Check)

### Step 1: Verify Supabase Credentials
1. Go to your Supabase project dashboard
2. Navigate to Settings > API
3. Copy the exact Project URL (format: `https://xxxxx.supabase.co`)
4. Verify it matches the URL in `lib/config/supabase_config.dart`

### Step 2: Test URL in Browser
1. Paste your Supabase URL into browser address bar
2. Should show Supabase login page or error (not DNS failure)
3. If DNS fails in browser too, it's a network/DNS issue

### Step 3: Check Network/Firewall
- Is your network blocking supabase.co domain?
- Try on different network (mobile hotspot vs WiFi)
- Check if corporate firewall is blocking the domain

### Step 4: Verify anon key
- Supabase project URL: ✓ Must start with https://
- Supabase anon key: ✓ Must be a valid JWT token
- Both must be from the same Supabase project

## Supabase Configuration File

**File:** `lib/config/supabase_config.dart`

```dart
class SupabaseConfig {
  static const String supabaseUrl = 'https://beidzljmokgokovpnaxx.supabase.co';
  
  static const String supabaseAnonKey =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImJlaWR6bGptb2tnb2tvdnBuYXh4Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3Njc2MDg5NjQsImV4cCI6MjA4MzE4NDk2NH0.77U68fnoOGSw8EvuYMUoKJZQaUmgLhntHRKmyJLAPvM';
}
```

## If Supabase URL is Incorrect

Update `lib/config/supabase_config.dart`:

```dart
// Example (replace with YOUR actual Supabase credentials):
class SupabaseConfig {
  // Get from: Supabase Dashboard > Settings > API > Project URL
  static const String supabaseUrl = 'https://your-project-id.supabase.co';

  // Get from: Supabase Dashboard > Settings > API > anon public
  static const String supabaseAnonKey =
      'your-actual-anon-key-here';
}
```

## Database Setup Verification

### Required Tables:
1. **business_documents** - stores document metadata
   - Fields: id, user_id, file_name, document_type, storage_path, file_size, folder_id, uploaded_at
   
2. **document_folders** - stores folder structure
   - Fields: id, user_id, name, parent_folder_id, created_at

3. **feedback** - stores user feedback
   - Fields: id, user_id, issue_type, comment, created_at, status

### Required Storage Bucket:
- **documents** - public or private bucket for file storage
  - RLS policies must allow authenticated users to read/write their own files

### Run Setup Script:
Use the SQL setup file: `SUPABASE_DATABASE_SETUP.sql`

```bash
# In Supabase dashboard > SQL Editor:
# 1. Create new query
# 2. Copy contents of SUPABASE_DATABASE_SETUP.sql
# 3. Run the query
```

## After Fixing Configuration

### 1. Clear App Cache
```bash
# Flutter clean & rebuild
flutter clean
flutter pub get
flutter run
```

### 2. Test Connectivity
- App should reach Supabase on startup
- ConnectivityService will log success/failure
- Documents page should load data

### 3. Check Logs
Look for:
```
✓ Supabase client initialized
✓ Supabase connection OK
✓ Loaded X documents and Y folders
```

## Common Issues & Solutions

| Issue | Solution |
|-------|----------|
| DNS lookup fails for supabase.co | Check network/firewall, try different network |
| 401 Unauthorized | Verify anon key is correct and not expired |
| 403 Forbidden | Check RLS policies in Supabase database |
| Connection timeout | Increase timeout in ConnectivityService.testSupabaseConnection() |
| "Token expired" | Clear app cache, restart app |

## Debug URL Test

Add this to `ConnectivityService.testSupabaseConnection()` for debugging:

```dart
// DEBUG: Log the exact URL being used
print('DEBUG CONNECTIVITY: Supabase URL: ${Supabase.instance.client.supabaseUrl}');
print('DEBUG CONNECTIVITY: Supabase key exists: ${Supabase.instance.client.supabaseKey.isNotEmpty}');
```

## Production vs Development

### Development (Current):
- Using Supabase cloud (may have regional DNS issues)
- Anon key is public (expected in public projects)

### Production Considerations:
- Use environment variables for credentials (not in code)
- Implement proper API key rotation
- Consider local Supabase docker for testing

## Reference Files

- Configuration: `lib/config/supabase_config.dart`
- Connectivity Service: `lib/services/connectivity_service.dart`
- Database Setup: `SUPABASE_DATABASE_SETUP.sql`
- Document Service: `lib/services/document_service.dart`
- Folder Service: `lib/services/folder_service.dart`

## Next Step

1. ✅ Verify Supabase URL in configuration
2. ✅ Check that URL works in browser
3. ✅ Ensure database tables exist
4. ✅ Test connectivity with new ConnectivityService
5. 📱 Run app and check console logs for "✓ Supabase connection OK"
