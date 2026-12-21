# NOVA SMS Shield

<p align="center">
  <strong>SMS promotion detection for jailbroken iPhone 5s</strong><br>
  <sub>iOS 12.5.8 · NOVA Glass interface</sub>
</p>

<p align="center">
  <img alt="iOS 12.5.8" src="https://img.shields.io/badge/iOS-12.5.8-5865F2?style=for-the-badge">
  <img alt="iPhone 5s" src="https://img.shields.io/badge/Device-iPhone%205s-111827?style=for-the-badge">
  <img alt="Build" src="https://github.com/mehrad1232/thenovaproj/actions/workflows/build-nova-sms.yml/badge.svg">
</p>

## Features
- Reads recent SMS text from the iOS SMS database inside MobileSMS.
- Scores Persian and English promotions using discount terms, percentages, links and emoji patterns.
- Shows sender IDs, previews and a multi-select dashboard.
- Maintains a local NOVA sender list with block/unblock actions.
- Remove selected senders from the current results list.

## Important limitations
The local NOVA block list is **not carrier-level SMS blocking**. This initial build records selected senders locally; it does not prevent network delivery, delete original SMS records, or modify Apple's system-wide blocked contacts list. Remove only affects the current results view.

The SMS database schema and private Messages UI classes can vary by iOS build. Use a device backup and a compatible rootful jailbreak with MobileSubstrate.

## Build
GitHub Actions uses Theos and an iPhoneOS SDK to build an arm64 Debian package. Run the workflow manually from Actions or push changes under this project directory. The generated package is uploaded as a workflow artifact.

## Files
- Makefile — Theos build configuration
- control — Debian package metadata
- Tweak.xm — SMS scan, scoring and dashboard
- .github/workflows/build.yml — automated build
