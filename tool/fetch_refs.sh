#!/usr/bin/env bash
# Clones the reference sources into .refs/ at fixed commits. Read-only, git-ignored.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .refs

fetch() {
  local name="$1" url="$2" commit="$3" dir=".refs/$1"
  if [ "$(git -C "$dir" rev-parse HEAD 2>/dev/null || true)" = "$commit" ]; then
    echo "ok      $name"
    return
  fi
  rm -rf "$dir"
  git init -q "$dir"
  git -C "$dir" remote add origin "$url"
  git -C "$dir" fetch -q --depth 1 origin "$commit"
  git -C "$dir" -c advice.detachedHead=false checkout -q FETCH_HEAD
  echo "fetched $name"
}

fetch gu_kulupler https://github.com/muhammedeminalan/gu_kulupler.git 78159e7dd5b0fe283b76697665ced3dc496e33af
fetch firestore_odm https://github.com/SylphxAI/firestore_odm.git e43b9ce564c0f0b136affd9104b90e9f059ab23e
fetch firestoreodm-flutter https://github.com/FirebaseExtended/firestoreodm-flutter.git cfcf372387c12b6f6f488bd17c8651ca6dda40af
fetch flutterfire_gen https://github.com/kosukesaigusa/flutterfire_gen.git c1f97daed4d98d1f902a261228e0b31fb7fdc59c
fetch firebase_rules https://github.com/IO-Design-Team/firebase_rules.git 28412f7169cfdd19a88834247625fceaf5987398
