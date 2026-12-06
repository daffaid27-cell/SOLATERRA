import 'package:solaterra/features/cloud_sync/services/indexeddb_photo_store_web.dart';
import 'package:solaterra/features/cloud_sync/services/persistent_photo_store.dart';

/// Flutter Web: penyimpanan foto offline persisten berbasis IndexedDB.
PersistentPhotoStore createPlatformPersistentPhotoStore() =>
    IndexedDbPersistentPhotoStore();
