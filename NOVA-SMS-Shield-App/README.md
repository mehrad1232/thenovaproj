# NOVA SMS Shield

Standalone UIKit app source for a jailbroken iPhone 5s running iOS 12.5.8.

- Objective-C / UIKit
- iOS deployment target 12.0
- arm64
- Reads the SMS database at /var/mobile/Library/SMS/sms.db (requires jailbreak-level filesystem access)
- Stores its NOVA-only hidden-sender list in the app Documents directory

## Important limitation
Apple does not provide public APIs for third-party apps to read the Messages database or block carrier SMS. Database access depends on installation location, process identity, filesystem permissions, and jailbreak policy. **Hide sender** only hides matching entries inside NOVA; it does not block delivery or modify Apple's blocked contacts list.

## Build
GitHub Actions builds an unsigned IPA for arm64. Download the artifact named **NOVA-SMS-Shield-unsigned-IPA** from the workflow run. An unsigned IPA may need ad-hoc signing or a jailbreak-compatible installation method before it can launch.

The app has not yet been tested on-device.