# Quick Fix: Login Issue Resolution

## The Problem
After deploying strict Firestore security rules, `mgr001` and `emp***` accounts can't login because:
- The accounts don't exist in Firebase Authentication
- The employee documents aren't in Firestore
- The login_lookup mappings are missing

## The Solution (5 minutes)

### Quick Action Steps:

1. **Get Firebase Admin SDK Key** (2 min)
   - Visit: https://console.firebase.google.com/project/attendance-sync-3d9ec/settings/serviceaccounts/adminsdk
   - Click "Generate new private key" 
   - Save the JSON file

2. **Update Create Script** (1 min)
   ```python
   # In create_dummy_accounts.py, line 17, replace:
   FIREBASE_ADMIN_SDK_PATH = '/path/to/your/firebase-admin-sdk.json'
   
   # With your actual path (use \\ on Windows):
   FIREBASE_ADMIN_SDK_PATH = 'C:\\Users\\YourName\\Downloads\\attendance-sync-3d9ec-firebase-adminsdk-xxxxx.json'
   ```

3. **Run Account Creation** (2 min)
   ```powershell
   cd d:\Projects\Shreeji\webapp_backup_i8vxsp6c\flutter_app
   python -m pip install firebase-admin==7.1.0
   python create_dummy_accounts.py
   ```

4. **Login with Test Account**
   - Employee Code: `MGR001`
   - Password: `mgr12345`
   
   Or for employee accounts:
   - Employee Code: `EMP001`, `EMP002`, or `EMP003`
   - Password: `emp12345`

---

## What This Does

The script automatically creates:
✅ Firebase Authentication users (email + password)
✅ Employee documents in Firestore with roles
✅ Login lookup mappings for code-based login
✅ All required permissions for each role

---

## Verification

After running the script, you should see:
```
✅ Created auth user: manager@attendancesync.com
✅ Created employee record: Operations Manager (MGR001)
✅ Updated login lookup docs
...
🎉 ACCOUNT CREATION COMPLETE!
```

---

## If You Still Get Login Errors

**"No account found with this Employee ID"**
- Run the script again
- Check that `code_MGR001` exists in Firestore `login_lookup` collection

**"Employee profile not found"**
- Verify employee document exists in `employees` collection with the user's UID

**"Invalid password"**
- Use exact password from script (case-sensitive)
- For MGR001: `mgr12345`
- For EMP***: `emp12345`

---

## Next: Set Your Own Passwords

Once accounts work, you can change passwords via:
```powershell
# In Firebase Admin SDK shell:
firebase emulators:start
# Then in another terminal:
cd functions && npm run shell
```

Or directly in Firebase Console → Authentication → Users

---

**Need Help?** 
- See: [DEBUG_LOGIN_ISSUE.md](./DEBUG_LOGIN_ISSUE.md)
- See: [SETUP_FIREBASE_ADMIN_SDK.md](./SETUP_FIREBASE_ADMIN_SDK.md)
