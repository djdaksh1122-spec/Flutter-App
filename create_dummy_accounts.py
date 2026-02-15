# #!/usr/bin/env python3
"""
Attendance Sync - Dummy Account Creator

This script creates test employee accounts in Firebase for testing the Attendance Sync app.
You need to set up your Firebase Admin SDK credentials before running this script.

Prerequisites:
1. Create a Firebase project at https://console.firebase.google.com/
2. Enable Email/Password authentication in Firebase Console
3. Create a Firestore database in production mode
4. Download your Firebase Admin SDK key (Service Account JSON)
5. Install firebase-admin: pip install firebase-admin

Usage:
1. Set the path to your Firebase Admin SDK JSON file below
2. Run: python3 create_dummy_accounts.py
"""

import json
from datetime import datetime
import re
import sys

# ============================================
# CONFIGURATION - UPDATE THIS BEFORE RUNNING
# ============================================
# Download your Firebase Admin SDK key from:
# https://console.firebase.google.com/project/attendance-sync-3d9ec/settings/serviceaccounts/adminsdk
# Then save it and update the path below with your actual file path
# Use forward slashes (/) or double backslashes (\\) on Windows
FIREBASE_ADMIN_SDK_PATH = r"C:\Users\Sahil\Downloads\attendance-sync-3d9ec-firebase-adminsdk-fbsvc-cbad3aac50.json"
# Example Windows: r"C:\Users\YourName\Downloads\attendance-sync-xxx-firebase-adminsdk-xxx.json"
# Example Linux/Mac: "/home/user/attendance-sync-xxx-firebase-adminsdk-xxx.json"
# ============================================

try:
    import firebase_admin
    from firebase_admin import credentials, auth, firestore
    print("✅ firebase-admin imported successfully")
except ImportError:
    print("❌ firebase-admin is not installed!")
    print("📦 Install it with: pip install firebase-admin==7.1.0")
    sys.exit(1)

# Define test accounts
TEST_ACCOUNTS = [
    {
        "email": "admin@attendancesync.com",
        "password": "admin123",
        "name": "Admin User",
        "phone": "+919876543210",
        "employeeCode": "ADM001",
        "role": "admin",
        "department": "Management",
        "designation": "System Administrator",
        "branch": "Head Office",
        "basicSalary": 75000.0,
        "permissions": ["view_salary", "manage_materials", "manage_employees", "mark_own_attendance", "view_attendance"],
    },
    {
        "email": "hr@attendancesync.com",
        "password": "hr123456",
        "name": "HR Manager",
        "phone": "+919876543211",
        "employeeCode": "HR001",
        "role": "hr",
        "department": "Human Resources",
        "designation": "HR Manager",
        "branch": "Head Office",
        "basicSalary": 55000.0,
        "permissions": ["view_salary", "manage_employees", "mark_own_attendance", "view_attendance"],
    },
    {
        "email": "manager@attendancesync.com",
        "password": "mgr12345",
        "name": "Operations Manager",
        "phone": "+919876543212",
        "employeeCode": "MGR001",
        "role": "manager",
        "department": "Operations",
        "designation": "Operations Manager",
        "branch": "Branch A",
        "basicSalary": 60000.0,
        "permissions": ["manage_materials", "mark_own_attendance", "view_attendance"],
    },
    {
        "email": "employee1@attendancesync.com",
        "password": "emp12345",
        "name": "John Smith",
        "phone": "+919876543213",
        "employeeCode": "EMP001",
        "role": "employee",
        "department": "Development",
        "designation": "Software Developer",
        "branch": "Branch A",
        "basicSalary": 45000.0,
        "permissions": ["mark_own_attendance", "view_attendance"],
    },
    {
        "email": "employee2@attendancesync.com",
        "password": "emp12345",
        "name": "Sarah Johnson",
        "phone": "+919876543214",
        "employeeCode": "EMP002",
        "role": "employee",
        "department": "Design",
        "designation": "UI Designer",
        "branch": "Branch B",
        "basicSalary": 42000.0,
        "permissions": ["mark_own_attendance", "view_attendance"],
    },
    {
        "email": "employee3@attendancesync.com",
        "password": "emp12345",
        "name": "Michael Chen",
        "phone": "+919876543215",
        "employeeCode": "EMP003",
        "role": "employee",
        "department": "Development",
        "designation": "Backend Developer",
        "branch": "Branch A",
        "basicSalary": 48000.0,
        "permissions": ["view_salary", "mark_own_attendance", "view_attendance"],
    },
]

