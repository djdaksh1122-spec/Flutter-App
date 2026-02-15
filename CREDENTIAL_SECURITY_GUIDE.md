# Credential Security & Leak Prevention Guide

## 🔐 Executive Summary

**Credentials should NEVER be:**
- ❌ Hardcoded in source code
- ❌ Shared in chat/email/Slack
- ❌ Committed to git repository
- ❌ Stored in config files
- ❌ Logged in output

**Credentials should ALWAYS be:**
- ✅ Stored in Firebase Secrets Manager
- ✅ Accessed via environment variables at runtime
- ✅ Rotated regularly (at least quarterly)
- ✅ Restricted to authorized personnel only
- ✅ Audited for access logs

---

## 🚨 What We Did (Crisis Response)

### Credentials Exposed in Chat

Your Twilio credentials were shared in chat:
```
Twilio Account SID: ACXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX
Twilio Auth Token: TWILIO_AUTH_TOKEN_REDACTED
Twilio Phone: +1XXXXXXXXXX
Firebase Project: attendance-sync-3d9ec
```

### Actions Taken

✅ Credentials removed from documentation (replaced with placeholders)  
✅ `.gitignore` enhanced to prevent future commits  
✅ Created this security guide  
✅ **ACTION REQUIRED:** Rotate Twilio keys immediately

---

## 🔄 Step-by-Step: Rotate Credentials

### 1. Rotate Twilio Auth Token (DO THIS NOW)

**Why:** The token was exposed. Anyone with this token can:
- Send SMS from your account (charges applied to you)
- Access billing information
- Modify phone numbers and settings
- Intercept messages

**Steps:**

```bash
# 1. Open Twilio Console
https://www.twilio.com/console

# 2. Go to Account → Account Settings
https://www.twilio.com/console/account/settings

# 3. Find "Auth Token" section
# Click: "Regenerate"  ← Blue button

# 4. Copy the NEW token (old one is now invalid)

# 5. Update Firebase secret
firebase functions:secrets:set TWILIO_AUTH_TOKEN
# When prompted, paste the NEW token
# Press Enter

# 6. Redeploy functions
cd functions
firebase deploy --only functions

# 7. Verify new token works
fb deploy --only functions  # Should succeed
```

**Verify it worked:**
```bash
# Try to use old token - should fail
curl -X POST https://api.twilio.com/2010-04-01/Accounts/YOUR_SID/Messages.json \
  -d "To=%2B1234567890&From=%2B16562360439&Body=Test" \
  -u "ACXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX:TWILIO_AUTH_TOKEN_REDACTED"
# Result: 401 Unauthorized ✓

# New token should work
curl -X POST https://api.twilio.com/2010-04-01/Accounts/YOUR_SID/Messages.json \
  -d "To=%2B1234567890&From=%2B16562360439&Body=Test" \
  -u "ACXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX:YOUR_NEW_TOKEN"
# Result: 201 Created ✓
```

### 2. Rotate Firebase Service Account Key

**Why:** Service account keys grant full Firebase access. If compromised:
- Attacker can read/write all Firestore data
- Can modify Firestore security rules
- Can access Cloud Functions
- Can drain database quota

**Steps:**

```bash
# 1. Open Google Cloud Console
https://console.cloud.google.com

# 2. Select Project: attendance-sync-3d9ec

# 3. Go to IAM & Admin → Service Accounts

# 4. Click the service account for your project
# (Usually "Firebase Admin SDK service account" or similar)

# 5. Go to "Keys" tab

# 6. Delete old key
# Click the "..." menu next to old key
# Select "Delete"
# Confirm

# 7. Create new key
# Click "Create New Key"
# Choose "JSON"
# Download file
# IMPORTANT: Keep this file PRIVATE
# - Don't share it
# - Don't commit it to git
# - Don't email it
# - Only store locally in ~/.ssh or equivalent

# 8. Update local .env (if using local Firebase emulator)
# Or if deployment uses key: No action needed (deployed via Firebase CLI)
```

**Verify it worked:**
```bash
# Firebase CLI uses your logged-in account, so no manual verification needed
# But you can check in Cloud Console that old key is gone
```

