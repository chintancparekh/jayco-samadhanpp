# Testing Guide - Connectivity & Data Loading Fixes

## Pre-Test Checklist

### 1. Verify Supabase Configuration ✓
- [ ] Confirm Supabase URL is correct in `lib/config/supabase_config.dart`
- [ ] Confirm anon key is correct and not expired
- [ ] Test URL works in browser (should resolve without DNS errors)

### 2. Verify Database Setup ✓
- [ ] `business_documents` table exists with user_id, file_name, folder_id columns
- [ ] `document_folders` table exists with user_id, name, parent_folder_id columns
- [ ] `documents` storage bucket exists and is accessible
- [ ] RLS policies allow authenticated users to access their own data

### 3. Clean Build
```bash
flutter clean
flutter pub get
flutter run
```

## Test Scenario 1: Normal Operation (Good Connection)

**Objective:** Verify app loads documents and folders normally

**Steps:**
1. Launch app on device with good internet connection
2. Sign up or sign in with test account
3. Navigate to Documents tab

**Expected Results:**
- ✓ No error messages
- ✓ Folders list shows any existing folders
- ✓ Documents list shows any uploaded documents
- ✓ Console logs show:
  ```
  DEBUG INIT: ✓ Supabase client initialized
  DEBUG LOAD: Testing Supabase connection...
  DEBUG CONNECTIVITY: ✓ Supabase connection OK
  DEBUG LOAD: ✓ Loaded X documents and Y folders
  ```

**If it Fails:**
- Check Supabase URL and credentials
- Check network connectivity
- Look for specific error in console logs

---

## Test Scenario 2: No Internet Connection

**Objective:** Verify proper error message when offline

**Steps:**
1. Disable WiFi and mobile data
2. Launch app (or while on Documents page, disable connection)
3. Try to load documents

**Expected Results:**
- ✓ Error message appears: "No internet connection. Please check your network and try again."
- ✓ Message displays for 5 seconds
- ✓ Documents page shows loading state then empty
- ✓ Console logs:
  ```
  DEBUG LOAD: Checking connectivity...
  ERROR LOAD: No internet connection
  ```

---

## Test Scenario 3: Supabase Connection Failure (Simulated)

**Objective:** Verify retry logic with exponential backoff

**Steps:**
1. Temporarily block Supabase domain:
   - **Android:** Use Charles proxy or block via firewall
   - **iOS:** Use Charles proxy or network settings
   - **Web:** Use DevTools Network throttling or block domain

2. Try to load documents
3. Watch console for retry attempts

**Expected Results:**
- ✓ Error message: "Unable to connect to server. Please check your connection and try again."
- ✓ Console shows 3 retry attempts:
  ```
  DEBUG CONNECTIVITY: Testing Supabase connection (attempt 1/3)
  DEBUG CONNECTIVITY: Testing Supabase connection (attempt 2/3)
  [Wait 500ms shown in logs or code]
  DEBUG CONNECTIVITY: Testing Supabase connection (attempt 3/3)
  [Wait 1000ms]
  ERROR CONNECTIVITY: All retry attempts failed
  ```

**Note:** This test requires network manipulation tools. Skip if not available.

---

## Test Scenario 4: Recovery After Connection Restored

**Objective:** Verify app recovers when connection is restored

**Steps:**
1. Disable internet connection (same as Scenario 2)
2. See error message
3. Re-enable internet connection
4. Pull-to-refresh on Documents page (or navigate away and back)

**Expected Results:**
- ✓ Data loads successfully on retry
- ✓ No error message (or cleared)
- ✓ Folders and documents display
- ✓ Console shows successful connection on second attempt

---

## Test Scenario 5: Create Folder (Tests Both Load & Write)

**Objective:** Verify folder operations work with improved connectivity

**Steps:**
1. On Documents page, tap "Create Folder" button
2. Enter folder name "Test Folder"
3. Tap "Create"

**Expected Results:**
- ✓ Success message: "Folder created successfully!"
- ✓ New folder appears in list immediately
- ✓ Console shows:
  ```
  DEBUG FOLDERS: Folder created successfully: [folder-id]
  ```

**If it Fails:**
- Check RLS policies allow folder creation
- Verify user_id is properly set
- Check database connection

---

## Test Scenario 6: Upload Document (Tests Storage & Database)

**Objective:** Verify document upload works with improved connectivity

**Steps:**
1. On Documents page, tap "Upload Document"
2. Select any PDF or image file
3. Select folder or Root
4. Select document type
5. Tap "Upload"

**Expected Results:**
- ✓ Upload progress shown
- ✓ Success message: "Document uploaded successfully!"
- ✓ Document appears in list
- ✓ Console shows:
  ```
  DEBUG UPLOAD: Starting upload for file: [filename]
  DEBUG UPLOAD: ✓ Upload to storage successful
  DEBUG UPLOAD: ✓ Database record created successfully
  ```

