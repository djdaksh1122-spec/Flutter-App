#!/usr/bin/env python3
"""
Twilio Serverless (Functions/Assets) bootstrap for SMS -> Firestore (no Firebase Blaze required).

What this script does:
1) Creates (or reuses) a Twilio Serverless Service + Environment.
2) Uploads your Firebase service-account JSON as a PRIVATE Asset.
3) Uploads a public Function that Twilio will call on inbound SMS.
4) Creates a Build (with firebase-admin dependency), Deploys it.
5) Updates your Twilio phone number's inbound SMS webhook to the deployed Function URL.

Requirements:
- Python 3.9+
- pip install requests twilio
- Environment variables:
  - TWILIO_ACCOUNT_SID
  - TWILIO_AUTH_TOKEN

Security:
- Do NOT commit service-account JSON to git.
- Use a NEW, least-privilege service account key (roles/datastore.user).
"""

from __future__ import annotations

import argparse
import io
import json
import os
import re
import sys
import time
from dataclasses import dataclass
from typing import Any, Dict, Optional

import requests
from requests.auth import HTTPBasicAuth

try:
    from twilio.base.exceptions import TwilioRestException
    from twilio.rest import Client
except Exception as e:  # pragma: no cover
    raise SystemExit(
        "Missing dependency. Install with: pip install twilio requests\n"
        f"Import error: {e}"
    )


SERVERLESS_API_BASE = "https://serverless.twilio.com/v1"
SERVERLESS_UPLOAD_BASE = "https://serverless-upload.twilio.com/v1"


def _require_env(name: str) -> str:
    value = os.environ.get(name, "").strip()
    if not value:
        raise SystemExit(f"Missing required environment variable: {name}")
    return value


def _ensure_leading_slash(path: str) -> str:
    return path if path.startswith("/") else f"/{path}"


def _is_valid_service_unique_name(name: str) -> bool:
    # Twilio service unique names: < 50 chars, letters/numbers/dashes
    return bool(re.fullmatch(r"[a-zA-Z0-9-]{1,50}", name))


def _normalize_phone_digits(phone: str) -> str:
    return re.sub(r"\D", "", phone or "")


def _twilio_create_temp_api_key(account_sid: str, auth_token: str) -> Dict[str, str]:
    """
    Serverless upload endpoints require TWILIO_API_KEY + TWILIO_API_SECRET (not Auth Token).
    We create a short-lived API key using the Auth Token, use it for uploads, then delete it.
    """
    url = f"https://api.twilio.com/2010-04-01/Accounts/{account_sid}/Keys.json"
    resp = requests.post(
        url,
        auth=HTTPBasicAuth(account_sid, auth_token),
        data={"FriendlyName": "serverless-upload-temp"},
        timeout=30,
    )
    resp.raise_for_status()
    data = resp.json()
    # Response includes: sid + secret (secret only returned once)
    return {"sid": data["sid"], "secret": data["secret"]}


def _twilio_delete_api_key(account_sid: str, auth_token: str, key_sid: str) -> None:
    url = f"https://api.twilio.com/2010-04-01/Accounts/{account_sid}/Keys/{key_sid}.json"
    resp = requests.delete(
        url, auth=HTTPBasicAuth(account_sid, auth_token), timeout=30
    )
    # 204 is expected; 404 is fine if already deleted
    if resp.status_code not in (204, 404):
        resp.raise_for_status()


def _upload_asset_version(
    *,
    api_key_sid: str,
    api_key_secret: str,
    service_sid: str,
    asset_sid: str,
    asset_path: str,
    visibility: str,
    content_bytes: bytes,
    filename: str,
    content_type: str,
) -> str:
    upload_url = (
        f"{SERVERLESS_UPLOAD_BASE}/Services/{service_sid}/Assets/{asset_sid}/Versions"
    )

    files = {"Content": (filename, io.BytesIO(content_bytes), content_type)}
    data = {
        "Path": _ensure_leading_slash(asset_path),
        "Visibility": visibility,
    }

    resp = requests.post(
        upload_url,
        auth=HTTPBasicAuth(api_key_sid, api_key_secret),
        data=data,
        files=files,
        timeout=60,
    )
    resp.raise_for_status()
    return resp.json()["sid"]  # ZN...


