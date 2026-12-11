# AJ Network

Flutter app: OLT/ONU monitor + LOS/weak-signal alerts + MikroTik connection.

## Setup
    flutter create --org com.ajnetwork --project-name aj_network .
    flutter pub get
    flutter run
    flutter build apk --release

`flutter create .` generates the android/ios folders; the lib/ and pubspec.yaml here stay as they are.
The GitHub workflow adds the INTERNET permission automatically; if you build locally, add it to android/app/src/main/AndroidManifest.xml.
