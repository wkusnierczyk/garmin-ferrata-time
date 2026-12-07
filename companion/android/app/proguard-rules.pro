# The Connect IQ Mobile SDK binds to Garmin Connect's AIDL service and deserialises the watch's
# messages by reflection-free code, but its AIDL stubs and Parcelables are looked up by name.
-keep class com.garmin.android.connectiq.** { *; }
-keep class com.garmin.android.apps.connectmobile.connectiq.** { *; }
-keep class com.garmin.monkeybrains.** { *; }
