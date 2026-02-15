# How to Properly Handle Credentials in Code

## ✅ Correct Examples

### Flutter (Dart)

**firebase_options.dart** (✓ PUBLIC - this is OK)
```dart
// This file is PUBLIC because these are app credentials, not secrets
// They're in google-services.json which is downloaded from Firebase Console
// This is NOT sensitive

class DefaultFirebaseOptions {
  static const FirebaseOptions currentPlatform = FirebaseOptions(
    apiKey: 'AIzaSyBmGVt5X64NztXVoSojHSRD7fZFk-4oAlo', // Public API key
    appId: '1:410663405969:android:06fb2988ccbe877dcab230',
    projectId: 'attendance-sync-3d9ec',
    storageBucket: 'attendance-sync-3d9ec.firebasestorage.app',
  );
}
```

**constants.dart** (✓ OK - no secrets here)
```dart
class AppConstants {
  // ✓ OK - uses environment variable
  static const String smsGatewayNumber = String.fromEnvironment(
    'SMS_GATEWAY_NUMBER',
    defaultValue: '',
  );

  // Run with: flutter run --dart-define=SMS_GATEWAY_NUMBER=+1XXXXXXXXXX
}
```

**services/sms_service.dart** (✓ OK - reads from constants)
```dart
String _buildSmsMessage(Attendance attendance) {
  final gatewayNumber = AppConstants.smsGatewayNumber;
  // Use the number (never expose it in logs)
  return 'ATD|...';
}
```

---

### Firebase Cloud Functions (TypeScript)

**src/index.ts** (✓ CORRECT - secrets accessed at runtime)

```typescript
import * as functions from 'firebase-functions';

export const processSmsAttendance = functions.https.onRequest(
  async (req, res) => {
    try {
      // ✓ CORRECT: Access from process.env at RUNTIME
      // These are automatically injected by Firebase from Secrets Manager
      const twilioAuthToken = process.env.TWILIO_AUTH_TOKEN || '';
      const hmacSecret = process.env.SMS_HMAC_SECRET || '';

      // ✓ SAFE: Never log the actual values
      functions.logger.log('Processing SMS', {
        // ❌ WRONG: function.logger.log('Token:', twilioAuthToken)
        // ✓ CORRECT: Just note that we used it
        usedSecrets: ['TWILIO_AUTH_TOKEN', 'SMS_HMAC_SECRET'],
      });

      // Use the secrets (but don't show them)
      if (verifyTwilioSignature(req, '', twilioAuthToken)) {
        // ... process
      }

    } catch (error) {
      functions.logger.error('Error:', error);
      // ❌ WRONG: Don't include token in error message
      // ✓ CORRECT: Just include context
      res.status(500).json({ error: 'Internal server error' });
    }
  }
);
```

**functions/.env.example** (✓ CORRECT - placeholder example)

```env
# ✓ This file shows the FORMAT, not actual secrets
# Never commit actual secrets

TWILIO_ACCOUNT_SID=YOUR_SID_HERE
TWILIO_AUTH_TOKEN=YOUR_TOKEN_HERE
SMS_HMAC_SECRET=YOUR_SECRET_HERE

# ✓ .env is in .gitignore - won't be committed
```

**functions/.gitignore** (✓ CORRECT)

```gitignore
# Never commit actual secrets
.env
.env.local
.env.*.local
.runtimeconfig.json
*credentials*.json
*secret*.json
```

---

## ❌ WRONG Examples (NEVER do this)

### ❌ WRONG: Hardcoding in code

```dart
// ❌ NEVER DO THIS
const String TWILIO_TOKEN = 'TWILIO_AUTH_TOKEN_REDACTED';
const String FIREBASE_KEY = 'abc123def456...';

// Problem: Visible in source, in git history, in compiled APK
```

**Fix:**
```dart
// ✓ Use environment variables instead
static const String twilioToken = String.fromEnvironment('TWILIO_AUTH_TOKEN');
```

---

### ❌ WRONG: In configuration file

```json
{
  "twilio": {
    "accountSid": "ACXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX",
    "authToken": "TWILIO_AUTH_TOKEN_REDACTED"
  }
}
```

**Problem:** JSON file will be committed to git

**Fix:**
```json
{
  "twilio": {
    "accountSidRef": "TWILIO_ACCOUNT_SID",
    "authTokenRef": "TWILIO_AUTH_TOKEN"
  }
}
```

Then in code:
```typescript
const sid = process.env.TWILIO_ACCOUNT_SID;
```

---

### ❌ WRONG: In .env file (committed)

```bash
# .env (committed to git)
TWILIO_TOKEN=TWILIO_AUTH_TOKEN_REDACTED  # ❌ EXPOSED
```

**Problem:** Will be in git history forever

