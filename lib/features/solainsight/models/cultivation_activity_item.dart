/// Sumber modul untuk setiap entri log aktivitas gabungan Beranda & SOLAINSIGHT.
enum CultivationActivityModule {
  solagrow('SOLAGROW'),
  solaharvest('SOLAHARVEST'),
  solaseed('SOLASEED'),
  solasoil('SOLASOIL'),
  solacare('SOLACARE'),
  solaspaceManual('SOLASPACE'),
  solaspaceAiGarden('SOLASPACE AI'),
  solaclimate('SOLACLIMATE');

  final String label;

  const CultivationActivityModule(this.label);
}

/// Satu item kronologis pada log aktivitas budidaya gabungan lintas modul.
class CultivationActivityItem {
  final String id;
  final CultivationActivityModule module;
  final String title;
  final String subtitle;
  final DateTime timestamp;
  final String? badgeLabel;

  const CultivationActivityItem({
    required this.id,
    required this.module,
    required this.title,
    required this.subtitle,
    required this.timestamp,
    this.badgeLabel,
  });
}
