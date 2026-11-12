# R8 keep rules for release builds.

# Room finds each database's generated "<Name>_Impl" class by name at runtime.
# WorkManager (pulled in by the Google Mobile Ads SDK) uses Room for
# androidx.work.impl.WorkDatabase. If R8 renames WorkDatabase_Impl the app
# crashes on launch with "Failed to create an instance of
# androidx.work.impl.WorkDatabase".
-keep class * extends androidx.room.RoomDatabase { <init>(); }
-keep class androidx.work.impl.WorkDatabase_Impl { *; }
-keep class androidx.work.impl.** extends androidx.room.RoomDatabase { *; }

# WorkManager creates workers and input mergers by class name.
-keep class * extends androidx.work.ListenableWorker {
    public <init>(android.content.Context, androidx.work.WorkerParameters);
}
-keep class * extends androidx.work.InputMerger { <init>(); }
