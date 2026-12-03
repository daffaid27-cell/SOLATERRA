// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/solasoil/models/soil_input.dart';
import 'package:solaterra/features/solasoil/services/soil_controller.dart';
import 'package:solaterra/features/solasoil/widgets/soil_ui_tokens.dart';
import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';

/// Formulir masukan kondisi tanah untuk modul SOLASOIL.
///
/// Seluruh validasi domain dan perhitungan kesesuaian didelegasikan penuh ke
/// [SoilController] dan layanan Tahap 2 tanpa menduplikasi rumus agronomi.
class SoilInputForm extends StatefulWidget {
  final SoilController controller;

  const SoilInputForm({super.key, required this.controller});

  @override
  State<SoilInputForm> createState() => _SoilInputFormState();
}

class _SoilInputFormState extends State<SoilInputForm> {
  late final TextEditingController _phController;
  late final TextEditingController _moistureController;
  late final TextEditingController _nutrientController;
  final GlobalKey<FormFieldState<SoilTexture?>> _textureFieldKey =
      GlobalKey<FormFieldState<SoilTexture?>>();
  final List<String> _formatErrors = [];

  @override
  void initState() {
    super.initState();
    final initial = widget.controller.input;
    _phController = TextEditingController(
      text: initial.soilPh != null ? initial.soilPh!.toStringAsFixed(1) : '',
    );
    _moistureController = TextEditingController(
      text: initial.soilMoisturePercent != null
          ? initial.soilMoisturePercent!.toStringAsFixed(1)
          : '',
    );
    _nutrientController = TextEditingController(
      text: initial.nutrientNote ?? '',
    );
  }

  @override
  void dispose() {
    _phController.dispose();
    _moistureController.dispose();
    _nutrientController.dispose();
    super.dispose();
  }

  double? _parseOptionalDouble(String raw) {
    final normalized = raw.trim().replaceAll(',', '.');
    if (normalized.isEmpty) return null;
    return double.tryParse(normalized);
  }

