# NOVA SMS Shield Companion 2.0

The iOS companion target is built for arm64 devices with iOS 12.0+ and is packaged as an unsigned IPA by GitHub Actions.

**Important:** an ordinary sandboxed IPA cannot independently read the protected Messages database or perform system-level SMS blocking. For the jailbroken iPhone 5s workflow, install the NOVA Debian tweak package to run the scanner inside MobileSMS. The companion IPA is not a substitute for that tweak and is not a signed installation package.

See the root `NOVA-SMS-Shield/README.md` for implemented features and limitations.
