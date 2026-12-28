#!/usr/bin/env python3
"""Patch the Gradle file that `flutter create` generates.

- minSdk 34 (Android 14; the app is built for one modern phone, a Galaxy S24 FE)
- arm64-v8a only
- release signing from PL_KEYSTORE_PATH / PL_KEYSTORE_PASSWORD / PL_KEY_ALIAS / PL_KEY_PASSWORD

Safe to run twice. Works with build.gradle.kts and build.gradle.
"""
import re
import sys
from pathlib import Path

kts = Path("android/app/build.gradle.kts")
groovy = Path("android/app/build.gradle")

if kts.exists():
    p, is_kts = kts, True
elif groovy.exists():
    p, is_kts = groovy, False
else:
    sys.exit("No android/app/build.gradle(.kts) — run `flutter create .` first")

s = p.read_text()

# 1. minSdk 34
s, n = re.subn(r"minSdk\s*=\s*[^\n]+", "minSdk = 34", s) if is_kts else re.subn(r"minSdkVersion\s+[^\n]+", "minSdkVersion 34", s)
if n == 0:
    sys.exit(f"{p}: minSdk line not found")

# 1b. compile/target SDK 36 (Android 16 Live Updates for the Now Bar)
if is_kts:
    s = re.sub(r"compileSdk\s*=\s*flutter\.compileSdkVersion", "compileSdk = maxOf(36, flutter.compileSdkVersion)", s)
    s = re.sub(r"targetSdk\s*=\s*flutter\.targetSdkVersion", "targetSdk = maxOf(36, flutter.targetSdkVersion)", s)
else:
    s = re.sub(r"compileSdk(Version)?\s+flutter\.compileSdkVersion", "compileSdkVersion Math.max(36, flutter.compileSdkVersion)", s)
    s = re.sub(r"targetSdk(Version)?\s+flutter\.targetSdkVersion", "targetSdkVersion Math.max(36, flutter.targetSdkVersion)", s)

# 2. arm64 only (PL_ABI=none skips the filter, for emulator smoke tests)
import os
if os.environ.get("PL_ABI") != "none" and "abiFilters" not in s:
    m = re.search(r"(^\s*defaultConfig\s*\{[^\n]*\n)", s, re.M)
    if not m:
        sys.exit(f"{p}: defaultConfig not found")
    block = (
        '        ndk {\n            abiFilters.clear()\n            abiFilters.add("arm64-v8a")\n        }\n'
        if is_kts
        else "        ndk {\n            abiFilters 'arm64-v8a'\n        }\n"
    )
    s = s[: m.end()] + block + s[m.end():]

# 3. release signing
if "PL_KEYSTORE_PATH" not in s:
    if is_kts:
        sign = """    signingConfigs {
        create("release") {
            storeFile = file(System.getenv("PL_KEYSTORE_PATH") ?: "../../tool/planner.jks")
            storePassword = System.getenv("PL_KEYSTORE_PASSWORD") ?: "planner-local"
            keyAlias = System.getenv("PL_KEY_ALIAS") ?: "planner"
            keyPassword = System.getenv("PL_KEY_PASSWORD") ?: "planner-local"
        }
    }

"""
        ref = 'signingConfigs.getByName("release")'
    else:
        sign = """    signingConfigs {
        release {
            storeFile file(System.getenv("PL_KEYSTORE_PATH") ?: "../../tool/planner.jks")
            storePassword System.getenv("PL_KEYSTORE_PASSWORD") ?: "planner-local"
            keyAlias System.getenv("PL_KEY_ALIAS") ?: "planner"
            keyPassword System.getenv("PL_KEY_PASSWORD") ?: "planner-local"
        }
    }

"""
        ref = "signingConfigs.release"
    m = re.search(r"^(\s*)buildTypes\s*\{", s, re.M)
    if not m:
        sys.exit(f"{p}: buildTypes not found")
    s = s[: m.start()] + sign + s[m.start():]
    s, n = re.subn(r"signingConfig\s*=?\s*signingConfigs(\.debug|\.getByName\(\"debug\"\))", f"signingConfig = {ref}", s)
    if n == 0:
        sys.exit(f"{p}: debug signingConfig line not found")

# 4. keep rules (see android/app/proguard-rules.pro)
if "proguard-rules.pro" not in s:
    m = re.search(r"(^\s*release\s*\{[^\n]*\n)", s, re.M)
    if not m:
        sys.exit(f"{p}: release build type not found")
    line = (
        '            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")\n'
        if is_kts
        else "            proguardFiles getDefaultProguardFile('proguard-android-optimize.txt'), 'proguard-rules.pro'\n"
    )
    s = s[: m.end()] + line + s[m.end():]

# 4b. core library desugaring (flutter_local_notifications needs it)
if "isCoreLibraryDesugaringEnabled" not in s and "coreLibraryDesugaringEnabled" not in s:
    m = re.search(r"(^\s*compileOptions\s*\{[^\n]*\n)", s, re.M)
    if not m:
        sys.exit(f"{p}: compileOptions not found")
    s = s[: m.end()] + ("        isCoreLibraryDesugaringEnabled = true\n" if is_kts else "        coreLibraryDesugaringEnabled true\n") + s[m.end():]
    s = s.rstrip() + (
        '\n\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n}\n'
        if is_kts
        else "\n\ndependencies {\n    coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.4'\n}\n"
    )

p.write_text(s)

# 5. R8 compat mode: full mode also strips classes that libraries build by reflection.
gp = Path("android/gradle.properties")
if gp.exists() and "android.enableR8.fullMode" not in gp.read_text():
    gp.write_text(gp.read_text().rstrip() + "\nandroid.enableR8.fullMode=false\n")

print(f"{p}: minSdk 34, arm64-v8a, release signing, keep rules")
