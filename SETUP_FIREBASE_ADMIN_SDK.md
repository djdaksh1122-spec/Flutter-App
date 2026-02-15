# Getting Firebase Admin SDK Key - Step by Step

## For Windows Users

1. **Go to Firebase Console**
   - Open: https://console.firebase.google.com/project/attendance-sync-3d9ec/settings/serviceaccounts/adminsdk
   - (Or manually navigate: Firebase Console → Project Settings ⚙️ → Service Accounts)

2. **Generate Private Key**
   - Click the **"Generate new private key"** button
   - A JSON file will download automatically (e.g., `attendance-sync-3d9ec-firebase-adminsdk-xxxxx.json`)
   - **Save this file in a secure location**

3. **Get the Full File Path**
   - Right-click the downloaded file → Properties → Copy full path
   - Example: `C:\Users\YourName\Downloads\attendance-sync-3d9ec-firebase-adminsdk-xxxxx.json`

## Step 2: Update the Python Script

Edit `create_dummy_accounts.py` and find this line:
```python
FIREBASE_ADMIN_SDK_PATH = '/path/to/your/firebase-admin-sdk.json'
```

Replace it with your file path (use double backslashes on Windows):
```python
FIREBASE_ADMIN_SDK_PATH = 'C:\\Users\\YourName\\Downloads\\attendance-sync-3d9ec-firebase-adminsdk-xxxxx.json'
```

## Step 3: Install Dependencies

```powershell
python -m pip install firebase-admin==7.1.0
```

## Step 4: Run the Script

```powershell
cd d:\Projects\Shreeji\webapp_backup_i8vxsp6c\flutter_app
python create_dummy_accounts.py
```

This will create all test accounts including:
- **MGR001** (manager account)
- **EMP001, EMP002, EMP003** (employee accounts)

---

## Test Accounts That Will Be Created

| Role | Employee Code | Email | Password |
|------|---|---|---|
| Admin | ADM001 | admin@attendancesync.com | admin123 |
| HR | HR001 | hr@attendancesync.com | hr123456 |
| Manager | MGR001 | manager@attendancesync.com | mgr12345 |
| Employee | EMP001 | employee1@attendancesync.com | emp12345 |
| Employee | EMP002 | employee2@attendancesync.com | emp12345 |
| Employee | EMP003 | employee3@attendancesync.com | emp12345 |

---

## Expected Output

```powershell
============================================================
  ATTENDANCE SYNC - DUMMY ACCOUNT CREATOR
============================================================

✅ Firebase Admin SDK initialized
🔄 Creating test accounts...

✅ Created auth user: admin@attendancesync.com (UID: xxxxx)
✅ Created employee record: Admin User (ADM001)
✅ Updated login lookup docs
...
```

After this, you'll be able to login with:
- **Employee Code**: MGR001, EMP001, EMP002, EMP003
- **Password**: (see table above)
