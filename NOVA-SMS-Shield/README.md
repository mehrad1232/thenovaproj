# NOVA SMS Shield 2.0

<p align="center">
  <strong>On-device SMS intelligence for iPhone 5s</strong><br>
  <sub>iOS 12.5.8 · arm64 · rootful jailbreak · NOVA Glass UI</sub>
</p>

<p align="center">
  <img alt="iOS 12" src="https://img.shields.io/badge/iOS-12.5.8-5865F2?style=for-the-badge">
  <img alt="iPhone 5s" src="https://img.shields.io/badge/Device-iPhone%205s-111827?style=for-the-badge">
  <img alt="Version" src="https://img.shields.io/badge/NOVA-2.0-22C55E?style=for-the-badge">
  <img alt="Build" src="https://github.com/mehrad1232/thenovaproj/actions/workflows/build-nova-sms.yml/badge.svg">
</p>

## 2.0 highlights
- Rebuilt NOVA dashboard inside MobileSMS, with a compact dark glass interface.
- Scans the latest 1,000 text-bearing SMS database records off the main thread.
- Persian/Arabic digit normalization and Arabic Yeh/Kaf normalization.
- Stronger Persian + English risk scoring: phishing language, financial requests, suspicious links, URL shorteners, urgency and promotional phrases.
- Verification-code messages receive a small false-positive reduction unless other strong signals exist.
- Search by sender, body, or detection reason; All / Risk / Blocked views.
- Persistent sender selection and local blocklist with Block / Unblock actions.
- Automatic rescans at 2, 5, or 15 minute intervals while MobileSMS is open.
- Scan status, suspicious-message count and high-risk count.

## Important truth about blocking
The local blocklist is currently a NOVA classification/list feature. It does **not** stop the carrier from delivering SMS, delete messages, or guarantee system-wide suppression. The iOS 12 private Messages APIs required for reliable message-delivery interception vary by build and need device-level validation before they can safely be hooked. NOVA does not pretend otherwise.

## Automation limits
Automatic scanning is scheduled only while MobileSMS remains active. iOS may suspend the app when it is closed; this build does not claim an always-running daemon or guaranteed hourly reports.

## Build
GitHub Actions builds an arm64 Debian package with Theos. The IPA workflow also packages the companion UIKit app. Install the Debian package through your jailbreak package manager; keep a device backup before testing private-API tweaks.

## Project files
- `Tweak.xm` — in-app dashboard, scanner and local list
- `Makefile` — Theos configuration
- `control` — Debian package metadata
- `.github/workflows/build-nova-sms.yml` — tweak build
- `NOVA-SMS-Shield-App/` — companion IPA project