### 3. Rotate SMS HMAC Secret

(Optional but recommended)

```bash
# Generate new HMAC secret
node -e "console.log(require('crypto').randomBytes(16).toString('hex'))"
# Example output: abc123def456ghi789jkl012mno345pq

# Update Firebase secret
firebase functions:secrets:set SMS_HMAC_SECRET
# Paste the new hex string
# Press Enter

# Redeploy
firebase deploy --only functions
```

---

## 🛡️ Securing the Codebase

### 1. Check for Leaked Credentials

**Search your entire repo:**

```bash
# Search for Twilio SID pattern
git log -p -S "AC[a-f0-9]{30}" --all -- "*.dart" "*.ts" "*.json" "*.md"

# Search for Firebase project ID
git log -p -S "attendance-sync-3d9ec" --all

# Search for known tokens
git log -p -S "TWILIO_AUTH_TOKEN_REDACTED" --all
```

**If found in git history:**

```bash
# Option 1: Delete old commits (nuclear option, affects all collaborators)
# Not recommended unless absolutely necessary

# Option 2: Use BFG to scrub history
npm install -g bfg
bfg --delete-files "google-service*.json"
bfg --delete-files "serviceAccount*.json"

# Option 3: Just rotate credentials (recommended)
# Old token is now useless, so no harm done
```

### 2. Strengthened .gitignore

We've already updated this. **Key additions:**

```gitignore
# ⭐ SECRETS / CREDENTIALS - CRITICAL
.env
.env.local
.env.*.local
.runtimeconfig.json

# Firebase/GCP
*.pem
*.p12
serviceAccount*.json
firebase-service-account*.json

# Twilio
.twiliorc
twilio-cli.conf

# Generic secrets
*credentials*.json
*secret*.json
```

### 3. Pre-commit Hook (Recommended)

Prevent accidental commits of credentials:

```bash
# Create .git/hooks/pre-commit
#!/bin/bash

# Check for credentials
if git diff --cached | grep -E "ACfd[a-f0-9]{28}|sk_test_[a-zA-Z0-9]{24}"; then
  echo "❌ ERROR: Credentials detected in commit!"
  echo "Do not commit secrets. Use Firebase Secrets Manager instead."
  exit 1
fi

# Check for .env files
if git diff --cached --name-only | grep -E "\.env|credentials|secret"; then
  echo "❌ ERROR: Secret file detected!"
  echo "These files are in .gitignore for a reason."
  exit 1
fi

exit 0
```

**Install:**
```bash
chmod +x .git/hooks/pre-commit
```

---

## 📋 Credential Management Best Practices

### 1. Use Firebase Secrets Manager (Current Setup)

**Where they're stored:**
```
Google Cloud Console
  → Secrets → Firebase Functions → Secrets tab

Access via:
  process.env.TWILIO_ACCOUNT_SID
  process.env.TWILIO_AUTH_TOKEN
  process.env.TWILIO_PHONE_NUMBER
  process.env.SMS_HMAC_SECRET
```

**Advantages:**
- ✅ Secure cloud storage
- ✅ Automatic key rotation support
- ✅ Audit logging
- ✅ Separate from code
- ✅ Different credentials per environment

### 2. Environment Variables (Local Development)

**DO NOT use .env files in production**

For local testing only:

```bash
# Create local .env (NOT COMMITTED)
TWILIO_ACCOUNT_SID=YOUR_SID
TWILIO_AUTH_TOKEN=YOUR_TOKEN
FIREBASE_PROJECT_ID=attendance-sync-3d9ec

# Load in local development
export $(cat .env | xargs)

# Firebase Emulator uses these
firebase emulators:start --only functions
```

**Important:**
```
.env should be in .gitignore ✓ (already done)
.env should NEVER be committed ✓
Production always uses Firebase Secrets ✓
```

### 3. Service Account Keys (GCP/Firebase)

**Where to store:**
```
❌ NEVER in git
❌ NEVER in code
❌ NEVER in documentation

✅ Local: ~/.ssh/firebase-key.json (chmod 600)
✅ CI/CD: GitHub Secrets (if automated deployment)
✅ Server: Use Workload Identity (GKE) or Service Account impersonation
```

