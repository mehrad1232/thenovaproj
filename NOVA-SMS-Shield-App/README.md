# NOVA SMS Shield 3.0.0

A redesigned iOS 12 companion dashboard for the NOVA jailbreak tweak.

- New 3.0 interface and visible version label.
- Asynchronous scan UI with a real scan status and database error state.
- Persian/Arabic digit and character normalization.
- Risk scoring for phishing language, suspicious URLs, URL shorteners and financial requests.
- Search, high-risk filter, persistent sender watchlist and automation settings.

**Important:** a normally signed/sandboxed IPA cannot read the protected Messages database on iOS. The companion app will therefore report that the database is locked unless installed in a privileged jailbreak environment. For the working Messages integration, install the NOVA DEB tweak. The local watchlist is not a system SMS block and does not stop carrier delivery.

The unsigned IPA is for testing/signing only; the DEB is the jailbreak integration.


### 3.0.1 additions
- Branded iOS home-screen icon.
- Local notifications for newly detected high-risk SMS after notification permission is granted.
