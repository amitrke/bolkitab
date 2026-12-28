# ML Kit creates its components by class name. Without these rules the release
# build strips their constructors and the translation plugin fails to register.
# The Flutter Gradle plugin picks this file up by itself.
-keep class * implements com.google.firebase.components.ComponentRegistrar { <init>(); }
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.gms.internal.mlkit_** { *; }
