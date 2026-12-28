# Known limitations

- The GitHub commit inspected on 27 December 2026 contains 2.27.0. Development packages through 2.31.0 are available separately; actual local installation should be checked.
- Ordinary financial and independent receipt stores are not application-encrypted at rest. Module protection is not uniform.
- Encrypted backup coverage is incomplete for newer independent stores. Cross-store restore is not fully atomic.
- Drive upload requires user configuration and live authentication testing; no general live background sync exists.
- Debug signing is present in the inspected release build configuration. Production distribution needs a stable, reviewed signing process.
- Android is the main target. Desktop support is limited and has not been freshly built here.
- OCR can misread merchant names, prices and dates; manual review remains necessary.
- Personal estimates depend on recorded history. There is no validated population-wide prediction accuracy.
- English/Tamil translation coverage and accessibility need further review.
- A source-level and dependency license review, comprehensive security audit, and live platform verification remain open.