def _upload_function_version(
    *,
    api_key_sid: str,
    api_key_secret: str,
    service_sid: str,
    function_sid: str,
    function_path: str,
    visibility: str,
    js_code: str,
) -> str:
    upload_url = f"{SERVERLESS_UPLOAD_BASE}/Services/{service_sid}/Functions/{function_sid}/Versions"

    files = {
        "Content": ("processSmsAttendance.js", io.BytesIO(js_code.encode("utf-8")), "application/javascript")
    }
    data = {
        "Path": _ensure_leading_slash(function_path),
        "Visibility": visibility,
    }

    resp = requests.post(
        upload_url,
        auth=HTTPBasicAuth(api_key_sid, api_key_secret),
        data=data,
        files=files,
        timeout=60,
    )
    resp.raise_for_status()
    return resp.json()["sid"]  # ZN...


def _render_twilio_function_js(asset_runtime_path: str) -> str:
    """
    Twilio Function (Node.js) that:
    - Parses SMS body: ATD|ATT=...|EMP=...|TS=...|BR=...|DEV=...|TYPE=...|SIG=...
    - Verifies basic signature (XOR) to catch message tampering
    - Verifies employee exists and matches sender phone
    - Writes attendance/{ATT} to Firestore with server timestamp and mode='sms'

    Notes:
    - Uses PRIVATE Asset service account JSON to initialize firebase-admin.
    - Avoids putting private key in env vars (Twilio Variable max is 450 bytes).
    """
    return f"""'use strict';
const admin = require('firebase-admin');

let _db = null;
function getDb() {{
  if (_db) return _db;
  if (!admin.apps.length) {{
    const serviceAccount = require(Runtime.getAssets()['{asset_runtime_path}'].path);
    admin.initializeApp({{ credential: admin.credential.cert(serviceAccount) }});
  }}
  _db = admin.firestore();
  return _db;
}}

function parseSms(message) {{
  if (!message || typeof message !== 'string') return null;
  if (!message.startsWith('ATD|')) return null;
  const parts = message.split('|');
  const out = {{}};
  for (let i = 1; i < parts.length; i++) {{
    const idx = parts[i].indexOf('=');
    if (idx <= 0) continue;
    const k = parts[i].slice(0, idx);
    const v = parts[i].slice(idx + 1);
    if (k && v) out[k] = v;
  }}
  // Required fields
  const required = ['ATT','EMP','TS','BR','DEV','TYPE','SIG'];
  for (const f of required) {{
    if (!out[f]) return null;
  }}
  if (out.TYPE !== 'check_in' && out.TYPE !== 'check_out') return null;
  return out;
}}

function xorSignature(att, emp, type, dev, br) {{
  const s = `${{att}}${{emp}}${{type}}${{dev}}${{br}}`;
  let acc = 0;
  for (let i = 0; i < s.length; i++) {{
    acc = acc ^ s.charCodeAt(i);
  }}
  const hex = Math.abs(acc).toString(16).toUpperCase().padStart(8, '0').slice(0, 8);
  return hex;
}}

function localDateStringUtcOffset(nowIso, offsetMinutes) {{
  // Convert UTC -> local by applying offset, then take YYYY-MM-DD.
  const now = new Date(nowIso);
  const ms = now.getTime() + offsetMinutes * 60 * 1000;
  const shifted = new Date(ms);
  return shifted.toISOString().slice(0, 10);
}}

exports.handler = async function(context, event, callback) {{
  try {{
    // Always return valid TwiML (even if we do nothing) to avoid Twilio webhook errors.
    const twiml = new Twilio.twiml.MessagingResponse();

    const fromPhone = event.From || event.from || '';
    const body = event.Body || event.body || '';

    const parsed = parseSms(body);
    if (!parsed) {{
      return callback(null, twiml); // no reply message
    }}

    const {{ ATT, EMP, TS, BR, DEV, TYPE, SIG }} = parsed;

    const expectedSig = xorSignature(ATT, EMP, TYPE, DEV, BR);
    const smsVerified = expectedSig === SIG;

    const db = getDb();

    // Verify employee exists + phone matches sender
    const empDoc = await db.collection('employees').doc(EMP).get();
    if (!empDoc.exists) {{
      return callback(null, twiml);
    }}
    const empPhone = (empDoc.data() || {{}}).phone || '';
    const match =
      (empPhone && fromPhone && empPhone === fromPhone) ||
      (empPhone && fromPhone &&
        empPhone.replace(/\\D/g, '') === fromPhone.replace(/\\D/g, ''));
    if (!match) {{
      // Don't create attendance if sender doesn't match employee phone
      return callback(null, twiml);
    }}

    const attendanceId = ATT;
    const docRef = db.collection('attendance').doc(attendanceId);

    // Idempotency: if already exists, do nothing
    const existing = await docRef.get();
    if (existing.exists) {{
      return callback(null, twiml);
    }}

    const serverTimestamp = new Date().toISOString();
    const offsetMin = parseInt(context.LOCAL_TZ_OFFSET_MINUTES || '0', 10) || 0;
    const serverLocalDate = localDateStringUtcOffset(serverTimestamp, offsetMin);

    // Optional duplicate block per local date for SMS mode
    const dupSnap = await db
      .collection('attendance')
      .where('employeeId', '==', EMP)
      .where('type', '==', TYPE)
      .where('mode', '==', 'sms')
      .where('serverLocalDate', '==', serverLocalDate)
      .limit(1)
      .get();
    if (!dupSnap.empty) {{
      return callback(null, twiml);
    }}

    const record = {{
      id: attendanceId,
      employeeId: EMP,
      employeeName: (empDoc.data() || {{}}).name || 'Pending',
      timestamp: serverTimestamp,        // server-authoritative
      clientTimestamp: TS,               // client claimed (audit)
      type: TYPE,
      branch: BR,
      deviceId: DEV,
      mode: 'sms',
      syncStatus: 'completed',
      syncedAt: serverTimestamp,
      processedAt: admin.firestore.FieldValue.serverTimestamp(),
      smsVerified: smsVerified,
      senderPhone: fromPhone,
      messageBody: body,
      serverLocalDate: serverLocalDate,
    }};

    await docRef.set(record, {{ merge: false }});
    return callback(null, twiml);
  }} catch (err) {{
    console.error(err);
    // Still respond with valid TwiML to stop retries.
    const twiml = new Twilio.twiml.MessagingResponse();
    return callback(null, twiml);
  }}
}};
"""


