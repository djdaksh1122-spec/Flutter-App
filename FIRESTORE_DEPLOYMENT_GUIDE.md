# Firestore Security Rules Deployment Guide

## ⚠️ CRITICAL: Your Database is Currently OPEN!

Your Firebase Console has these rules:
```
allow read, write: if true;  // ❌ ANYONE can access everything
```

Your local `firestore.rules` has proper security, but it's NOT deployed yet.

---

## Step 1: Deploy Rules via Firebase CLI

### Option A: Deploy from Command Line (Recommended)

```powershell
# Navigate to your project
cd d:\Projects\Shreeji\webapp_backup_i8vxsp6c\flutter_app

# Login to Firebase (if not already logged in)
firebase login

# Deploy only Firestore rules
firebase deploy --only firestore:rules
```

### Option B: Deploy via Firebase Console (Manual)

1. Go to [Firebase Console](https://console.firebase.google.com)
2. Select your project
3. Navigate to **Firestore Database** → **Rules**
4. Copy the entire content from your local `firestore.rules` file
5. Paste it into the Firebase Console
6. Click **Publish**

---

## Step 2: Verify Deployment

```powershell
# Check deployment status
firebase deploy:list
```

---

## Current Security Rules Implemented

✅ **Authentication Required**: All operations require user login
✅ **Role-Based Access Control**: admin, hr, manager, employee roles
✅ **Permission System**: Granular permissions for each action
✅ **Data Validation**: Attendance records must have all required fields
✅ **Employee Data Protection**: Only authorized users can view/edit
✅ **Salary Confidentiality**: Users only see their own salary unless they have permissions
✅ **Immutable Records**: Attendance records cannot be deleted (only admins can update)
✅ **Device Management**: Users can only register their own devices

---

## Collection Permissions Summary

| Collection | Admin | HR | Manager | Employee |
|------------|-------|----|---------|----|
| employees | Full | Read/Edit | Read | Own profile only |
| attendance | Full | Full | Read + Mark others | Own only |
| roles | Manage | Read | - | - |
| materials | Full | - | Full | Own only |
| salaries | Manage | View | - | View own |
| devices | Read | Read | - | Own only |

---

## Rule Features

### 1. Role-Based Permissions
```
Admin: manage_system (full access)
HR: view, edit, export attendance; manage employees & salaries
Manager: view attendance, mark others, manage materials
Employee: mark own attendance, view own data
```

### 2. Attendance Security
- Only authenticated users can create records
- Employees can only mark their own attendance (online/offline modes)
- Admins/HR can mark for others (admin mode only)
- All fields must be present and valid
- Synced records must be marked as 'completed'

### 3. Employee Data Protection
- Can only view own employee record or if authorized
- Can only edit registered devices and profile image
- Admins and HR have full edit access

---

## Post-Deployment Testing

```powershell
# Test rules in Firebase Console:
# 1. Try to read a document without logging in (should fail)
# 2. Create a test employee
# 3. Try unauthorized operations (should fail)

firebase emulators:start  # For local testing
```

---

## Troubleshooting

### "Permission denied" after deployment
- Ensure user is authenticated
- Check user's role and permissions in `employees/{uid}` document
- Verify the document exists in the database

### Rules not updating
- Clear browser cache
- Wait 30 seconds for propagation
- Check deployment status: `firebase deploy:list`

### Local testing with emulator
```powershell
firebase emulators:start
# Then test in another terminal
```

---

## Security Best Practices

1. ✅ **Never use open rules in production** (you're currently vulnerable!)
2. ✅ **Enable audit logging** in Firebase Console
3. ✅ **Review rules monthly**
4. ✅ **Use strong authentication** (enforce password policies)
5. ✅ **Backup your data** regularly
6. ✅ **Monitor unexpected access patterns**

---

## Need Help?

- Firebase Rules Documentation: https://firebase.google.com/docs/firestore/security/start
- Test Rules: https://console.firebase.google.com → Firestore → Rules → "Test Mode"
- Report issues: Check Firebase documentation or contact support

---

**Action Required**: Deploy these rules immediately to secure your database!
