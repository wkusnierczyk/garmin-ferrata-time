# The Connect IQ Mobile SDK binds to Garmin Connect's AIDL service and deserialises the watch's
# messages by reflection-free code, but its AIDL stubs and Parcelables are looked up by name.
-keep class com.garmin.android.connectiq.** { *; }
-keep class com.garmin.android.apps.connectmobile.connectiq.** { *; }
-keep class com.garmin.monkeybrains.** { *; }

# LiteRT-LM (#308) ships no rules of its own: its JNI library reaches its Kotlin classes (the engine,
# the conversation, the messages and their callbacks) by name, so none of them is renamed or removed.
-keep class com.google.ai.edge.litertlm.** { *; }