**Fix:**
```bash
# .env (in .gitignore - NOT committed)
TWILIO_TOKEN=TWILIO_AUTH_TOKEN_REDACTED

# And ensure in .gitignore:
.env
.env.local
```

---

### ❌ WRONG: Logging secrets

```typescript
// ❌ WRONG
console.log('Twilio token:', process.env.TWILIO_AUTH_TOKEN);
functions.logger.log('Using token:', twilioToken);

// Problem: Shows up in Cloud Logs, becomes audit trail
```

**Fix:**
```typescript
// ✓ RIGHT
functions.logger.log('Processing SMS', {
  twilioConfigured: !!process.env.TWILIO_AUTH_TOKEN,
  // Never include the actual value
});
```

---

### ❌ WRONG: In documentation

```markdown
# Setup

Set your Twilio credentials:
TWILIO_ACCOUNT_SID=ACXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX
TWILIO_AUTH_TOKEN=TWILIO_AUTH_TOKEN_REDACTED

# ❌ WRONG: Actual credentials in docs
```

**Fix:**
```markdown
# Setup

Set your Twilio credentials:
TWILIO_ACCOUNT_SID=YOUR_TWILIO_ACCOUNT_SID
TWILIO_AUTH_TOKEN=YOUR_TWILIO_AUTH_TOKEN

Instructions:
1. Get your SID from https://www.twilio.com/console
2. Get your token from https://www.twilio.com/console/account/settings
```

---

### ❌ WRONG: Sharing in chat

```
Sarah: "Hey, can you help me test Twilio? Here's my token: TWILIO_AUTH_TOKEN_REDACTED"

# ❌ WRONG: Token is now in Slack history, backed up, visible to anyone
```

**Fix:**
```
Sarah: "Hey, can you help me test Twilio? I'll add you to Firebase Secrets access so you can deploy."

# ✓ RIGHT: No credential shared, proper access control
```

---

## Complete Secure Setup (Reference)

### 1. Create Secrets in Firebase

```bash
firebase functions:secrets:set TWILIO_ACCOUNT_SID
# Paste your SID

firebase functions:secrets:set TWILIO_AUTH_TOKEN
# Paste your token

firebase functions:secrets:set SMS_HMAC_SECRET
# Paste your secret
```

### 2. Cloud Functions Code

```typescript
import * as functions from 'firebase-functions';

// ✓ Secrets automatically injected
const twilioSid = process.env.TWILIO_ACCOUNT_SID;
const twilioToken = process.env.TWILIO_AUTH_TOKEN;
const hmacSecret = process.env.SMS_HMAC_SECRET;

export const processSmsAttendance = functions.https.onRequest(
  async (req, res) => {
    // Use secrets
    // Never expose them in code, logs, or responses
  }
);
```

### 3. Deploy

```bash
firebase deploy --only functions
```

### 4. It Just Works™

- ✓ Secrets injected automatically
- ✓ Secured in Firebase console
- ✓ Never exposed in code
- ✓ Audit logs available
- ✓ Easy to rotate

---

## Checklist: Is My Code Secure?

- [ ] No hardcoded credentials in source files
- [ ] No `.env` files with real credentials committed
- [ ] All API calls use `process.env.SECRET_NAME`
- [ ] Secrets set in Firebase Cloud Functions Secret Manager
- [ ] Never logged or printed
- [ ] Documentation uses placeholders (YOUR_TOKEN, etc)
- [ ] .gitignore blocks credential files
- [ ] Pre-commit hook installed
- [ ] Code review process includes security check
- [ ] Team trained on secret handling

---

## Testing Safely

### Local Development

```bash
# 1. Create LOCAL .env (never commit)
echo "TWILIO_AUTH_TOKEN=test_token_12345678" > .env

# 2. Add to .gitignore
echo ".env" >> .gitignore

# 3. Load it
export $(cat .env | xargs)

# 4. Test locally
firebase emulators:start --only functions

# 5. Clean up before committing
rm .env
```

### Production

```bash
# Use Firebase Secrets (already secure)
firebase deploy --only functions

# It just works - no .env needed
```

---

## Emergency: Key Leaked

### If You See Your Token in Chat/Logs:

```bash
# Step 1: Rotate immediately (within 30 minutes)
# Twilio: https://www.twilio.com/console/account/settings > Regenerate
# Firebase: gcloud iam service-accounts keys create > delete old key

# Step 2: Update secrets
firebase functions:secrets:set TWILIO_AUTH_TOKEN
# Paste new token

# Step 3: Redeploy
firebase deploy --only functions

# Step 4: Verify
firebase functions:log | grep "successfully deployed"

# Done - old token is now useless
```

---

**Key Principle:**
> Secrets should never appear in code, docs, chat, or logs.
> They should only exist in Firebase Secret Manager and cloud provider consoles.

