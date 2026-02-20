## Flutter
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

## ML Kit
-keep class com.google.mlkit.** { *; }
-dontwarn com.google.mlkit.**

## SQLCipher
-keep class net.sqlcipher.** { *; }
-dontwarn net.sqlcipher.**

## Google Play Billing
-keep class com.android.vending.billing.** { *; }

## Google Mobile Ads
-keep class com.google.android.gms.ads.** { *; }

## Google Play Core (deferred components)
-dontwarn com.google.android.play.core.splitcompat.**
-dontwarn com.google.android.play.core.splitinstall.**
-dontwarn com.google.android.play.core.tasks.**