@dataclass
class SetupResult:
    service_sid: str
    environment_sid: str
    domain_name: str
    function_url: str


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Deploy Twilio Serverless Function+Asset for SMS attendance -> Firestore."
    )
    parser.add_argument(
        "--twilio-phone-number",
        required=True,
        help="Twilio E.164 phone number to configure inbound SMS webhook (e.g. +16562360439).",
    )
    parser.add_argument(
        "--firebase-service-account-json",
        required=True,
        help="Path to NEW service-account JSON key (least privilege) to upload as private Twilio Asset.",
    )
    parser.add_argument(
        "--service-unique-name",
        default="attendance-sms-gateway",
        help="Twilio Serverless Service unique name (letters/numbers/dashes, max 50).",
    )
    parser.add_argument(
        "--service-friendly-name",
        default="Attendance SMS Gateway",
        help="Twilio Serverless Service friendly name.",
    )
    parser.add_argument(
        "--environment-unique-name",
        default="production",
        help="Twilio Environment unique name.",
    )
    parser.add_argument(
        "--environment-domain-suffix",
        default="prod",
        help="Domain suffix (<=16 chars, e.g. prod/dev). Leave empty for no suffix.",
    )
    parser.add_argument(
        "--function-path",
        default="/processSmsAttendance",
        help="Public Function path to receive Twilio inbound SMS webhook.",
    )
    parser.add_argument(
        "--local-tz-offset-minutes",
        type=int,
        default=330,
        help="Local timezone offset in minutes for per-day duplicate blocking (IST=330).",
    )
    parser.add_argument(
        "--runtime",
        default="",
        help=(
            "Twilio Serverless runtime (example: node18, node20). "
            "Leave empty to use Twilio's default."
        ),
    )
    parser.add_argument(
        "--skip-phone-webhook-update",
        action="store_true",
        help="Skip updating Twilio phone number's SMS webhook URL.",
    )
    parser.add_argument(
        "--keep-temp-api-key",
        action="store_true",
        help="Do not delete the temporary TWILIO_API_KEY created for upload endpoints.",
    )

    args = parser.parse_args()

    account_sid = _require_env("TWILIO_ACCOUNT_SID")
    auth_token = _require_env("TWILIO_AUTH_TOKEN")

    if not _is_valid_service_unique_name(args.service_unique_name):
        raise SystemExit(
            "Invalid --service-unique-name. Use only letters/numbers/dashes, max 50 chars."
        )

    sa_path = args.firebase_service_account_json
    if not os.path.isfile(sa_path):
        raise SystemExit(f"Firebase service account JSON not found: {sa_path}")

    with open(sa_path, "rb") as f:
        sa_bytes = f.read()
    try:
        sa_json = json.loads(sa_bytes.decode("utf-8"))
    except Exception as e:
        raise SystemExit(f"Invalid JSON in service account file: {e}")

    for k in ("project_id", "client_email", "private_key"):
        if not sa_json.get(k):
            raise SystemExit(f"Service account JSON missing required field: {k}")

    client = Client(account_sid, auth_token)

    # 1) Service
    service = None
    # Twilio enforces max list/page size of 100 for this endpoint.
    for s in client.serverless.v1.services.list(limit=100):
        if getattr(s, "unique_name", None) == args.service_unique_name:
            service = s
            break
    if service is None:
        service = client.serverless.v1.services.create(
            unique_name=args.service_unique_name,
            friendly_name=args.service_friendly_name,
        )

    # 2) Environment
    env = None
    for e in client.serverless.v1.services(service.sid).environments.list(limit=50):
        if getattr(e, "unique_name", None) == args.environment_unique_name:
            env = e
            break
    if env is None:
        env = client.serverless.v1.services(service.sid).environments.create(
            unique_name=args.environment_unique_name,
            domain_suffix=args.environment_domain_suffix or None,
        )

    # 3) Variables (small only)
    # Twilio Variables max 450 bytes per value, so we store only small config.
    # Upsert LOCAL_TZ_OFFSET_MINUTES.
    existing_vars = client.serverless.v1.services(service.sid).environments(env.sid).variables.list(limit=100)
    var_sid = None
    for v in existing_vars:
        if v.key == "LOCAL_TZ_OFFSET_MINUTES":
            var_sid = v.sid
            break
    if var_sid:
        client.serverless.v1.services(service.sid).environments(env.sid).variables(var_sid).update(
            value=str(args.local_tz_offset_minutes)
        )
    else:
        client.serverless.v1.services(service.sid).environments(env.sid).variables.create(
            key="LOCAL_TZ_OFFSET_MINUTES", value=str(args.local_tz_offset_minutes)
        )

    # 4) Create or reuse Asset (service-account key)
    asset = None
    for a in client.serverless.v1.services(service.sid).assets.list(limit=50):
        if getattr(a, "friendly_name", None) == "firebase-service-account":
            asset = a
            break
    if asset is None:
        asset = client.serverless.v1.services(service.sid).assets.create(
            friendly_name="firebase-service-account"
        )

    # 5) Create or reuse Function container
    function = None
    for fn in client.serverless.v1.services(service.sid).functions.list(limit=50):
        if getattr(fn, "friendly_name", None) == "processSmsAttendance":
            function = fn
            break
    if function is None:
        function = client.serverless.v1.services(service.sid).functions.create(
            friendly_name="processSmsAttendance"
        )

    # Upload endpoints need API key + secret
    temp_key = _twilio_create_temp_api_key(account_sid, auth_token)
    api_key_sid = temp_key["sid"]
    api_key_secret = temp_key["secret"]

    try:
        # 6) Upload private Asset version (service account JSON)
        asset_version_sid = _upload_asset_version(
            api_key_sid=api_key_sid,
            api_key_secret=api_key_secret,
            service_sid=service.sid,
            asset_sid=asset.sid,
            asset_path="/firebase-service-account.json",
            visibility="private",
            content_bytes=sa_bytes,
            filename="firebase-service-account.json",
            content_type="application/json",
        )

        # 7) Upload Function version
        js_code = _render_twilio_function_js("/firebase-service-account.json")
        function_version_sid = _upload_function_version(
            api_key_sid=api_key_sid,
            api_key_secret=api_key_secret,
            service_sid=service.sid,
            function_sid=function.sid,
            function_path=args.function_path,
            visibility="public",
            js_code=js_code,
        )
    finally:
        if not args.keep_temp_api_key:
            _twilio_delete_api_key(account_sid, auth_token, api_key_sid)

    # 8) Build with dependency + runtime
    build_kwargs: Dict[str, Any] = {
        "asset_versions": [asset_version_sid],
        "function_versions": [function_version_sid],
        "dependencies": json.dumps([{"name": "firebase-admin", "version": "^12.0.0"}]),
    }
    runtime = (args.runtime or "").strip()
    if runtime:
        build_kwargs["runtime"] = runtime
    build = client.serverless.v1.services(service.sid).builds.create(**build_kwargs)

    # Poll build status
    deadline = time.time() + 120
    while True:
        b = client.serverless.v1.services(service.sid).builds(build.sid).fetch()
        status = getattr(b, "status", "").lower()
        if status == "completed":
            break
        if status == "failed":
            raise SystemExit(f"Twilio Build failed: {b.sid}")
        if time.time() > deadline:
            raise SystemExit("Timed out waiting for Twilio Build to complete.")
        time.sleep(2)

    # 9) Deploy build to environment
    client.serverless.v1.services(service.sid).environments(env.sid).deployments.create(
        build_sid=build.sid
    )

    # Fetch environment domain
    env_fresh = client.serverless.v1.services(service.sid).environments(env.sid).fetch()
    domain_name = getattr(env_fresh, "domain_name", None) or getattr(env_fresh, "domainName", None)
    if not domain_name:
        raise SystemExit("Could not determine Twilio Environment domainName after deploy.")

    function_path = _ensure_leading_slash(args.function_path)
    function_url = f"https://{domain_name}{function_path}"

    # 10) Update phone number webhook
    if not args.skip_phone_webhook_update:
        nums = client.incoming_phone_numbers.list(
            phone_number=args.twilio_phone_number, limit=1
        )
        if not nums:
            raise SystemExit(
                "Could not find Twilio IncomingPhoneNumber by phone number. "
                "Check the number is in this Twilio account and formatted as E.164."
            )
        num = nums[0]
        num.update(sms_url=function_url, sms_method="POST")

    print("\nSUCCESS")
    print(f"Service SID:      {service.sid}")
    print(f"Environment SID:  {env.sid}")
    print(f"Domain:           https://{domain_name}/")
    print(f"Function URL:     {function_url}")
    print("\nNext (Flutter):")
    print(f"  flutter run --dart-define=SMS_GATEWAY_NUMBER={args.twilio_phone_number}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
