#!/usr/bin/env python3
"""
Rebuild Firestore login lookup docs used for phone/employee-code login.

This project uses a public collection `login_lookup/{docId}` so the app can
resolve a phone/employee-code to an email *before* Firebase Auth login.

Doc IDs:
  - phone_<digits>  (digits only, e.g. phone_919876543210)
  - code_<EMP001>   (uppercased employeeCode)

Each lookup doc contains:
  - type: "phone" | "code"
  - uid:  employee Firebase Auth UID
  - email: employee email (used for sign-in)
  - isActive: bool
  - updatedAt: ISO timestamp

Usage:
  pip install firebase-admin
  python tools/rebuild_login_lookup.py --service-account-json "C:\\path\\to\\service.json"
"""

from __future__ import annotations

import argparse
import datetime as dt
import re
from typing import Dict, Iterable, Tuple

import firebase_admin
from firebase_admin import credentials, firestore


def _digits_only(value: str) -> str:
    return re.sub(r"\D", "", value or "")


def _phone_lookup_id(phone_e164: str) -> str:
    digits = _digits_only(phone_e164)
    return f"phone_{digits}" if digits else ""


def _code_lookup_id(code: str) -> str:
    norm = (code or "").strip().upper()
    return f"code_{norm}" if norm else ""


def _iter_lookup_docs(employee: Dict) -> Iterable[Tuple[str, Dict]]:
    uid = (employee.get("id") or "").strip()
    email = (employee.get("email") or "").strip()
    phone = (employee.get("phone") or "").strip()
    code = (employee.get("employeeCode") or "").strip()
    is_active = bool(employee.get("isActive", True))

    if not uid or not email:
        return []

    now = dt.datetime.utcnow().replace(tzinfo=dt.timezone.utc).isoformat()

    docs = []
    phone_id = _phone_lookup_id(phone)
    if phone_id:
        docs.append(
            (
                phone_id,
                {
                    "type": "phone",
                    "uid": uid,
                    "email": email,
                    "isActive": is_active,
                    "updatedAt": now,
                },
            )
        )

    code_id = _code_lookup_id(code)
    if code_id:
        docs.append(
            (
                code_id,
                {
                    "type": "code",
                    "uid": uid,
                    "email": email,
                    "isActive": is_active,
                    "updatedAt": now,
                },
            )
        )

    return docs


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Rebuild Firestore login_lookup docs from employees collection."
    )
    parser.add_argument(
        "--service-account-json",
        required=True,
        help="Path to Firebase service-account JSON (admin SDK).",
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Print what would be written, without writing.",
    )
    args = parser.parse_args()

    cred = credentials.Certificate(args.service_account_json)
    firebase_admin.initialize_app(cred)
    db = firestore.client()

    employees = list(db.collection("employees").stream())
    print(f"Found employees: {len(employees)}")

    writes = 0
    batch = db.batch()
    batch_ops = 0

    for snap in employees:
        data = snap.to_dict() or {}
        data.setdefault("id", snap.id)

        for doc_id, payload in _iter_lookup_docs(data):
            writes += 1
            if args.dry_run:
                print(f"[DRY] login_lookup/{doc_id} -> {payload}")
                continue

            ref = db.collection("login_lookup").document(doc_id)
            batch.set(ref, payload, merge=True)
            batch_ops += 1

            # Firestore batch limit is 500 operations
            if batch_ops >= 450:
                batch.commit()
                batch = db.batch()
                batch_ops = 0

    if not args.dry_run and batch_ops > 0:
        batch.commit()

    print(f"Upserted lookup docs: {writes}" + (" (dry-run)" if args.dry_run else ""))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

