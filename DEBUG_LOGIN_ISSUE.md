# Login Issue Debugging Guide

## Problem
Unable to login with `mgr001` and `emp***` accounts after deploying strict Firestore rules.

## Root Cause Analysis

The new restricted Firestore rules require:
1. **login_lookup documents** must exist with the employee code (e.g., `code_MGR001`)
2. **Employee documents** must exist in the `employees/{uid}` collection
3. **Firebase Authentication users** must exist with the email and password

## Diagnosis Steps

### Step 1: Check Firebase Console

1. Go to [Firebase Console](https://console.firebase.google.com/project/attendance-sync-3d9ec/firestore)
2. Navigate to **Firestore Database**
3. Check:
   - **Collection: `login_lookup`** - Should have documents like `code_MGR001`
   - **Collection: `employees`** - Should have documents with employee data
   - **Authentication** - Check if users exist with correct emails

### Step 2: Verify Rules Allow Login Lookups

✅ Public reads for login_lookup are allowed:
```
match /login_lookup/{lookupId} {
  allow get: if true;  // ✅ Allows unauthenticated reads
}
```

### Step 3: Check Required Data Structure

**Required login_lookup document**: `code_MGR001`
```json
{
  "email": "manager@company.com",
  "isActive": true
}
```

**Required employee document**: `employees/uid123`
```json
{
  "id": "uid123",
  "name": "Manager Name",
  "email": "manager@company.com",
  "employeeCode": "MGR001",
  "role": "manager",
  "phone": "+11234567890",
  "branch": "HQ",
  "registeredDevices": [],
  "permissions": ["view_attendance", "view_attendance_reports", ...]
}
```

**Required Firebase Auth user**:
- Email: manager@company.com
- Password: (set during account creation)

---

## Solution: Create Missing Accounts

### Option 1: Manual Creation via Firebase Console

1. **Firebase Authentication**:
   - Go to Console → Authentication → Users
   - Click "Create user"
   - Add email and password for each account

2. **Firestore - login_lookup**:
   - Go to Database → Collections → login_lookup
   - Add document `code_MGR001`:
     ```json
     {
       "email": "manager@company.com",
       "isActive": true
     }
     ```

3. **Firestore - employees**:
   - Add document with user's UID as ID
   - Include all required fields (see structure above)

---

### Option 2: Bulk Create via Python Script

Run the provided `create_test_accounts.py` or `create_dummy_accounts.py`:

```powershell
python create_dummy_accounts.py
```

This script will:
1. Create Firebase Authentication users
2. Create Firestore employee documents
3. Create login_lookup mappings

---

### Option 3: Manual CLI Creation

**Create in Firebase Auth first, then Firestore** (using Admin SDK):

```powershell
# Using Firebase Emulator for testing:
firebase emulators:start

# In another terminal:
cd functions
npm run shell
```

Then use this code:
```javascript
// In Firebase Console shell
const user = await admin.auth().createUser({
  email: 'mgr001@company.com',
  password: 'YourPassword123!',
  displayName: 'Manager'
});

// Then create Firestore document
await admin.firestore().collection('employees').doc(user.uid).set({
  id: user.uid,
  name: 'Manager Name',
  email: 'mgr001@company.com',
  employeeCode: 'MGR001',
  role: 'manager',
  phone: '+911234567890',
  branch: 'HQ',
  registeredDevices: [],
  permissions: [
    'view_attendance',
    'view_attendance_reports',
    'mark_others_attendance',
    'view_materials',
    'add_materials',
    'manage_materials',
    'remove_materials'
  ]
});

// Create login lookup
await admin.firestore().collection('login_lookup').doc('code_MGR001').set({
  email: 'mgr001@company.com',
  isActive: true
});
```

---

## Test Accounts to Create

| Code | Role | Email | Password (example) |
|------|------|-------|-------------------|
| MGR001 | manager | mgr001@company.com | Manager@123 |
| EMP001 | employee | emp001@company.com | Employee@123 |
| EMP002 | employee | emp002@company.com | Employee@123 |
| HR001 | hr | hr001@company.com | HR@123 |
| ADMIN001 | admin | admin@company.com | Admin@123 |

---

## Verification Checklist

After creating accounts:

- [ ] User exists in Firebase Authentication
- [ ] User document exists in `employees/{uid}`
- [ ] Login lookup document exists in `login_lookup/code_EMPLOYEECODE`
- [ ] Employee has correct role assigned
- [ ] Employee has required permissions for their role
- [ ] Can login with employee code + password in app

---

## Common Errors & Solutions

### "No account found with this Employee ID"
**Cause**: `login_lookup/code_YOURCODE` document doesn't exist
**Solution**: Create the login_lookup document for that employee code

### "Employee profile not found"
**Cause**: Employee document with user's UID doesn't exist in `employees/` collection
**Solution**: Create employee document with correct user UID

### "Invalid password"
**Cause**: Wrong password or user doesn't exist in Firebase Auth
**Solution**: Verify credentials in Firebase Console

### "Your account is inactive. Please contact admin."
**Cause**: `login_lookup` document has `isActive: false`
**Solution**: Update `isActive` to `true` in Firestore

---

## Next Steps

1. Check what accounts currently exist in Firebase
2. Create missing accounts using preferred method
3. Test login with mgr001 and emp*** accounts
4. Verify users can access their respective dashboards

**Need Help?** Check [CREDENTIAL_SECURITY_GUIDE.md](./CREDENTIAL_SECURITY_GUIDE.md) for more details on account management.
