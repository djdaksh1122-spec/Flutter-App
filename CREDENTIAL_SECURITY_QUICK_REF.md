# 🔐 Credential Security Quick Reference

## NO CREDENTIALS IN GIT

```bash
# ❌ WRONG - Don't do this
TWILIO_AUTH_TOKEN = "TWILIO_AUTH_TOKEN_REDACTED"
export API_KEY = "sk_test_abc123def456"

# ✅ RIGHT - Use environment variables
const token = process.env.TWILIO_AUTH_TOKEN
```

---

## Where Credentials Live

| Credential | Should Store | Should NOT Store |
|------------|--------------|------------------|
| Twilio Auth Token | Firebase Secrets | Code, docs, .env |
| Firebase Service Key | Local ~/.ssh/ only | Git, code, anywhere else |
| API Keys | Firebase Secrets | Code, chat, email |
| Database passwords | Cloud Secret Manager | Anywhere in code |

---

## Before Committing

```bash
# Check for credentials in diff
git diff --cached | grep -i "secret\|token\|key\|password"
# If output appears: DO NOT COMMIT

# Check file names
git status | grep -i "env\|credentials\|secret\|firebase"
# If secret files appear: Remove them before committing
```

---

## Common Mistakes

### ❌ Mistake 1: Hardcoding in Code

```dart
// WRONG
static const String API_TOKEN = "TWILIO_AUTH_TOKEN_REDACTED";
```

```dart
// RIGHT
static String getApiToken() => Platform.environment['API_TOKEN'] ?? '';
```

---

### ❌ Mistake 2: .env Committed

```bash
# Check .gitignore
cat .gitignore | grep ".env"

# If NOT there, add it:
echo ".env" >> .gitignore
echo ".env.local" >> .gitignore
echo ".runtimeconfig.json" >> .gitignore
```

---

### ❌ Mistake 3: Logging Secrets

```typescript
// WRONG
console.log('Twilio token:', process.env.TWILIO_AUTH_TOKEN)

// RIGHT
console.log('Twilio initialized'); // No token logged
```

---

### ❌ Mistake 4: Secrets in Documentation

```markdown
<!-- WRONG -->
firebase functions:secrets:set TWILIO_AUTH_TOKEN
# Paste: TWILIO_AUTH_TOKEN_REDACTED

<!-- RIGHT -->
firebase functions:secrets:set TWILIO_AUTH_TOKEN
# Paste: YOUR_ACTUAL_TOKEN (get from Twilio Console)
```

---

### ❌ Mistake 5: Sharing Credentials in Chat

```
❌ SLACK: "Here's my Twilio token for the project: TWILIO_AUTH_TOKEN_REDACTED"
❌ EMAIL: Attachment: "firebase-key.json"
❌ GIST: Public GitHub Gist with credentials

✅ CORRECT: "Ask your admin for access to Firebase Secrets"
```

---

## If Credentials Are Exposed

### Step 1: Rotate (First 30 Minutes)

```bash
# Twilio
https://www.twilio.com/console/account/settings
> Auth Token > Regenerate

# Firebase
https://console.cloud.google.com
> IAM & Admin > Service Accounts
> Delete old key > Create new key

# Update secrets
firebase functions:secrets:set TWILIO_AUTH_TOKEN
firebase functions:secrets:set FIREBASE_SERVICE_KEY
```

### Step 2: Redeploy (Next 30 Minutes)

```bash
cd functions
firebase deploy --only functions
```

### Step 3: Verify (Next 30 Minutes)

```bash
# Test old credentials - should fail
# Test new credentials - should work
firebase functions:log | grep "success"
```

### Step 4: Investigate (Next 2 Hours)

```bash
# Check Twilio logs for unauthorized SMS
# Check Firebase logs for unauthorized access
# Check for unexpected charges
```

---

## Pre-Commit Hook (Install Once)

```bash
# Create .git/hooks/pre-commit
#!/bin/bash

# Scan for credentials
if git diff --cached | grep -iE "token|secret|password|key.*=|api[_-]key"; then
  echo "❌ BLOCKED: Credentials detected!"
  echo "Do not commit secrets to git."
  exit 1
fi

# Check for env files
if git diff --cached --name-only | grep -E "\.env$|credentials\.json"; then
  echo "❌ BLOCKED: Secret file detected!"
  exit 1
fi

exit 0
```

**Install:**
```bash
chmod +x .git/hooks/pre-commit
```

---

## Firebase Secrets Access

### In Cloud Functions

```typescript
// Automatically accessed at runtime
const twilioToken = process.env.TWILIO_AUTH_TOKEN
const firebaseKey = process.env.FIREBASE_SERVICE_KEY

// No code changes needed - Firebase handles injection
```

### Locally (for testing)

```bash
# 1. Create .env (NOT COMMITTED)
TWILIO_AUTH_TOKEN=abc123
FIREBASE_SERVICE_KEY=xyz789

# 2. Load it
export $(cat .env | xargs)

# 3. Test
firebase emulators:start --only functions
```

---

## 30-Day Rotation Reminder

```bash
# Set calendar reminder quarterly
# Check who has access to credentials
# Rotate any unused credentials
# Update team on rotation status
```

---

## Emergency Contacts

- **Twilio Support:** https://support.twilio.com
- **Firebase Support:** https://firebase.google.com/support  
- **GCP Security:** https://cloud.google.com/security-center
- **GitHub Security:** https://docs.github.com/en/code-security

---

**Key Rule:** 
> If you can see it → It shouldn't be there.
> If it's committed → Rotate it immediately.
> If it's in chat → Treat it as compromised.

