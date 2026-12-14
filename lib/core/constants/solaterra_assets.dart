import 'package:solaterra/features/cultivation_flow/models/cultivation_flow_state.dart';
import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';

/// Pemetaan terpusat seluruh aset resmi SOLATERRA (branding, features,
/// dan illustrations) agar konsisten di seluruh aplikasi.
class SolaterraAssets {
  SolaterraAssets._();

  // =============================
  // BRANDING
  // =============================
  static const String brandAppIcon =
      'assets/images/branding/solaterra_app_icon.png';
  static const String brandSymbol =
      'assets/images/branding/solaterra_symbol.png';
  static const String brandSymbolSquare =
      'assets/images/branding/solaterra_symbol_square.png';

  // =============================
  // FEATURES (10 MODUL RESMI)
  // =============================
  static const String featureSolaseed =
      'assets/images/features/solaseed.png';
  static const String featureSolacare =
      'assets/images/features/solacare.png';
  static const String featureSolasoil =
      'assets/images/features/solasoil.png';
  static const String featureSolaspace =
      'assets/images/features/solaspace.png';
  static const String featureSolaclimate =
      'assets/images/features/solaclimate.png';
  static const String featureSolagrow =
      'assets/images/features/solagrow.png';
  static const String featureSolaharvest =
      'assets/images/features/solaharvest.png';
  static const String featureSolainsight =
      'assets/images/features/solainsight.png';
  static const String featureSolafarm =
      'assets/images/features/solafarm.png';
  static const String featureSolaly =
      'assets/images/features/solaly.png';

  // =============================
  // ILLUSTRATIONS (KOMODITAS)
  // =============================
  static const String illusCabaiMerahBesar =
      'assets/images/illustrations/cabai_merah_besar.png';
  static const String illusCabaiRawit =
      'assets/images/illustrations/cabai_rawit.png';
  static const String illusTerongUngu =
      'assets/images/illustrations/terong_ungu.png';
  static const String illusKentangKonsumsi =
      'assets/images/illustrations/kentang_konsumsi.png';
  static const String illusPaprika =
      'assets/images/illustrations/paprika.png';
  static const String illusTomatDeterminate =
      'assets/images/illustrations/tomat_determinate.png';
  static const String illusTomatIndeterminate =
      'assets/images/illustrations/tomat_indeterminate.png';

  /// Mengembalikan aset logo resmi untuk masing-masing tahap budidaya.
  static String forStage(CultivationStageId stage) {
    switch (stage) {
      case CultivationStageId.solaspace:
        return featureSolaspace;
      case CultivationStageId.solaclimate:
        return featureSolaclimate;
      case CultivationStageId.solaseed:
        return featureSolaseed;
      case CultivationStageId.solasoil:
        return featureSolasoil;
      case CultivationStageId.solagrow:
        return featureSolagrow;
      case CultivationStageId.solacare:
        return featureSolacare;
      case CultivationStageId.solaharvest:
        return featureSolaharvest;
    }
  }

  /// Mengembalikan aset ilustrasi resmi untuk komoditas Solanaceae.
  static String illustrationForCrop(SpaceCropId cropId) {
    switch (cropId) {
      case SpaceCropId.cabaiMerahBesar:
        return illusCabaiMerahBesar;
      case SpaceCropId.cabaiRawit:
        return illusCabaiRawit;
      case SpaceCropId.terongUngu:
        return illusTerongUngu;
      case SpaceCropId.kentangKonsumsi:
        return illusKentangKonsumsi;
      case SpaceCropId.paprika:
        return illusPaprika;
      case SpaceCropId.tomatDeterminate:
        return illusTomatDeterminate;
      case SpaceCropId.tomatIndeterminate:
        return illusTomatIndeterminate;
    }
  }
}