---

## Test Scenario 7: Feedback Page (Tests Comment Retrieval)

**Objective:** Verify comments/feedback load with retry logic

**Steps:**
1. Navigate to Feedback tab
2. Wait for page to load
3. Scroll through feedback history

**Expected Results:**
- ✓ Feedback history loads without errors
- ✓ Documents dropdown shows available documents
- ✓ Console shows:
  ```
  DEBUG FEEDBACK: Loaded X available documents
  ```

---

## Test Scenario 8: Error Message Duration

**Objective:** Verify error messages display for appropriate duration

**Steps:**
1. Trigger an error (any of the scenarios above)
2. Watch error message
3. Count seconds until it disappears

**Expected Results:**
- ✓ Critical errors (no connection, Supabase fail): 5 seconds
- ✓ Other errors: 3 seconds
- ✓ Success messages: 3 seconds

---

## Console Log Indicators

### ✓ Success Indicators (Look for these)
```
✓ Supabase client initialized
✓ Supabase connection OK
✓ Loaded X documents and Y folders
✓ Folder created successfully
✓ Document uploaded successfully
✓ Database record created successfully
```

### ⚠️ Warning Indicators (May be non-critical)
```
DEBUG AUTH INIT WARNING: Supabase sync failed
DEBUG INIT: Initializing [service]...
DEBUG LOAD: Retrying in Xms...
```

### ❌ Error Indicators (Investigate These)
```
ERROR CONNECTIVITY: No internet connection
ERROR LOAD: All retry attempts failed
ERROR: Failed host lookup
ERROR: 401 Unauthorized
ERROR: 403 Forbidden
ERROR: Database error
```

---

## Device-Specific Testing

### Android Specific
- [ ] Test on Android 11+ (permission handling)
- [ ] Test with Storage permission denied initially
- [ ] Test on 4G connection (variable speeds)

### iOS Specific
- [ ] Test on iOS 14+ 
- [ ] Test with camera permission denied initially
- [ ] Verify no crashes on foreground/background transitions

### Web Specific
- [ ] Test on Chrome, Firefox, Safari
- [ ] Test with throttled network (DevTools)
- [ ] Verify file picker works correctly

---

## Rollback Procedure

If issues arise, rollback these changes:

1. Revert `lib/main.dart` - restore anonymous Supabase login
2. Revert `lib/services/auth_service.dart` - restore old initializeAuth()
3. Remove retry loops from `lib/services/document_service.dart`
4. Remove retry loops from `lib/services/folder_service.dart`
5. Delete `lib/services/connectivity_service.dart`
6. Remove ConnectivityService import from documents_page.dart
7. Revert connectivity checks in _loadDocuments()

```bash
git revert [commit-hash]
# Or manually restore from backup
```

---

## Performance Metrics to Monitor

Track these metrics before and after fixes:

- **Document Load Time:** Time from tap to data displayed
  - Before: ? seconds
  - After: ? seconds (should be similar with retries)

- **Error Recovery Time:** Time from connection restored to data loaded
  - Before: Manual refresh needed
  - After: Automatic retry with backoff

- **Memory Usage:** RAM consumed during operations
  - Before: ? MB
  - After: ? MB (should be similar)

- **Battery Impact:** Battery drain during 10 min session
  - Before: ? mAh
  - After: ? mAh (similar, retries shouldn't significantly impact)

---

## Success Criteria

The fix is successful if:

✅ App loads normally on good connection
✅ Proper error message shown on no connection  
✅ Retry logic works (can see in logs)
✅ App recovers when connection restored
✅ Documents and folders load correctly
✅ No silent failures
✅ Error messages are user-friendly
✅ All device types tested

---

## Troubleshooting

### "Still seeing empty documents page"
1. Check console for specific error
2. Verify Supabase URL and key are correct
3. Confirm user is authenticated (should see email in profile)
4. Check if business_documents table exists and has data

### "Error messages not appearing"
1. Verify _showErrorMessage() is being called
2. Check that context is still valid
3. Look for ScaffoldMessenger errors in console

### "Retry logic not working"
1. Verify maxRetries parameter is being passed (default 3)
2. Check console for "Retrying in Xms..." messages
3. Confirm exponential backoff timing (500ms, 1000ms, 1500ms)

### "Supabase connection always fails"
1. Test URL in browser
2. Check if domain is blocked by firewall/proxy
3. Verify network connectivity with simple ping
4. Check Supabase project status dashboard

---

## Reporting Issues

When reporting issues, include:
1. **Device info:** OS, version, network type
2. **Steps to reproduce:** Clear numbered steps
3. **Expected vs actual:** What should happen vs what happened
4. **Console logs:** Full relevant section from debug console
5. **Error message:** Exact text if visible to user
6. **Configuration:** Supabase project region, if known
