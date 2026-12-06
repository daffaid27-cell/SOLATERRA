import 'package:solaterra/features/cloud_sync/services/persistent_photo_store.dart';

/// Android/iOS/VM: tanpa penyimpanan browser (foto memakai file lokal permanen).
PersistentPhotoStore createPlatformPersistentPhotoStore() =>
    NoopPersistentPhotoStore();
