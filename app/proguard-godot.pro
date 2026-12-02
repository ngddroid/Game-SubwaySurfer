# Godot looks up its Java side and our plugin by reflection/JNI.
-keep class org.godotengine.** { *; }
-keep class com.ngstudio.cometcouriers.godot.CourierBridge { *; }
-keepclassmembers class * { @org.godotengine.godot.plugin.UsedByGodot *; }
-dontwarn org.godotengine.**