def create_accounts():
    """Create test accounts in Firebase"""
    
    # Check if SDK path is configured
    if FIREBASE_ADMIN_SDK_PATH == '/path/to/your/firebase-admin-sdk.json':
        print("\n❌ ERROR: Please update FIREBASE_ADMIN_SDK_PATH in this script!")
        print("   Set it to the path of your Firebase Admin SDK JSON file.")
        print("\n📝 Steps to get your Firebase Admin SDK key:")
        print("   1. Go to Firebase Console: https://console.firebase.google.com/")
        print("   2. Select your project → Project Overview → Project settings (gear icon)")
        print("   3. Go to 'Service accounts' tab")
        print("   4. Select 'Python' as the Admin SDK configuration language")
        print("   5. Click 'Generate new private key' and download the JSON file")
        print("   6. Update FIREBASE_ADMIN_SDK_PATH in this script with the file path")
        return
    
    # Initialize Firebase
    try:
        cred = credentials.Certificate(FIREBASE_ADMIN_SDK_PATH)
        firebase_admin.initialize_app(cred)
        print("✅ Firebase Admin SDK initialized")
    except FileNotFoundError:
        print(f"\n❌ ERROR: Firebase Admin SDK file not found at: {FIREBASE_ADMIN_SDK_PATH}")
        print("   Please check the path and try again.")
        return
    except Exception as e:
        print(f"\n❌ ERROR initializing Firebase: {e}")
        return
    
    db = firestore.client()
    
    print("\n🔄 Creating test accounts...\n")
    
    for account in TEST_ACCOUNTS:
        try:
            # Create Firebase Auth user
            try:
                user = auth.create_user(
                    email=account["email"],
                    password=account["password"],
                    display_name=account["name"]
                )
                user_id = user.uid
                print(f"✅ Created auth user: {account['email']} (UID: {user_id})")
            except auth.EmailAlreadyExistsError:
                # User exists, get their UID
                user = auth.get_user_by_email(account["email"])
                user_id = user.uid
                print(f"ℹ️  Auth user already exists: {account['email']} (UID: {user_id})")
            
            # Create Firestore employee document
            employee_data = {
                "id": user_id,
                "name": account["name"],
                "email": account["email"],
                "phone": account["phone"],
                "employeeCode": account["employeeCode"],
                "role": account["role"],
                "department": account["department"],
                "designation": account["designation"],
                "branch": account["branch"],
                "basicSalary": account["basicSalary"],
                "permissions": account["permissions"],
                "isActive": True,
                "registeredDevices": [],
                "createdAt": datetime.now().isoformat(),
                "joiningDate": datetime.now().isoformat(),
            }
            
            db.collection("employees").document(user_id).set(employee_data)
            print(f"✅ Created employee record: {account['name']} ({account['employeeCode']})")

            # Create/refresh login lookup docs so the app can login by phone/employee code.
            # Doc IDs:
            #   - phone_<digits> (digits only, e.g. phone_919876543210)
            #   - code_<EMP001>  (uppercased employeeCode)
            updated_at = datetime.utcnow().isoformat()
            phone_digits = re.sub(r"\\D", "", account.get("phone", "") or "")
            if phone_digits:
                db.collection("login_lookup").document(f"phone_{phone_digits}").set(
                    {
                        "type": "phone",
                        "uid": user_id,
                        "email": account["email"],
                        "isActive": True,
                        "updatedAt": updated_at,
                    },
                    merge=True,
                )
            code = (account.get("employeeCode", "") or "").strip().upper()
            if code:
                db.collection("login_lookup").document(f"code_{code}").set(
                    {
                        "type": "code",
                        "uid": user_id,
                        "email": account["email"],
                        "isActive": True,
                        "updatedAt": updated_at,
                    },
                    merge=True,
                )
            print("✅ Updated login lookup docs")
             
        except Exception as e:
            print(f"❌ Error creating account {account['email']}: {e}")
    
    print("\n" + "="*60)
    print("🎉 ACCOUNT CREATION COMPLETE!")
    print("="*60)
    print("\n📋 TEST ACCOUNTS SUMMARY:")
    print("-" * 60)
    print(f"{'Role':<12} {'Email':<32} {'Password':<12} {'Code'}")
    print("-" * 60)
    for account in TEST_ACCOUNTS:
        print(f"{account['role']:<12} {account['email']:<32} {account['password']:<12} {account['employeeCode']}")
    print("-" * 60)
    print("\n📱 LOGIN OPTIONS:")
    print("   • Email: admin@attendancesync.com")
    print("   • Phone: +919876543210 (or just 9876543210)")
    print("   • Employee ID: ADM001")
    print("   • Password: admin123")
    print("\n✨ You can now login to the app using any of the above methods!")

if __name__ == "__main__":
    print("="*60)
    print("  ATTENDANCE SYNC - DUMMY ACCOUNT CREATOR")
    print("="*60)
    create_accounts()
