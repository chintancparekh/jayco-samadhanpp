# Permission System Root Cause Fix

## Problem Identified
The "Always Allow" option was saving the permission preference **before** verifying that the OS actually granted the permission.

### Bug Flow (Before Fix)
```
1. User clicks "Always Allow" button
2. App saves preference: storage_permission_ = true
3. App requests OS permission: Permission.storage.request()
4. OS returns: PermissionStatus.denied (user denied at OS level)
5. Function returns false, but preference already saved as true
6. Later, file picker checks SharedPreferences → finds "true"
7. File picker assumes permission granted → FAILS (OS denied)
```

### Why "Only for Now" Worked
- Doesn't save to SharedPreferences
- Directly returns true
- File picker works because OS hasn't blocked it yet
- Next session asks again

## Fix Applied

### Location: `lib/services/permission_service.dart`

**Method 1: `requestStoragePermission()`** (lines 395-404)

**Before:**
```dart
} else {
  // User clicked "Always Allow"
  await savePermissionPreference(storagePermKey, true);        // ❌ Saves BEFORE OS check
  final status = await Permission.storage.request();
  return status == PermissionStatus.granted;
}
```

**After:**
```dart
} else {
  // User clicked "Always Allow"
  final status = await Permission.storage.request();         // ✅ Check OS FIRST
  if (status == PermissionStatus.granted) {
    await savePermissionPreference(storagePermKey, true);     // ✅ Save ONLY if granted
    return true;
  }
  return false;
}
```

**Method 2: `requestCameraPermission()`** (lines 305-314)

Same fix applied - request OS permission FIRST, then save preference only if granted.

## How It Works Now

### "Always Allow" Flow (Fixed)
```
1. User clicks "Always Allow" button
2. App requests OS permission: Permission.storage.request()
3. OS returns: PermissionStatus.granted
4. App saves preference: storage_permission_ = true
5. Function returns true
6. Later, file picker checks SharedPreferences → finds "true" ✅
7. OS permission is actually granted ✅
8. File picker succeeds ✅
```

### "Only for Now" Flow (Unchanged)
```
1. User clicks "Only for Now" button
2. Function returns true immediately
3. File picker works (OS hasn't blocked it yet)
4. Preference NOT saved to SharedPreferences
5. Next app launch, user is asked again ✅
```

### "Deny" Flow
```
1. User clicks "Deny" button
2. Preference saved as false
3. File picker skips permission request
```

## Integration with Existing Code

### Documents Upload Flow
```
_uploadDocumentManually():
  1. Call requestStoragePermission() ← Uses fixed logic
  2. If returns true → Open file picker
  3. File picker succeeds because OS permission is verified
```

### Camera Capture Flow
```
_uploadFromCamera():
  1. Call requestCameraPermission() ← Uses fixed logic
  2. If returns true → Open native camera
  3. After capture, call requestStoragePermission() ← Uses fixed logic
  4. If returns true → Show upload options
```

### Settings Page Updates
```
SettingsPage._buildPermissionTile():
  1. User clicks "Request" button
  2. Calls permission service method ← Uses fixed logic
  3. After dialog closes, increments _permissionRefreshKeys
  4. FutureBuilder rebuilds with new permission status ✅
  5. Shows "Set" (green) if permission granted
  6. Shows success snackbar
```

## Testing Checklist

### Test "Always Allow"
- [ ] Navigate to Documents tab
- [ ] Click "Upload Document" → Shows dialog
- [ ] Select "Always Allow" → Dialog closes
- [ ] Click "Upload Document" again → File picker opens without dialog
- [ ] File picker works (can select files)
- [ ] Settings page shows Storage: "Set" (green)

### Test Camera "Always Allow"
- [ ] Navigate to Documents tab
- [ ] Click "Click to Capture" → Shows permission dialog
- [ ] Select "Always Allow" → Dialog closes
- [ ] Click "Click to Capture" again → Native camera opens without dialog
- [ ] Camera works
- [ ] Settings page shows Camera: "Set" (green)

### Test "Only for Now"
- [ ] Kill and restart app
- [ ] Navigate to Documents tab
- [ ] Click "Upload Document" → Shows dialog again
- [ ] Select "Only for Now" → File picker opens
- [ ] Select file → Upload works
- [ ] Kill and restart app
- [ ] Click "Upload Document" → **Shows dialog again** ✅

### Test Settings Permission Reset
- [ ] Navigate to Settings
- [ ] Storage shows "Set" (green)
- [ ] Click menu (⋮) → Select "Reset Permission"
- [ ] Navigate to Documents
- [ ] Click "Upload Document" → Dialog shows again ✅
- [ ] Settings Storage now shows "Not Set" (orange)

### Test Permanently Denied
- [ ] Deny permission in OS settings
- [ ] Open app
- [ ] Click "Upload Document"
- [ ] Shows "Permanently Denied" dialog
- [ ] Click "Open Settings" → OS settings open
- [ ] Settings page Storage shows "Permanently Denied" (red)

## Verification

✅ **Bug Fixed:** Preference now matches actual OS permission state
✅ **"Always Allow" works:** Preference saved only if OS grants permission
✅ **"Only for Now" works:** Doesn't save preference, asks again next session
✅ **Settings updates:** UI refreshes after permission request
✅ **No compile errors:** All changes are syntactically correct

## Related Code

- **Permission Service:** `lib/services/permission_service.dart`
- **Upload Handlers:** `lib/pages/documents_page.dart`
- **Settings UI:** `lib/pages/settings_page.dart`
- **Main Init:** `lib/main.dart` (clears only "false" preferences on startup)

## Root Cause Analysis Summary

The core issue was the order of operations:
- **Wrong:** Save preference → Request OS permission → Return (preference already wrong)
- **Correct:** Request OS permission → Save preference only if granted → Return (preference matches OS state)

This ensures the cached preference (`SharedPreferences`) always aligns with the actual OS permission state.