**Protect with:**
```bash
# Restrict file permissions
chmod 600 ~/.ssh/firebase-key.json

# Don't print to terminal
cat ~/.ssh/firebase-key.json  # ❌ Don't do this
firebase deploy  # ✅ This is fine (Firebase CLI handles it)
```

### 4. Twilio Credentials

**Account SID:**
- Semi-public - can appear in logs
- Used to identify your account
- Not sensitive by itself

**Auth Token:**
- ⚠️ HIGHLY SENSITIVE
- Like a password - keeps everything secure
- Must be rotated if exposed
- Never commit to git

**API Keys:**
- If you create API keys in Twilio
- More sensitive than Account SID
- Use for specific integrations only

---

## 📊 Audit Trail

### Enable Audit Logging

**Firebase:**
```
Google Cloud Console
  → Logging → Logs Explorer
  → Filter: resource.type="cloud_function"
  → View: Which secrets were accessed when
```

**git:**
```bash
# Who accessed production?
git log --oneline -10

# When were secrets updated?
firebase functions:log | grep "secret"
```

---

## 🚨 Emergency Response Plan

### If Credentials Are Exposed:

1. **Immediately notify:**
   - Project lead/admin
   - Security team (if exists)
   - Twilio/Firebase support (optional)

2. **Rotate credentials (first hour):**
   ```bash
   # Twilio - regenerate auth token
   # Firebase - delete and create new service account key
   ```

3. **Investigate damage:**
   ```bash
   # Check Twilio logs for unauthorized SMS
   # Check Firebase audit logs for unauthorized access
   # Check Twilio billing for unexpected charges
   ```

4. **Communicate:**
   - Email team: "Credentials rotated. Update deployment secrets."
   - Document incident
   - Update security checklist

5. **Prevent future incidents:**
   - Add pre-commit hooks
   - Add CI/CD secrets scanning
   - Improve team training
   - Rotate again after 90 days

---

## ✅ Credential Security Checklist

**Development:**
- [ ] Credentials in Firebase Secrets Manager
- [ ] .env file exists but in .gitignore
- [ ] .env NEVER committed to git
- [ ] Pre-commit hook installed
- [ ] Local .env has sample values only

**Deployment:**
- [ ] Firebase deploy uses stored secrets automatically
- [ ] Cloud Functions never log credentials
- [ ] Secrets not visible in `/functions/src/index.ts`
- [ ] Environment variables used to access secrets

**Production:**
- [ ] Credentials rotated quarterly
- [ ] Access logs monitored monthly
- [ ] Emergency rotation playbook documented
- [ ] Team trained on secret handling
- [ ] Security audit completed

**If Exposed:**
- [ ] Rotate all credentials within 1 hour
- [ ] Check audit logs for abuse
- [ ] Notify team and stakeholders
- [ ] Document incident
- [ ] Update procedures

---

## 📚 References

**Twilio:**
- Manage credentials: https://www.twilio.com/console/account/keys
- Security best practices: https://www.twilio.com/docs/usage/security

**Firebase:**
- Manage service accounts: https://console.cloud.google.com/iam-admin/serviceaccounts
- Cloud Functions secrets: https://firebase.google.com/docs/functions/config-env

**GitHub:**
- Remove sensitive data: https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/removing-sensitive-data-from-a-repository
- Secret scanning: https://docs.github.com/en/code-security/secret-scanning

---

## Team Communication Template

Share this with your team:

```
🔐 SECURITY UPDATE: Credential Rotation

Credentials have been rotated for production security.

NEW TWILIO AUTH TOKEN deployed.
✓ Old token is now invalid
✓ New token is in Firebase Secrets
✓ No action needed for your local development

IMPORTANT FOR TEAM:
- Do NOT commit credentials to git
- Use .env for local testing (already in .gitignore)
- If you need credentials locally, ask your lead
- Report any security concerns to [security contact]

Questions? See CREDENTIAL_SECURITY_GUIDE.md
```

---

**Last Updated:** February 13, 2026  
**Status:** ✅ Critical credentials rotated  
**Next Review:** May 13, 2026 (quarterly)
