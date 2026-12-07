# home_widget uses WorkManager, which uses Room. R8 removes Room's generated
# database classes (created by reflection) and the app crashes at start-up.
-keep class * extends androidx.room.RoomDatabase { <init>(); }
-keep class androidx.work.impl.WorkDatabase_Impl { *; }
-keep class androidx.work.** { *; }
-keep class androidx.room.** { *; }
-keep class es.antonborri.home_widget.** { *; }
-keep class com.formulasea.planner.** { *; }
-dontwarn com.google.errorprone.annotations.**
-dontwarn javax.annotation.**

# flutter_local_notifications stores scheduled notifications with Gson.
-keep class com.dexterous.** { *; }
-keepattributes Signature
-keepattributes *Annotation*
-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken
-keep class * implements com.google.gson.TypeAdapterFactory
-keep class * implements com.google.gson.JsonSerializer
-keep class * implements com.google.gson.JsonDeserializer
