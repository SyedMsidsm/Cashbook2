# The release build removes code it thinks is unused.

# WorkManager (the nightly backup) keeps its own little database and creates
# it by name. Without this the released app crashes as soon as it opens.
-keep class * extends androidx.room.RoomDatabase { <init>(); }