  void _onPhChanged(String value) {
    if (_formatErrors.isNotEmpty) {
      setState(() => _formatErrors.clear());
    }
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      widget.controller.setSoilPh(null);
      return;
    }
    final parsed = _parseOptionalDouble(trimmed);
    if (parsed != null) {
      widget.controller.setSoilPh(parsed);
    }
  }

  void _onMoistureChanged(String value) {
    if (_formatErrors.isNotEmpty) {
      setState(() => _formatErrors.clear());
    }
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      widget.controller.setSoilMoisturePercent(null);
      return;
    }
    final parsed = _parseOptionalDouble(trimmed);
    if (parsed != null) {
      widget.controller.setSoilMoisturePercent(parsed);
    }
  }

  void _onNutrientChanged(String value) {
    if (_formatErrors.isNotEmpty) {
      setState(() => _formatErrors.clear());
    }
    widget.controller.setNutrientNote(value);
  }

  void _handleAnalyze() {
    FocusScope.of(context).unfocus();
    final parseErrors = <String>[];

    final phRaw = _phController.text.trim();
    final phVal = _parseOptionalDouble(phRaw);
    if (phRaw.isNotEmpty && phVal == null) {
      parseErrors.add('Format pH tanah harus berupa angka (contoh: 6.2).');
    }

    final moistRaw = _moistureController.text.trim();
    final moistVal = _parseOptionalDouble(moistRaw);
    if (moistRaw.isNotEmpty && moistVal == null) {
      parseErrors.add(
        'Format kelembapan tanah harus berupa angka (contoh: 60).',
      );
    }

    if (parseErrors.isNotEmpty) {
      setState(() {
        _formatErrors
          ..clear()
          ..addAll(parseErrors);
      });
      return;
    }

    if (_formatErrors.isNotEmpty) {
      setState(() => _formatErrors.clear());
    }

    final current = widget.controller.input;
    widget.controller.updateInput(
      SoilInput(
        cropId: current.cropId,
        soilPh: phVal,
        soilMoisturePercent: moistVal,
        soilTexture: current.soilTexture,
        nutrientNote: _nutrientController.text,
      ),
    );
    widget.controller.analyzeCurrentInput();
  }

  void _handleReset() {
    FocusScope.of(context).unfocus();
    _phController.clear();
    _moistureController.clear();
    _nutrientController.clear();
    _textureFieldKey.currentState?.didChange(null);
    if (_formatErrors.isNotEmpty) {
      setState(() => _formatErrors.clear());
    }
    widget.controller.resetForm();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final input = controller.input;
    final activeRule = controller.activeRule;
    final phThreshold = activeRule.phThreshold;
    final allErrors = _formatErrors.isNotEmpty
        ? _formatErrors
        : controller.validationErrors;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: SoilUiTokens.forestGreen.withValues(alpha: 0.14),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: SoilUiTokens.eggplantPurple.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.terrain_rounded,
                  color: SoilUiTokens.eggplantPurple,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Input Kondisi Tanah',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: SoilUiTokens.forestGreen,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Masukkan hasil ukur atau pengamatan lahan untuk evaluasi deterministik.',
                      style: TextStyle(fontSize: 11.5, color: Colors.black54),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Text(
            'Pilih Komoditas Solanaceae',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.bold,
              color: SoilUiTokens.forestGreen,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: SpaceCropId.values.map((crop) {
              final isSelected = crop == input.cropId;
              return ChoiceChip(
                label: Text(crop.displayName),
                selected: isSelected,
                onSelected: (_) => controller.selectCrop(crop),
                selectedColor: SoilUiTokens.forestGreen,
                backgroundColor: SoilUiTokens.botanicalCream,
                labelStyle: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: isSelected ? Colors.white : SoilUiTokens.forestGreen,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(
                    color: SoilUiTokens.forestGreen.withValues(
                      alpha: isSelected ? 1.0 : 0.2,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
            decoration: BoxDecoration(
              color: SoilUiTokens.botanicalCream,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              'Acuan pH literatur ${input.cropId.displayName}: '
              '${phThreshold.optimalMin.toStringAsFixed(1)}–${phThreshold.optimalMax.toStringAsFixed(1)} '
              '(${phThreshold.verificationStatus.label}).',
              style: const TextStyle(
                fontSize: 11,
                color: SoilUiTokens.forestGreen,
                fontWeight: FontWeight.w600,
                height: 1.35,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'pH Tanah (0–14)',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: SoilUiTokens.forestGreen,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      key: const Key('soil_ph_field'),
                      controller: _phController,
                      onChanged: _onPhChanged,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      textInputAction: TextInputAction.next,
                      decoration: _fieldDecoration(hintText: 'Contoh: 6.2'),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Kelembapan Tanah (%)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: SoilUiTokens.forestGreen,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      key: const Key('soil_moisture_field'),
                      controller: _moistureController,
                      onChanged: _onMoistureChanged,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      textInputAction: TextInputAction.next,
                      decoration: _fieldDecoration(hintText: 'Contoh: 60'),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'Tekstur Tanah',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: SoilUiTokens.forestGreen,
            ),
          ),
          const SizedBox(height: 6),
          KeyedSubtree(
            key: const Key('soil_texture_dropdown'),
            child: DropdownButtonFormField<SoilTexture?>(
              key: _textureFieldKey,
              initialValue: input.soilTexture,
              isExpanded: true,
              decoration: _fieldDecoration(
                hintText: 'Pilih tekstur tanah (opsional)',
              ),
              items: [
                const DropdownMenuItem<SoilTexture?>(
                  value: null,
                  child: Text(
                    '— Belum dipilih (opsional) —',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, color: Colors.black54),
                  ),
                ),
                ...SoilTexture.values.map(
                  (texture) => DropdownMenuItem<SoilTexture?>(
                    value: texture,
                    child: Text(
                      texture.label,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                ),
              ],
              onChanged: controller.setSoilTexture,
            ),
          ),
          if (input.soilTexture != null) ...[
            const SizedBox(height: 5),
            Text(
              input.soilTexture!.shortDescription,
              style: const TextStyle(
                fontSize: 11,
                color: Colors.black54,
                height: 1.35,
              ),
            ),
          ],
          const SizedBox(height: 12),
          const Text(
            'Catatan Unsur Hara (Opsional)',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: SoilUiTokens.forestGreen,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            key: const Key('soil_nutrient_field'),
            controller: _nutrientController,
            onChanged: _onNutrientChanged,
            maxLines: 2,
            minLines: 1,
            textInputAction: TextInputAction.done,
            decoration: _fieldDecoration(
              hintText: 'Contoh: Sudah diberi kompos dasar / indikasi hara',
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Catatan unsur hara disimpan terpisah sebagai referensi dan tidak otomatis dihitung sebagai faktor pendukung.',
            style: TextStyle(fontSize: 10.5, color: Colors.black54, height: 1.3),
          ),
          if (allErrors.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: SoilUiTokens.tomatoRed.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: SoilUiTokens.tomatoRed.withValues(alpha: 0.35),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: allErrors
                    .map(
                      (error) => Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.error_outline,
                              size: 16,
                              color: SoilUiTokens.tomatoRed,
                            ),
                            const SizedBox(width: 7),
                            Expanded(
                              child: Text(
                                error,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: SoilUiTokens.tomatoRed,
                                  fontWeight: FontWeight.w600,
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  key: const Key('soil_analyze_button'),
                  onPressed: _handleAnalyze,
                  icon: const Icon(Icons.science_outlined, size: 18),
                  label: const Text(
                    'Analisis Kesesuaian Tanah',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: SoilUiTokens.forestGreen,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                key: const Key('soil_reset_button'),
                onPressed: _handleReset,
                style: OutlinedButton.styleFrom(
                  foregroundColor: SoilUiTokens.forestGreen,
                  side: BorderSide(
                    color: SoilUiTokens.forestGreen.withValues(alpha: 0.45),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
                child: const Text('Reset'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'Catatan: Sistem hanya mengevaluasi data yang Anda masukkan dan tidak menampilkan angka sensor aktual jika perangkat pengukuran belum tersedia.',
            style: TextStyle(fontSize: 10.5, color: Colors.black54, height: 1.35),
          ),
        ],
      ),
    );
  }

  static InputDecoration _fieldDecoration({required String hintText}) {
    return InputDecoration(
      hintText: hintText,
      hintStyle: const TextStyle(fontSize: 12.5, color: Colors.black45),
      filled: true,
      fillColor: SoilUiTokens.botanicalCream,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(
          color: SoilUiTokens.forestGreen.withValues(alpha: 0.2),
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(
          color: SoilUiTokens.forestGreen.withValues(alpha: 0.2),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(
          color: SoilUiTokens.forestGreen,
          width: 1.5,
        ),
      ),
    );
  }
}
