# Local Android compatibility patch

Source: the published `flutter_inappwebview_android` 1.1.3 package, distributed under Apache-2.0 (LICENSE retained). This copy includes its Android and Dart implementation. The application uses the original public plugin API, including CookieManager. No login or WebView runtime logic has been changed.

Changes to `android/build.gradle`:

- Both build types use `proguard-android-optimize.txt`, as required by AGP 9.
- `compileSdk` is 36 to match the application's already installed platform. The plugin minimum Android version is unchanged.

Remove the path override when upstream publishes a compatible release and the app has passed an Android build and login test.
