import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';
import 'package:solaterra/features/solaspace/models/space_economics_models.dart';
import 'package:solaterra/features/solaspace/models/space_plan_record.dart';
import 'package:solaterra/features/solaspace/services/space_planner_service.dart';

/// Mesin perhitungan deterministik biaya produksi, penyusutan aset investasi,
/// hasil panen layak jual, pendapatan kotor, keuntungan bersih, margin,
/// rasio R/C, dan titik impas (BEP) untuk fitur SOLASPACE.
///
/// Prinsip integritas:
/// - Murni deterministik tanpa AI, tanpa mengarang harga/biaya/produktivitas,
///   dan tanpa membaca [SharedPreferences] secara langsung.
/// - Tidak membulatkan nilai numerik di tengah rangkaian perhitungan;
///   pembulatan nominal Rupiah dilakukan khusus pada lapisan tampilan UI.
/// - Memisahkan dimensi aritmetika keuntungan dari dimensi keandalan ekonomi
///   agar biaya parsial atau data panen parsial tidak tampil sebagai keuntungan
///   bersih aktual.
class SpaceEconomicsService {
  static const double _epsilon = 1e-9;

  const SpaceEconomicsService();

  /// Menghitung analisis biaya dan keuntungan deterministik berdasarkan
  /// [planResult] dari [SpacePlannerService] dan [input] ekonomi pengguna.
  SpaceEconomicsResult calculateEconomics({
    required SpaceCultivationMethod method,
    required SpacePlanResult planResult,
    required SpaceEconomicsInput input,
  }) {
    final errors = <String>[];
    _validateInputs(
      planResult: planResult,
      input: input,
      errors: errors,
    );
    if (errors.isNotEmpty) {
      throw SpaceValidationException(errors);
    }

    final formulas = <String>[];
    final assumptions = <String>[];
    final warnings = <String>[];

    // 1. Evaluasi kelayakan jual dan susut pascapanen (2 tahap anti hitung ganda).
    final marketableConfig = input.marketableConfig;
    final isMarketableAssumed = marketableConfig.marketablePercent == null;
    final isPostHarvestLossAssumed =
        marketableConfig.postHarvestLossPercent == null;
    final effectiveMarketablePercent =
        marketableConfig.marketablePercent ?? 100.0;
    final effectivePostHarvestLossPercent =
        marketableConfig.postHarvestLossPercent ?? 0.0;

    if (isMarketableAssumed) {
      assumptions.add(
        'Persentase hasil layak jual belum diisi pengguna sehingga diasumsikan '
        'sementara 100% (hasil biologis bruto tanpa potongan sortasi).',
      );
      warnings.add(
        'Persentase hasil layak jual masih menggunakan asumsi sistem 100% '
        '(belum dikonfirmasi pengguna); keandalan dibatasi maksimal ESTIMASI PARSIAL.',
      );
    }
    if (isPostHarvestLossAssumed) {
      assumptions.add(
        'Persentase susut/kerusakan pascapanen belum diisi pengguna sehingga '
        'diasumsikan sementara 0%.',
      );
      warnings.add(
        'Persentase susut pascapanen masih menggunakan asumsi sistem 0% '
        '(belum dikonfirmasi pengguna); keandalan dibatasi maksimal ESTIMASI PARSIAL.',
      );
    }

    // 2. Evaluasi alokasi penyusutan aset investasi per siklus.
    final invEval = _evaluateInvestments(
      items: input.investmentCosts,
      formulas: formulas,
      assumptions: assumptions,
      warnings: warnings,
    );

    // 3. Evaluasi biaya operasional (non-volume vs perKgSellable).
    final opEval = _evaluateOperationalCosts(
      items: input.operationalCosts,
      planResult: planResult,
      formulas: formulas,
      warnings: warnings,
    );

    // 4. Cek potensi penghitungan ganda wadah (reusable vs disposable) & struktur (milik vs sewa).
    _checkPotentialDoubleCounting(
      operationalItems: input.operationalCosts,
      investmentItems: input.investmentCosts,
      opBreakdowns: opEval.breakdowns,
      invBreakdowns: invEval.summary.items,
      warnings: warnings,
    );

    // 5. Evaluasi kelengkapan biaya berdasarkan metode budidaya.
    final completenessEval = _evaluateCostCompleteness(
      method: method,
      operationalItems: input.operationalCosts,
      investmentItems: input.investmentCosts,
      opBreakdowns: opEval.breakdowns,
      invBreakdowns: invEval.summary.items,
    );

    if (completenessEval.completeness == SpaceCostCompleteness.empty) {
      warnings.add(
        'Komponen biaya produksi masih kosong; keuntungan bersih, margin, dan '
        'BEP tidak dihitung agar hasil tidak menyesatkan.',
      );
    } else if (completenessEval.completeness == SpaceCostCompleteness.partial) {
      final missingLabels = completenessEval.checks
          .where((c) => c.status == SpaceCostCategoryStatus.missingCore)
          .map((c) => c.label)
          .join(', ');
      warnings.add(
        'Sebagian kategori biaya inti untuk metode ${method.displayName} '
        'belum diisi ($missingLabels). Angka hasil bersifat surplus/defisit '
        'sementara, bukan keuntungan bersih aktual.',
      );
    }

    // 6. Normalisasi harga jual (jika tersedia).
    final sellingPrice = input.sellingPrice;
    double? normalizedPricePerKgIdr;
    if (sellingPrice?.pricePerUnitIdr != null) {
      normalizedPricePerKgIdr = normalizePriceToPerKg(sellingPrice!);
      formulas.add(
        'Harga jual ternormalisasi = ${_fmtNum(sellingPrice.pricePerUnitIdr!)} '
        '${sellingPrice.unit.displayName} = ${_fmtNum(normalizedPricePerKgIdr)} Rp/kg',
      );
      if (sellingPrice.origin == SpacePriceOrigin.referenceData) {
        warnings.add(
          'Harga jual berasal dari data referensi pasar'
          '${sellingPrice.location != null ? ' (${sellingPrice.location})' : ''}, '
          'tidak otomatis sama dengan harga jual aktual di tingkat petani.',
        );
      }
    } else {
      warnings.add(
        'Harga jual belum diisi sehingga pendapatan kotor dan keuntungan bersih '
        'belum dapat dihitung.',
      );
    }

    // 7. Tentukan sumber dasar hasil panen & daftar skenario biologis (kg).
    final yieldSourceEval = _resolveYieldScenarios(
      planResult: planResult,
      marketableConfig: marketableConfig,
      assumptions: assumptions,
      warnings: warnings,
    );

    // 8. Tentukan status keandalan ekonomi (terpisah dari hasil aritmetika).
    final reliabilityStatus = _computeReliabilityStatus(
      planResult: planResult,
      yieldOrigin: yieldSourceEval.origin,
      hasScenarios: yieldSourceEval.biologicalScenarios.isNotEmpty,
      costCompleteness: completenessEval.completeness,
      hasPrice: normalizedPricePerKgIdr != null,
      isMarketableAssumed: isMarketableAssumed,
      isPostHarvestLossAssumed: isPostHarvestLossAssumed,
      hasAssumedFullOnSharedAsset: invEval.hasAssumedFullOnSharedAsset,
      priceOrigin: sellingPrice?.origin,
    );

    // 9. Hitung setiap skenario keuntungan secara deterministik.
    final fixedCycleCostIdr =
        opEval.baseOperationalCostIdr + invEval.summary.totalAllocationPerCycleIdr;
    final variableCostPerKgIdr = opEval.variableCostPerSellableKgIdr;

    if (normalizedPricePerKgIdr != null &&
        completenessEval.completeness != SpaceCostCompleteness.empty &&
        normalizedPricePerKgIdr - variableCostPerKgIdr <= _epsilon) {
      warnings.add(
        'Harga jual per kg (${_fmtNum(normalizedPricePerKgIdr)} Rp/kg) tidak '
        'melebihi biaya variabel per kg terjual '
        '(${_fmtNum(variableCostPerKgIdr)} Rp/kg) sehingga titik impas volume '
        '(BEP) tidak dapat dicapai.',
      );
    }

    final scenarioResults = <SpaceProfitScenarioResult>[];
    for (final rawScenario in yieldSourceEval.biologicalScenarios) {
      final bioKg = rawScenario.biologicalYieldKg;
      final gradedKg = bioKg * (effectiveMarketablePercent / 100.0);
      final netSellableKg =
          gradedKg * (1.0 - (effectivePostHarvestLossPercent / 100.0));

      final sellableLinkedCostIdr = variableCostPerKgIdr * netSellableKg;
      final totalOpCostIdr =
          opEval.baseOperationalCostIdr + sellableLinkedCostIdr;
      final totalCostIdr =
          totalOpCostIdr + invEval.summary.totalAllocationPerCycleIdr;

      final double? grossRevenueIdr = normalizedPricePerKgIdr != null
          ? netSellableKg * normalizedPricePerKgIdr
          : null;

      final bool canComputeProfit =
          grossRevenueIdr != null &&
          completenessEval.completeness != SpaceCostCompleteness.empty;

      final double? netProfitIdr =
          canComputeProfit ? grossRevenueIdr - totalCostIdr : null;

      final double? profitMarginPercent =
          canComputeProfit && grossRevenueIdr > _epsilon
              ? (netProfitIdr! / grossRevenueIdr) * 100.0
              : null;

      final double? revenueCostRatio =
          canComputeProfit && totalCostIdr > _epsilon
              ? grossRevenueIdr / totalCostIdr
              : null;

      final double? breakEvenSellableKg =
          canComputeProfit &&
                  (normalizedPricePerKgIdr! - variableCostPerKgIdr) > _epsilon
              ? fixedCycleCostIdr /
                  (normalizedPricePerKgIdr - variableCostPerKgIdr)
              : null;

      final double? breakEvenPricePerKgIdr =
          completenessEval.completeness != SpaceCostCompleteness.empty &&
                  netSellableKg > _epsilon
              ? totalCostIdr / netSellableKg
              : null;

      final SpaceProfitOutcomeStatus outcomeStatus;
      if (!canComputeProfit || netProfitIdr == null) {
        outcomeStatus = SpaceProfitOutcomeStatus.incomplete;
      } else if (netProfitIdr > _epsilon) {
        outcomeStatus = SpaceProfitOutcomeStatus.profit;
      } else if (netProfitIdr < -_epsilon) {
        outcomeStatus = SpaceProfitOutcomeStatus.loss;
      } else {
        outcomeStatus = SpaceProfitOutcomeStatus.breakEven;
      }

      final isProvisionalPartialCost =
          completenessEval.completeness == SpaceCostCompleteness.partial;

      final displayOutcomeLabel = _buildDisplayOutcomeLabel(
        outcomeStatus: outcomeStatus,
        costCompleteness: completenessEval.completeness,
        reliabilityStatus: reliabilityStatus,
      );

      formulas.add(
        '[${rawScenario.label}] Layak jual = ${_fmtNum(bioKg, decimals: 3)} kg × '
        '${_fmtNum(effectiveMarketablePercent)}% × '
        '(1 - ${_fmtNum(effectivePostHarvestLossPercent)}%) = '
        '${_fmtNum(netSellableKg, decimals: 3)} kg',
      );
      if (grossRevenueIdr != null) {
        formulas.add(
          '[${rawScenario.label}] Pendapatan kotor = '
          '${_fmtNum(netSellableKg, decimals: 3)} kg × '
          '${_fmtNum(normalizedPricePerKgIdr!)} Rp/kg = '
          'Rp ${_fmtNum(grossRevenueIdr)}',
        );
      }
      if (netProfitIdr != null) {
        formulas.add(
          '[${rawScenario.label}] Keuntungan = Rp ${_fmtNum(grossRevenueIdr!)} - '
          'Rp ${_fmtNum(totalCostIdr)} = Rp ${_fmtNum(netProfitIdr)}',
        );
      }

      scenarioResults.add(
        SpaceProfitScenarioResult(
          scenarioType: rawScenario.type,
          label: rawScenario.label,
          biologicalYieldKg: bioKg,
          gradedMarketableKg: gradedKg,
          netSellableKg: netSellableKg,
          normalizedPricePerKgIdr: normalizedPricePerKgIdr,
          grossRevenueIdr: grossRevenueIdr,
          baseOperationalCostIdr: opEval.baseOperationalCostIdr,
          sellableLinkedOperationalCostIdr: sellableLinkedCostIdr,
          totalOperationalCostIdr: totalOpCostIdr,
          investmentAllocationPerCycleIdr:
              invEval.summary.totalAllocationPerCycleIdr,
          totalCostIdr: totalCostIdr,
          netProfitIdr: netProfitIdr,
          profitMarginPercent: profitMarginPercent,
          revenueCostRatio: revenueCostRatio,
          breakEvenSellableKg: breakEvenSellableKg,
          breakEvenPricePerKgIdr: breakEvenPricePerKgIdr,
          outcomeStatus: outcomeStatus,
          isProvisionalBecausePartialCost: isProvisionalPartialCost,
          displayOutcomeLabel: displayOutcomeLabel,
        ),
      );
    }

    final sourceSummaries = planResult.sourceSnapshots
        .map(
          (src) => '${src.authors} (${src.year}) — ${src.title} '
              '[${src.publication}, ${src.pageOrTable}]',
        )
        .toList(growable: false);

    return SpaceEconomicsResult(
      method: method,
      yieldOrigin: yieldSourceEval.origin,
      reliabilityStatus: reliabilityStatus,
      costCompleteness: completenessEval.completeness,
      costRequirementChecks: completenessEval.checks,
      missingCoreCostKeys: completenessEval.missingKeys,
      effectiveMarketablePercent: effectiveMarketablePercent,
      isMarketablePercentAssumed: isMarketableAssumed,
      effectivePostHarvestLossPercent: effectivePostHarvestLossPercent,
      isPostHarvestLossAssumed: isPostHarvestLossAssumed,
      baseOperationalCostPerCycleIdr: opEval.baseOperationalCostIdr,
      variableCostPerSellableKgIdr: variableCostPerKgIdr,
      operationalBreakdowns: opEval.breakdowns,
      investmentSummary: invEval.summary,
      scenarios: scenarioResults,
      priceSnapshot: sellingPrice,
      specIdSnapshot: planResult.specId,
      capacityStatusSnapshot: planResult.capacityStatus,
      yieldStatusSnapshot: planResult.yieldStatus,
      sourceSummaries: sourceSummaries,
      formulas: formulas,
      assumptions: assumptions,
      warnings: warnings,
    );
  }

  /// Menghitung ekonomi untuk [record] yang sudah memiliki [SpacePlanResult]
  /// lalu mengembalikan salinan [SpacePlanRecord] berisi input & hasil ekonomi.
  SpacePlanRecord attachEconomicsToRecord(
    SpacePlanRecord record,
    SpaceEconomicsInput input,
  ) {
    final planResult = record.result;
    if (planResult == null) {
      throw const SpaceValidationException([
        'Rencana budidaya belum memiliki hasil kalkulasi kapasitas sehingga '
            'analisis biaya dan keuntungan belum dapat dijalankan.',
      ]);
    }

    final economicsResult = calculateEconomics(
      method: record.method,
      planResult: planResult,
      input: input,
    );

    return record.copyWith(
      economicsInput: input,
      economicsResult: economicsResult,
    );
  }

  /// Menghitung ulang [SpaceEconomicsResult] secara deterministik dari
  /// `record.economicsInput` yang sudah tersimpan tanpa menghapus input.
  ///
  /// Jika `record.result` atau `record.economicsInput` bernilai `null`,
  /// `economicsResult` dihapus (`null`) agar tidak menyisakan hasil lama.
  SpacePlanRecord recalculateRecordEconomics(SpacePlanRecord record) {
    final planResult = record.result;
    final input = record.economicsInput;
    if (planResult == null || input == null) {
      return record.copyWith(clearEconomicsResult: true);
    }

    final freshResult = calculateEconomics(
      method: record.method,
      planResult: planResult,
      input: input,
    );

    return record.copyWith(economicsResult: freshResult);
  }

  /// Memvalidasi alokasi dan konsistensi aset bersama khusus untuk rencana
  /// berstatus [SpacePlanLifecycleStatus.active] (`isActivePlan == true`),
  /// mengecualikan rencana `completed` dan `archived`.
  SpaceSharedAssetValidationResult validateActiveSharedAssetAllocations(
    List<SpacePlanRecord> records,
  ) {
    final activeRecords =
        records.where((record) => record.isActivePlan).toList(growable: false);
    return validateSharedAssetAllocations(activeRecords);
  }

  /// Helper murni untuk memvalidasi total persentase alokasi serta konsistensi
  /// atribut aset bersama (`sharedAssetGroupId`) lintas daftar [SpacePlanRecord]
  /// yang **berjalan paralel (siklus bersamaan)** tanpa membaca
  /// [SharedPreferences] secara langsung.
  ///
  /// Catatan penting untuk pemanggil: hanya kirim rencana yang sedang berjalan
  /// pada periode siklus yang sama, bukan seluruh riwayat siklus lama yang sudah
  /// selesai (karena satu aset wajar dipakai 100% pada siklus berbeda secara
  /// berurutan).
  ///
  /// Atribut yang diperiksa konsistensinya dalam satu grup aset bersama:
  /// - `category` (kategori aset)
  /// - `purchaseCostIdr` (harga pembelian)
  /// - `salvageValueIdr` (nilai sisa)
  /// - `depreciationBasis`, `usableCycles`, `usefulLifeYears`, `cyclesPerYear`
  ///
  /// Apabila ditemukan perbedaan nilai antar rencana dalam satu grup, hasil
  /// validasi ditandai tidak valid (`isValid == false`) tanpa pernah memilih
  /// salah satu nilai secara otomatis.
  SpaceSharedAssetValidationResult validateSharedAssetAllocations(
    List<SpacePlanRecord> records,
  ) {
    final totalsByGroup = <String, double>{};
    final entriesByGroup = <String, List<_SharedAssetEntry>>{};
    final errors = <String>[];
    final warnings = <String>[];
    final conflicts = <SpaceSharedAssetConflict>[];

    for (final record in records) {
      final investments = record.economicsInput?.investmentCosts;
      if (investments == null || investments.isEmpty) continue;

      final planLabel =
          record.title.trim().isNotEmpty ? record.title.trim() : record.id;

      for (final item in investments) {
        if (!item.purchaseCostIdr.isFinite || item.purchaseCostIdr < 0) {
          errors.add(
            'Nilai pembelian investasi "${item.name}" pada rencana "$planLabel" '
            'tidak valid (${item.purchaseCostIdr}).',
          );
        } else if (item.isExplicitZero && item.purchaseCostIdr > _epsilon) {
          errors.add(
            'Investasi "${item.name}" pada rencana "$planLabel" bertanda '
            'eksplisit Rp0 tetapi memiliki nilai pembelian > 0.',
          );
        }

        final isValidExplicitZero =
            item.isExplicitZero &&
            item.purchaseCostIdr.isFinite &&
            item.purchaseCostIdr >= 0 &&
            item.purchaseCostIdr <= _epsilon;

        final normalizedGroup = item.sharedAssetGroupId?.trim().toLowerCase();
        if (normalizedGroup == null || normalizedGroup.isEmpty) {
          if (!isValidExplicitZero &&
              item.category.isPotentiallySharedAsset &&
              item.purchaseCostIdr.isFinite &&
              item.purchaseCostIdr > _epsilon) {
            warnings.add(
              'Aset bersama "${item.name}" pada rencana "$planLabel" belum '
              'memiliki sharedAssetGroupId sehingga tidak dapat diperiksa total '
              'alokasi lintas rencananya secara otomatis.',
            );
          }
          continue;
        }

        // Tetap masukkan ke kelompok (termasuk aset eksplisit Rp0) agar konflik
        // antara aset berbayar dan aset eksplisit Rp0 pada grup sama terdeteksi.
        entriesByGroup
            .putIfAbsent(normalizedGroup, () => <_SharedAssetEntry>[])
            .add(_SharedAssetEntry(planLabel: planLabel, item: item));

        // Aset eksplisit Rp0 yang valid tidak ikut dijumlahkan ke total alokasi.
        if (isValidExplicitZero) {
          continue;
        }

        final allocation = item.assetAllocationPercent ?? 100.0;
        if (!allocation.isFinite ||
            allocation <= 0 ||
            allocation > 100.0 + _epsilon) {
          errors.add(
            'Persentase alokasi aset "${item.name}" pada rencana "$planLabel" '
            'tidak valid ($allocation%).',
          );
          continue;
        }
        totalsByGroup[normalizedGroup] =
            (totalsByGroup[normalizedGroup] ?? 0.0) + allocation;
      }
    }

    for (final entry in totalsByGroup.entries) {
      if (entry.value > 100.0 + _epsilon) {
        errors.add(
          'Total persentase alokasi untuk aset bersama "${entry.key}" lintas '
          'rencana paralel adalah ${_fmtNum(entry.value)}% (melebihi batas maksimum 100%).',
        );
      }
    }

    for (final groupEntry in entriesByGroup.entries) {
      _validateSharedGroupConsistency(
        groupId: groupEntry.key,
        entries: groupEntry.value,
        errors: errors,
        conflicts: conflicts,
      );
    }

    return SpaceSharedAssetValidationResult(
      totalAllocationPercentByGroup: Map.unmodifiable(totalsByGroup),
      errors: List.unmodifiable(errors),
      warnings: List.unmodifiable(warnings),
      conflicts: List.unmodifiable(conflicts),
    );
  }

  void _validateSharedGroupConsistency({
    required String groupId,
    required List<_SharedAssetEntry> entries,
    required List<String> errors,
    required List<SpaceSharedAssetConflict> conflicts,
  }) {
    if (entries.length < 2) return;

    final first = entries.first.item;

    void recordConflict(String attributeName, String detail) {
      final message =
          'Konflik konsistensi aset bersama "$groupId" pada atribut '
          '$attributeName: $detail. Nilai tidak dipilih secara otomatis; '
          'samakan data aset pada seluruh rencana dalam grup ini.';
      conflicts.add(
        SpaceSharedAssetConflict(
          groupId: groupId,
          attributeName: attributeName,
          message: message,
        ),
      );
      errors.add(message);
    }

    // 1. Kategori aset
    if (entries.any((e) => e.item.category != first.category)) {
      final summary = entries
          .map((e) => '${e.planLabel}: ${e.item.category.displayName}')
          .join(' vs ');
      recordConflict('category', summary);
    }

    // 2. Status aset berbayar vs eksplisit Rp0
    if (entries.any((e) => e.item.isExplicitZero != first.isExplicitZero)) {
      final summary = entries
          .map(
            (e) =>
                '${e.planLabel}: ${e.item.isExplicitZero ? 'eksplisit Rp0' : 'berbayar'}',
          )
          .join(' vs ');
      recordConflict('isExplicitZero', summary);
    }

    // 3. Harga pembelian (rentang simetris max - min > _epsilon)
    if (_hasNumericDoubleConflict(
      entries.map((e) => e.item.purchaseCostIdr).toList(),
    )) {
      final summary = entries
          .map(
            (e) =>
                '${e.planLabel}: Rp ${e.item.purchaseCostIdr.isFinite ? _fmtNum(e.item.purchaseCostIdr) : e.item.purchaseCostIdr}',
          )
          .join(' vs ');
      recordConflict('purchaseCostIdr', summary);
    }

    // 4. Nilai sisa (rentang simetris max - min > _epsilon)
    if (_hasNumericDoubleConflict(
      entries.map((e) => e.item.salvageValueIdr).toList(),
    )) {
      final summary = entries
          .map(
            (e) =>
                '${e.planLabel}: Rp ${e.item.salvageValueIdr.isFinite ? _fmtNum(e.item.salvageValueIdr) : e.item.salvageValueIdr}',
          )
          .join(' vs ');
      recordConflict('salvageValueIdr', summary);
    }

    // 5. Aturan penyusutan kondisional berdasarkan depreciationBasis
    if (entries.any((e) => e.item.depreciationBasis != first.depreciationBasis)) {
      final summary = entries
          .map((e) => '${e.planLabel}: ${e.item.depreciationBasis.displayName}')
          .join(' vs ');
      recordConflict('depreciationBasis', summary);
      return;
    }

    if (first.depreciationBasis == SpaceDepreciationBasis.byTotalCycles) {
      // Hanya bandingkan usableCycles; jangan bandingkan field umur tahun yang tidak aktif.
      if (entries.any((e) => e.item.usableCycles != first.usableCycles)) {
        final summary = entries
            .map(
              (e) =>
                  '${e.planLabel}: ${e.item.usableCycles != null ? '${e.item.usableCycles} siklus' : 'tidak diisi'}',
            )
            .join(' vs ');
        recordConflict('usableCycles', summary);
      }
    } else {
      // Mode byUsefulLifeYears: hanya bandingkan usefulLifeYears dan cyclesPerYear.
      if (_hasNullableDoubleConflict(
        entries.map((e) => e.item.usefulLifeYears).toList(),
      )) {
        final summary = entries
            .map(
              (e) =>
                  '${e.planLabel}: ${e.item.usefulLifeYears != null && e.item.usefulLifeYears!.isFinite ? '${_fmtNum(e.item.usefulLifeYears!)} tahun' : '${e.item.usefulLifeYears ?? 'tidak diisi'}'}',
            )
            .join(' vs ');
        recordConflict('usefulLifeYears', summary);
      }

      if (_hasNullableDoubleConflict(
        entries.map((e) => e.item.cyclesPerYear).toList(),
      )) {
        final summary = entries
            .map(
              (e) =>
                  '${e.planLabel}: ${e.item.cyclesPerYear != null && e.item.cyclesPerYear!.isFinite ? '${_fmtNum(e.item.cyclesPerYear!)} siklus/tahun' : '${e.item.cyclesPerYear ?? 'tidak diisi'}'}',
            )
            .join(' vs ');
        recordConflict('cyclesPerYear', summary);
      }
    }
  }

  /// Mengembalikan `true` jika rentang `(max - min) > _epsilon` atau ada angka
  /// non-finite, sehingga pemeriksaan simetris dan independen dari urutan data.
  bool _hasNumericDoubleConflict(List<double> values) {
    if (values.length < 2) return false;
    double minVal = double.infinity;
    double maxVal = double.negativeInfinity;
    for (final v in values) {
      if (!v.isFinite) return true;
      if (v < minVal) minVal = v;
      if (v > maxVal) maxVal = v;
    }
    return (maxVal - minVal) > _epsilon;
  }

  /// Membandingkan daftar `double?` secara simetris:
  /// - Semua `null` -> konsisten (`false`).
  /// - Sebagian `null`, sebagian terisi -> konflik (`true`).
  /// - Semua terisi -> cek rentang `(max - min) > _epsilon`.
  bool _hasNullableDoubleConflict(List<double?> values) {
    if (values.length < 2) return false;
    final hasNull = values.any((v) => v == null);
    final nonNullValues = values.whereType<double>().toList();
    if (nonNullValues.isEmpty) return false;
    if (hasNull) return true;
    return _hasNumericDoubleConflict(nonNullValues);
  }

  /// Mengonversi harga jual ke satuan standar `Rp/kg` (konversi satuan berat
  /// fisika murni: `1 kg = 1.000 g`, `1 ton = 1.000 kg`).
  double normalizePriceToPerKg(SpaceSellingPriceSpec priceSpec) {
    final rawPrice = priceSpec.pricePerUnitIdr;
    if (rawPrice == null || !rawPrice.isFinite || rawPrice < 0) {
      throw const SpaceValidationException([
        'Harga jual harus berupa angka valid yang tidak negatif.',
      ]);
    }
    switch (priceSpec.unit) {
      case SpacePriceUnit.perKilogram:
        return rawPrice;
      case SpacePriceUnit.perGram:
        return rawPrice * 1000.0;
      case SpacePriceUnit.perTon:
        return rawPrice / 1000.0;
    }
  }

  /// Menambah atau memperbarui satu item biaya operasional berdasarkan `id`.
  SpaceEconomicsInput upsertOperationalCost(
    SpaceEconomicsInput input,
    SpaceOperationalCostItem item,
  ) {
    final updated = [...input.operationalCosts];
    final index = updated.indexWhere((existing) => existing.id == item.id);
    if (index >= 0) {
      updated[index] = item;
    } else {
      updated.add(item);
    }
    return input.copyWith(operationalCosts: updated);
  }

  /// Menghapus satu item biaya operasional berdasarkan `id`.
  SpaceEconomicsInput removeOperationalCost(
    SpaceEconomicsInput input,
    String itemId,
  ) {
    return input.copyWith(
      operationalCosts: input.operationalCosts
          .where((item) => item.id != itemId)
          .toList(),
    );
  }

  /// Menambah atau memperbarui satu item biaya investasi berdasarkan `id`.
  SpaceEconomicsInput upsertInvestmentCost(
    SpaceEconomicsInput input,
    SpaceInvestmentCostItem item,
  ) {
    final updated = [...input.investmentCosts];
    final index = updated.indexWhere((existing) => existing.id == item.id);
    if (index >= 0) {
      updated[index] = item;
    } else {
      updated.add(item);
    }
    return input.copyWith(investmentCosts: updated);
  }

  /// Menghapus satu item biaya investasi berdasarkan `id`.
  SpaceEconomicsInput removeInvestmentCost(
    SpaceEconomicsInput input,
    String itemId,
  ) {
    return input.copyWith(
      investmentCosts: input.investmentCosts
          .where((item) => item.id != itemId)
          .toList(),
    );
  }

  void _validateInputs({
    required SpacePlanResult planResult,
    required SpaceEconomicsInput input,
    required List<String> errors,
  }) {
    // Validasi defensif angka estimasi hasil panen pada planResult (finite & >= 0).
    if (planResult.estimatedYieldMinGram != null) {
      _validateNonNegativeNumber(
        planResult.estimatedYieldMinGram!,
        label: 'Estimasi panen minimum (gram)',
        errors: errors,
      );
    }
    if (planResult.estimatedYieldRefGram != null) {
      _validateNonNegativeNumber(
        planResult.estimatedYieldRefGram!,
        label: 'Estimasi panen referensi (gram)',
        errors: errors,
      );
    }
    if (planResult.estimatedYieldMaxGram != null) {
      _validateNonNegativeNumber(
        planResult.estimatedYieldMaxGram!,
        label: 'Estimasi panen maksimum (gram)',
        errors: errors,
      );
    }
    if (planResult.studyYieldMinTonPerHa != null) {
      _validateNonNegativeNumber(
        planResult.studyYieldMinTonPerHa!,
        label: 'Snapshot hasil penelitian minimum (ton/ha)',
        errors: errors,
      );
    }
    if (planResult.studyYieldRefTonPerHa != null) {
      _validateNonNegativeNumber(
        planResult.studyYieldRefTonPerHa!,
        label: 'Snapshot hasil penelitian referensi (ton/ha)',
        errors: errors,
      );
    }
    if (planResult.studyYieldMaxTonPerHa != null) {
      _validateNonNegativeNumber(
        planResult.studyYieldMaxTonPerHa!,
        label: 'Snapshot hasil penelitian maksimum (ton/ha)',
        errors: errors,
      );
    }

    final market = input.marketableConfig;
    if (market.marketablePercent != null) {
      _validatePercentBound(
        market.marketablePercent!,
        label: 'Persentase hasil panen layak jual',
        minInclusive: 0.0,
        errors: errors,
      );
    }
    if (market.postHarvestLossPercent != null) {
      _validatePercentBound(
        market.postHarvestLossPercent!,
        label: 'Persentase susut/kehilangan pascapanen',
        minInclusive: 0.0,
        errors: errors,
      );
    }
    if (market.manualYieldPerPlantGram != null &&
        market.manualTotalYieldKg != null) {
      errors.add(
        'Pilih salah satu input panen manual: manualYieldPerPlantGram atau '
        'manualTotalYieldKg, tidak keduanya bersamaan.',
      );
    }
    if (market.manualYieldPerPlantGram != null) {
      _validateNonNegativeNumber(
        market.manualYieldPerPlantGram!,
        label: 'Simulasi panen manual per tanaman (g)',
        errors: errors,
      );
      if (planResult.estimatedPlantCapacity == null ||
          planResult.estimatedPlantCapacity! <= 0) {
        errors.add(
          'Simulasi panen manual per tanaman memerlukan kapasitas tanaman > 0.',
        );
      }
    }
    if (market.manualTotalYieldKg != null) {
      _validateNonNegativeNumber(
        market.manualTotalYieldKg!,
        label: 'Simulasi total panen manual (kg)',
        errors: errors,
      );
      // Kebijakan aman: lahan berkapasitas 0 tanaman tidak dapat menghasilkan panen > 0 kg.
      if (market.manualTotalYieldKg!.isFinite &&
          market.manualTotalYieldKg! > _epsilon &&
          (planResult.estimatedPlantCapacity == null ||
              planResult.estimatedPlantCapacity! <= 0)) {
        errors.add(
          'Simulasi total panen manual > 0 kg tidak valid ketika kapasitas '
          'tanaman tidak tersedia atau bernilai 0.',
        );
      }
    }

    if (input.sellingPrice?.pricePerUnitIdr != null) {
      _validateNonNegativeNumber(
        input.sellingPrice!.pricePerUnitIdr!,
        label: 'Harga jual',
        errors: errors,
      );
    }

    // Validasi item biaya operasional.
    final opIds = <String>{};
    for (final item in input.operationalCosts) {
      final trimmedId = item.id.trim();
      if (trimmedId.isEmpty) {
        errors.add('ID item biaya operasional "${item.name}" tidak boleh kosong.');
      } else if (!opIds.add(trimmedId)) {
        errors.add('ID item biaya operasional terduplikasi: "$trimmedId".');
      }

      _validateNonNegativeNumber(
        item.unitCostIdr,
        label: 'Harga satuan biaya "${item.name}"',
        errors: errors,
      );
      _validateNonNegativeNumber(
        item.quantityPerBasis,
        label: 'Kuantitas per basis biaya "${item.name}"',
        errors: errors,
      );
      if (item.isExplicitZero &&
          item.unitCostIdr.isFinite &&
          item.unitCostIdr > _epsilon) {
        errors.add(
          'Biaya operasional "${item.name}" bertanda eksplisit Rp0 tetapi '
          'memiliki harga satuan > 0.',
        );
      }

      switch (item.basisUnit) {
        case SpaceCostBasisUnit.perPlant:
          if (planResult.estimatedPlantCapacity == null ||
              planResult.estimatedPlantCapacity! <= 0) {
            errors.add(
              'Biaya "${item.name}" berbasis per tanaman memerlukan kapasitas '
              'tanaman > 0.',
            );
          }
          break;
        case SpaceCostBasisUnit.perContainer:
          if (planResult.containerCount == null ||
              planResult.containerCount! <= 0) {
            errors.add(
              'Biaya "${item.name}" berbasis per wadah memerlukan jumlah wadah > 0.',
            );
          }
          break;
        case SpaceCostBasisUnit.perBed:
          if (planResult.bedCount == null || planResult.bedCount! <= 0) {
            errors.add(
              'Biaya "${item.name}" berbasis per bedengan memerlukan jumlah '
              'bedengan > 0.',
            );
          }
          break;
        case SpaceCostBasisUnit.perSquareMeterEffective:
          if (planResult.effectiveAreaSqm == null ||
              planResult.effectiveAreaSqm! <= 0) {
            errors.add(
              'Biaya "${item.name}" berbasis per m² memerlukan luas efektif > 0.',
            );
          }
          break;
        case SpaceCostBasisUnit.perCycleLumpSum:
        case SpaceCostBasisUnit.perKgSellable:
          break;
      }
    }

    // Validasi item investasi & total persentase alokasi dalam satu input.
    final invIds = <String>{};
    final sharedGroupTotals = <String, double>{};
    final sharedGroupEntries = <String, List<_SharedAssetEntry>>{};
    for (final item in input.investmentCosts) {
      final trimmedId = item.id.trim();
      if (trimmedId.isEmpty) {
        errors.add('ID item investasi "${item.name}" tidak boleh kosong.');
      } else if (!invIds.add(trimmedId)) {
        errors.add('ID item investasi terduplikasi: "$trimmedId".');
      }

      _validateNonNegativeNumber(
        item.purchaseCostIdr,
        label: 'Nilai pembelian investasi "${item.name}"',
        errors: errors,
      );
      _validateNonNegativeNumber(
        item.salvageValueIdr,
        label: 'Nilai sisa investasi "${item.name}"',
        errors: errors,
      );
      if (item.isExplicitZero &&
          item.purchaseCostIdr.isFinite &&
          item.purchaseCostIdr > _epsilon) {
        errors.add(
          'Investasi "${item.name}" bertanda eksplisit Rp0 tetapi memiliki '
          'nilai pembelian > 0.',
        );
      }
      if (item.purchaseCostIdr.isFinite &&
          item.salvageValueIdr.isFinite &&
          item.salvageValueIdr > item.purchaseCostIdr + _epsilon) {
        errors.add(
          'Nilai sisa investasi "${item.name}" tidak boleh melebihi nilai '
          'pembelian aset.',
        );
      }

      final isValidExplicitZeroInvestment =
          item.isExplicitZero &&
          item.purchaseCostIdr.isFinite &&
          item.purchaseCostIdr >= 0 &&
          item.purchaseCostIdr <= _epsilon;

      if (!isValidExplicitZeroInvestment) {
        switch (item.depreciationBasis) {
          case SpaceDepreciationBasis.byTotalCycles:
            if (item.usableCycles == null || item.usableCycles! < 1) {
              errors.add(
                'Jumlah siklus pemakaian investasi "${item.name}" wajib >= 1.',
              );
            }
            break;
          case SpaceDepreciationBasis.byUsefulLifeYears:
            final years = item.usefulLifeYears;
            final cpy = item.cyclesPerYear;
            if (years == null || !years.isFinite || years <= 0) {
              errors.add(
                'Umur manfaat (tahun) investasi "${item.name}" wajib > 0.',
              );
            }
            if (cpy == null || !cpy.isFinite || cpy <= 0) {
              errors.add(
                'Jumlah siklus per tahun investasi "${item.name}" wajib > 0.',
              );
            }
            if (years != null &&
                cpy != null &&
                years.isFinite &&
                cpy.isFinite &&
                years > 0 &&
                cpy > 0 &&
                (years * cpy) + _epsilon < 1.0) {
              errors.add(
                'Total siklus efektif (umur manfaat × siklus/tahun) investasi '
                '"${item.name}" harus minimal 1 siklus.',
              );
            }
            break;
        }
      }

      double effectiveAllocation = 100.0;
      bool hasValidAllocation = true;
      if (item.assetAllocationPercent != null) {
        final alloc = item.assetAllocationPercent!;
        if (!alloc.isFinite || alloc <= 0 || alloc > 100.0 + _epsilon) {
          hasValidAllocation = false;
          errors.add(
            'Persentase alokasi aset "${item.name}" harus > 0% dan <= 100%.',
          );
        } else {
          effectiveAllocation = alloc;
        }
      }

      final normalizedGroup = item.sharedAssetGroupId?.trim().toLowerCase();
      if (normalizedGroup != null && normalizedGroup.isNotEmpty) {
        // Tetap kumpulkan seluruh item (termasuk eksplisit Rp0) untuk cek konsistensi.
        sharedGroupEntries
            .putIfAbsent(normalizedGroup, () => <_SharedAssetEntry>[])
            .add(_SharedAssetEntry(planLabel: item.name, item: item));

        // Hanya jumlahkan alokasi valid dari aset non-eksplisit-nol agar tidak
        // menimbulkan error palsu batas 100% ketika assetAllocationPercent invalid.
        if (!isValidExplicitZeroInvestment && hasValidAllocation) {
          sharedGroupTotals[normalizedGroup] =
              (sharedGroupTotals[normalizedGroup] ?? 0.0) + effectiveAllocation;
        }
      }
    }

    for (final entry in sharedGroupTotals.entries) {
      if (entry.value > 100.0 + _epsilon) {
        errors.add(
          'Total persentase alokasi aset bersama "${entry.key}" dalam rencana '
          'ini adalah ${_fmtNum(entry.value)}% (melebihi batas 100%).',
        );
      }
    }

    final intraPlanConflicts = <SpaceSharedAssetConflict>[];
    for (final groupEntry in sharedGroupEntries.entries) {
      _validateSharedGroupConsistency(
        groupId: groupEntry.key,
        entries: groupEntry.value,
        errors: errors,
        conflicts: intraPlanConflicts,
      );
    }
  }

  _InvestmentEvaluation _evaluateInvestments({
    required List<SpaceInvestmentCostItem> items,
    required List<String> formulas,
    required List<String> assumptions,
    required List<String> warnings,
  }) {
    double totalFullPurchase = 0.0;
    double totalAllocatedCapital = 0.0;
    double totalAllocationPerCycle = 0.0;
    bool hasAssumedFull = false;
    bool hasAssumedFullOnSharedAsset = false;
    final breakdowns = <SpaceCostLineBreakdown>[];

    for (final item in items) {
      if (item.isExplicitZero && item.purchaseCostIdr <= _epsilon) {
        const zeroNote = 'Aset eksplisit Rp0 (tanpa beban penyusutan per siklus).';
        formulas.add('Penyusutan [${item.name}] = $zeroNote');
        breakdowns.add(
          SpaceCostLineBreakdown(
            itemId: item.id,
            name: item.name,
            categoryKey: item.category.name,
            isInvestment: true,
            computedCostIdr: 0.0,
            fullPurchaseCostIdr: 0.0,
            allocatedInitialCapitalIdr: 0.0,
            effectiveAllocationPercent: item.assetAllocationPercent,
            isAllocationAssumedFull: false,
            isExplicitZero: true,
            formulaNote: zeroNote,
          ),
        );
        continue;
      }

      final double effectiveCycles;
      final String cyclesDesc;
      if (item.depreciationBasis == SpaceDepreciationBasis.byTotalCycles) {
        effectiveCycles = item.usableCycles!.toDouble();
        cyclesDesc = '${item.usableCycles} siklus';
      } else {
        effectiveCycles = item.usefulLifeYears! * item.cyclesPerYear!;
        cyclesDesc =
            '${_fmtNum(item.usefulLifeYears!)} thn × ${_fmtNum(item.cyclesPerYear!)} siklus/thn = ${_fmtNum(effectiveCycles)} siklus';
      }

      final isAssumedFull = item.assetAllocationPercent == null;
      final effectiveAllocPercent = item.assetAllocationPercent ?? 100.0;
      if (isAssumedFull) {
        hasAssumedFull = true;
        if (item.category.isPotentiallySharedAsset) {
          hasAssumedFullOnSharedAsset = true;
        }
        assumptions.add(
          'Persentase alokasi aset "${item.name}" tidak diisi sehingga '
          'diasumsikan 100% digunakan oleh rencana ini.',
        );
        warnings.add(
          'Alokasi aset investasi "${item.name}" masih menggunakan default '
          '100%; sesuaikan persentase jika aset digunakan bersama blok lain.',
        );
      }

      final hasGroupId = (item.sharedAssetGroupId?.trim().isNotEmpty ?? false);
      if (item.category.isPotentiallySharedAsset &&
          item.purchaseCostIdr > _epsilon &&
          !hasGroupId) {
        warnings.add(
          'Aset investasi bersama "${item.name}" belum memiliki '
          'sharedAssetGroupId sehingga pelacakan total alokasi lintas rencana '
          'tidak dapat memeriksa aset ini secara otomatis.',
        );
      }

      final depreciable = item.purchaseCostIdr - item.salvageValueIdr;
      final allocRatio = effectiveAllocPercent / 100.0;
      final allocatedInitialCapital = item.purchaseCostIdr * allocRatio;
      final allocationPerCycle = (depreciable / effectiveCycles) * allocRatio;

      totalFullPurchase += item.purchaseCostIdr;
      totalAllocatedCapital += allocatedInitialCapital;
      totalAllocationPerCycle += allocationPerCycle;

      final formulaNote =
          '((Rp ${_fmtNum(item.purchaseCostIdr)} - Rp ${_fmtNum(item.salvageValueIdr)}) '
          '/ $cyclesDesc) × ${_fmtNum(effectiveAllocPercent)}% = '
          'Rp ${_fmtNum(allocationPerCycle)}/siklus';
      formulas.add('Penyusutan [${item.name}] = $formulaNote');

      breakdowns.add(
        SpaceCostLineBreakdown(
          itemId: item.id,
          name: item.name,
          categoryKey: item.category.name,
          isInvestment: true,
          computedCostIdr: allocationPerCycle,
          fullPurchaseCostIdr: item.purchaseCostIdr,
          allocatedInitialCapitalIdr: allocatedInitialCapital,
          effectiveAllocationPercent: effectiveAllocPercent,
          isAllocationAssumedFull: isAssumedFull,
          isExplicitZero: item.isExplicitZero,
          formulaNote: formulaNote,
        ),
      );
    }

    return _InvestmentEvaluation(
      summary: SpaceInvestmentSummary(
        totalFullPurchaseCostIdr: totalFullPurchase,
        totalAllocatedInitialCapitalIdr: totalAllocatedCapital,
        totalAllocationPerCycleIdr: totalAllocationPerCycle,
        hasAssumedFullAllocation: hasAssumedFull,
        items: breakdowns,
      ),
      hasAssumedFullOnSharedAsset: hasAssumedFullOnSharedAsset,
    );
  }

  _OperationalEvaluation _evaluateOperationalCosts({
    required List<SpaceOperationalCostItem> items,
    required SpacePlanResult planResult,
    required List<String> formulas,
    required List<String> warnings,
  }) {
    double baseOperationalCost = 0.0;
    double variableCostPerSellableKg = 0.0;
    final breakdowns = <SpaceCostLineBreakdown>[];

    for (final item in items) {
      switch (item.basisUnit) {
        case SpaceCostBasisUnit.perCycleLumpSum:
          final cost = item.unitCostIdr * item.quantityPerBasis;
          baseOperationalCost += cost;
          final note =
              'Rp ${_fmtNum(item.unitCostIdr)} × ${_fmtNum(item.quantityPerBasis)} '
              '(total siklus) = Rp ${_fmtNum(cost)}/siklus';
          formulas.add('Operasional [${item.name}] = $note');
          breakdowns.add(
            SpaceCostLineBreakdown(
              itemId: item.id,
              name: item.name,
              categoryKey: item.category.name,
              isInvestment: false,
              basisUnit: item.basisUnit,
              computedCostIdr: cost,
              isExplicitZero: item.isExplicitZero,
              formulaNote: note,
            ),
          );
          break;

        case SpaceCostBasisUnit.perPlant:
          final count = planResult.estimatedPlantCapacity!;
          final cost = item.unitCostIdr * item.quantityPerBasis * count;
          baseOperationalCost += cost;
          _checkDoubleMultiplicationWarning(
            item: item,
            basisMultiplier: count.toDouble(),
            basisLabel: 'tanaman',
            warnings: warnings,
          );
          final note =
              'Rp ${_fmtNum(item.unitCostIdr)} × ${_fmtNum(item.quantityPerBasis)} '
              '× $count tanaman = Rp ${_fmtNum(cost)}/siklus';
          formulas.add('Operasional [${item.name}] = $note');
          breakdowns.add(
            SpaceCostLineBreakdown(
              itemId: item.id,
              name: item.name,
              categoryKey: item.category.name,
              isInvestment: false,
              basisUnit: item.basisUnit,
              computedCostIdr: cost,
              isExplicitZero: item.isExplicitZero,
              formulaNote: note,
            ),
          );
          break;

        case SpaceCostBasisUnit.perContainer:
          final count = planResult.containerCount!;
          final cost = item.unitCostIdr * item.quantityPerBasis * count;
          baseOperationalCost += cost;
          _checkDoubleMultiplicationWarning(
            item: item,
            basisMultiplier: count.toDouble(),
            basisLabel: 'wadah',
            warnings: warnings,
          );
          final note =
              'Rp ${_fmtNum(item.unitCostIdr)} × ${_fmtNum(item.quantityPerBasis)} '
              '× $count wadah = Rp ${_fmtNum(cost)}/siklus';
          formulas.add('Operasional [${item.name}] = $note');
          breakdowns.add(
            SpaceCostLineBreakdown(
              itemId: item.id,
              name: item.name,
              categoryKey: item.category.name,
              isInvestment: false,
              basisUnit: item.basisUnit,
              computedCostIdr: cost,
              isExplicitZero: item.isExplicitZero,
              formulaNote: note,
            ),
          );
          break;

        case SpaceCostBasisUnit.perBed:
          final count = planResult.bedCount!;
          final cost = item.unitCostIdr * item.quantityPerBasis * count;
          baseOperationalCost += cost;
          _checkDoubleMultiplicationWarning(
            item: item,
            basisMultiplier: count.toDouble(),
            basisLabel: 'bedengan',
            warnings: warnings,
          );
          final note =
              'Rp ${_fmtNum(item.unitCostIdr)} × ${_fmtNum(item.quantityPerBasis)} '
              '× $count bedengan = Rp ${_fmtNum(cost)}/siklus';
          formulas.add('Operasional [${item.name}] = $note');
          breakdowns.add(
            SpaceCostLineBreakdown(
              itemId: item.id,
              name: item.name,
              categoryKey: item.category.name,
              isInvestment: false,
              basisUnit: item.basisUnit,
              computedCostIdr: cost,
              isExplicitZero: item.isExplicitZero,
              formulaNote: note,
            ),
          );
          break;

        case SpaceCostBasisUnit.perSquareMeterEffective:
          final areaSqm = planResult.effectiveAreaSqm!;
          final cost = item.unitCostIdr * item.quantityPerBasis * areaSqm;
          baseOperationalCost += cost;
          final note =
              'Rp ${_fmtNum(item.unitCostIdr)} × ${_fmtNum(item.quantityPerBasis)} '
              '× ${_fmtNum(areaSqm, decimals: 4)} m² = Rp ${_fmtNum(cost)}/siklus';
          formulas.add('Operasional [${item.name}] = $note');
          breakdowns.add(
            SpaceCostLineBreakdown(
              itemId: item.id,
              name: item.name,
              categoryKey: item.category.name,
              isInvestment: false,
              basisUnit: item.basisUnit,
              computedCostIdr: cost,
              isExplicitZero: item.isExplicitZero,
              formulaNote: note,
            ),
          );
          break;

        case SpaceCostBasisUnit.perKgSellable:
          final ratePerKg = item.unitCostIdr * item.quantityPerBasis;
          variableCostPerSellableKg += ratePerKg;
          final note =
              'Rp ${_fmtNum(item.unitCostIdr)} × ${_fmtNum(item.quantityPerBasis)} '
              '= Rp ${_fmtNum(ratePerKg)}/kg layak jual (tarif per kg, bukan total '
              'biaya siklus; dikalikan volume layak jual pada setiap skenario)';
          formulas.add('Operasional proporsional [${item.name}] = $note');
          breakdowns.add(
            SpaceCostLineBreakdown(
              itemId: item.id,
              name: item.name,
              categoryKey: item.category.name,
              isInvestment: false,
              basisUnit: item.basisUnit,
              computedCostIdr: ratePerKg,
              isExplicitZero: item.isExplicitZero,
              formulaNote: note,
            ),
          );
          break;
      }
    }

    return _OperationalEvaluation(
      baseOperationalCostIdr: baseOperationalCost,
      variableCostPerSellableKgIdr: variableCostPerSellableKg,
      breakdowns: breakdowns,
    );
  }

  void _checkDoubleMultiplicationWarning({
    required SpaceOperationalCostItem item,
    required double basisMultiplier,
    required String basisLabel,
    required List<String> warnings,
  }) {
    if (basisMultiplier > 1 &&
        (item.quantityPerBasis - basisMultiplier).abs() < _epsilon) {
      warnings.add(
        'Periksa biaya "${item.name}": quantityPerBasis (${_fmtNum(item.quantityPerBasis)}) '
        'sama dengan jumlah $basisLabel (${_fmtNum(basisMultiplier)}). Jika '
        'Anda bermaksud memasukkan jumlah total, gunakan basis "Total per Siklus" '
        'agar tidak terhitung dua kali.',
      );
    }
  }

  void _checkPotentialDoubleCounting({
    required List<SpaceOperationalCostItem> operationalItems,
    required List<SpaceInvestmentCostItem> investmentItems,
    required List<SpaceCostLineBreakdown> opBreakdowns,
    required List<SpaceCostLineBreakdown> invBreakdowns,
    required List<String> warnings,
  }) {
    final hasActiveDisposableContainer = operationalItems.any(
      (item) =>
          item.category == SpaceOperationalCostCategory.disposableContainer &&
          _findCost(opBreakdowns, item.id) > _epsilon,
    );
    final hasActiveReusableContainer = investmentItems.any(
      (item) =>
          item.category == SpaceInvestmentCategory.reusableContainer &&
          (_findCost(invBreakdowns, item.id) > _epsilon ||
              item.purchaseCostIdr > _epsilon),
    );
    if (hasActiveDisposableContainer && hasActiveReusableContainer) {
      warnings.add(
        'Terdeteksi biaya wadah sekali pakai (operasional) dan wadah pakai '
        'ulang (investasi) secara bersamaan; pastikan keduanya tidak '
        'menghitung ganda wadah yang sama.',
      );
    }

    final hasActiveStructureRental = operationalItems.any(
      (item) =>
          item.category == SpaceOperationalCostCategory.structureRental &&
          _findCost(opBreakdowns, item.id) > _epsilon,
    );
    final hasActiveOwnedGreenhouse = investmentItems.any(
      (item) =>
          item.category == SpaceInvestmentCategory.greenhouseOrShade &&
          (_findCost(invBreakdowns, item.id) > _epsilon ||
              item.purchaseCostIdr > _epsilon),
    );
    if (hasActiveStructureRental && hasActiveOwnedGreenhouse) {
      warnings.add(
        'Terdeteksi biaya sewa struktur (operasional) dan penyusutan '
        'greenhouse/naungan milik sendiri (investasi) secara bersamaan; '
        'pastikan tidak terjadi penghitungan ganda untuk struktur yang sama.',
      );
    }

    final hasActiveOwnedRack = investmentItems.any(
      (item) =>
          item.category == SpaceInvestmentCategory.rackOrStructure &&
          (_findCost(invBreakdowns, item.id) > _epsilon ||
              item.purchaseCostIdr > _epsilon),
    );
    if (hasActiveStructureRental && hasActiveOwnedRack) {
      warnings.add(
        'Terdeteksi biaya sewa struktur (operasional) dan penyusutan '
        'rak/kerangka tanam milik sendiri (investasi) secara bersamaan; '
        'pastikan tidak terjadi penghitungan ganda untuk struktur yang sama.',
      );
    }
  }

  _CompletenessEvaluation _evaluateCostCompleteness({
    required SpaceCultivationMethod method,
    required List<SpaceOperationalCostItem> operationalItems,
    required List<SpaceInvestmentCostItem> investmentItems,
    required List<SpaceCostLineBreakdown> opBreakdowns,
    required List<SpaceCostLineBreakdown> invBreakdowns,
  }) {
    SpaceCostCategoryStatus statusForOp(SpaceOperationalCostCategory category) {
      final matched =
          operationalItems.where((item) => item.category == category).toList();
      if (matched.any((item) => _findCost(opBreakdowns, item.id) > _epsilon)) {
        return SpaceCostCategoryStatus.filled;
      }
      if (matched.any((item) => item.isExplicitZero)) {
        return SpaceCostCategoryStatus.explicitZero;
      }
      return SpaceCostCategoryStatus.missingCore;
    }

    SpaceCostCategoryStatus statusForInv(SpaceInvestmentCategory category) {
      final matched =
          investmentItems.where((item) => item.category == category).toList();
      if (matched.any(
        (item) =>
            _findCost(invBreakdowns, item.id) > _epsilon ||
            item.purchaseCostIdr > _epsilon,
      )) {
        return SpaceCostCategoryStatus.filled;
      }
      if (matched.any((item) => item.isExplicitZero)) {
        return SpaceCostCategoryStatus.explicitZero;
      }
      return SpaceCostCategoryStatus.missingCore;
    }

    SpaceCostCategoryStatus combineEither(
      SpaceCostCategoryStatus first,
      SpaceCostCategoryStatus second,
    ) {
      if (first == SpaceCostCategoryStatus.filled ||
          second == SpaceCostCategoryStatus.filled) {
        return SpaceCostCategoryStatus.filled;
      }
      if (first == SpaceCostCategoryStatus.explicitZero ||
          second == SpaceCostCategoryStatus.explicitZero) {
        return SpaceCostCategoryStatus.explicitZero;
      }
      return SpaceCostCategoryStatus.missingCore;
    }

    final checks = <SpaceCostRequirementCheck>[];

    switch (method) {
      case SpaceCultivationMethod.polybag:
        checks.addAll([
          SpaceCostRequirementCheck(
            requirementKey: 'seedOrSeedling',
            label: 'Benih / Bibit',
            status: statusForOp(SpaceOperationalCostCategory.seedOrSeedling),
          ),
          SpaceCostRequirementCheck(
            requirementKey: 'growingMedia',
            label: 'Media Tanam',
            status: statusForOp(SpaceOperationalCostCategory.growingMedia),
          ),
          SpaceCostRequirementCheck(
            requirementKey: 'fertilizer',
            label: 'Pupuk / Nutrisi',
            status: statusForOp(SpaceOperationalCostCategory.fertilizer),
          ),
          SpaceCostRequirementCheck(
            requirementKey: 'waterAndElectricity',
            label: 'Air dan Listrik',
            status:
                statusForOp(SpaceOperationalCostCategory.waterAndElectricity),
          ),
          SpaceCostRequirementCheck(
            requirementKey: 'labor',
            label: 'Tenaga Kerja',
            status: statusForOp(SpaceOperationalCostCategory.labor),
          ),
          SpaceCostRequirementCheck(
            requirementKey: 'container',
            label: 'Wadah (Sekali Pakai atau Pakai Ulang)',
            status: combineEither(
              statusForOp(SpaceOperationalCostCategory.disposableContainer),
              statusForInv(SpaceInvestmentCategory.reusableContainer),
            ),
          ),
          const SpaceCostRequirementCheck(
            requirementKey: 'rackStructure',
            label: 'Rak / Kerangka Tanam',
            status: SpaceCostCategoryStatus.notApplicable,
          ),
          const SpaceCostRequirementCheck(
            requirementKey: 'greenhouseStructure',
            label: 'Greenhouse / Naungan',
            status: SpaceCostCategoryStatus.notApplicable,
          ),
        ]);
        break;

      case SpaceCultivationMethod.bedengan:
        checks.addAll([
          SpaceCostRequirementCheck(
            requirementKey: 'seedOrSeedling',
            label: 'Benih / Bibit',
            status: statusForOp(SpaceOperationalCostCategory.seedOrSeedling),
          ),
          SpaceCostRequirementCheck(
            requirementKey: 'fertilizer',
            label: 'Pupuk / Nutrisi',
            status: statusForOp(SpaceOperationalCostCategory.fertilizer),
          ),
          SpaceCostRequirementCheck(
            requirementKey: 'pestControl',
            label: 'Pestisida / Pengendalian Hama',
            status: statusForOp(SpaceOperationalCostCategory.pestControl),
          ),
          SpaceCostRequirementCheck(
            requirementKey: 'labor',
            label: 'Tenaga Kerja',
            status: statusForOp(SpaceOperationalCostCategory.labor),
          ),
          const SpaceCostRequirementCheck(
            requirementKey: 'growingMedia',
            label: 'Media Tanam',
            status: SpaceCostCategoryStatus.notApplicable,
          ),
          const SpaceCostRequirementCheck(
            requirementKey: 'container',
            label: 'Wadah Tanam',
            status: SpaceCostCategoryStatus.notApplicable,
          ),
          const SpaceCostRequirementCheck(
            requirementKey: 'rackStructure',
            label: 'Rak / Kerangka Tanam',
            status: SpaceCostCategoryStatus.notApplicable,
          ),
          const SpaceCostRequirementCheck(
            requirementKey: 'greenhouseStructure',
            label: 'Greenhouse / Naungan',
            status: SpaceCostCategoryStatus.notApplicable,
          ),
        ]);
        break;

      case SpaceCultivationMethod.greenhouseSubstrat:
        checks.addAll([
          SpaceCostRequirementCheck(
            requirementKey: 'seedOrSeedling',
            label: 'Benih / Bibit',
            status: statusForOp(SpaceOperationalCostCategory.seedOrSeedling),
          ),
          SpaceCostRequirementCheck(
            requirementKey: 'growingMedia',
            label: 'Media Tanam / Substrat',
            status: statusForOp(SpaceOperationalCostCategory.growingMedia),
          ),
          SpaceCostRequirementCheck(
            requirementKey: 'fertilizer',
            label: 'Pupuk / Nutrisi AB Mix',
            status: statusForOp(SpaceOperationalCostCategory.fertilizer),
          ),
          SpaceCostRequirementCheck(
            requirementKey: 'waterAndElectricity',
            label: 'Air dan Listrik',
            status:
                statusForOp(SpaceOperationalCostCategory.waterAndElectricity),
          ),
          SpaceCostRequirementCheck(
            requirementKey: 'labor',
            label: 'Tenaga Kerja',
            status: statusForOp(SpaceOperationalCostCategory.labor),
          ),
          SpaceCostRequirementCheck(
            requirementKey: 'container',
            label: 'Wadah (Sekali Pakai atau Pakai Ulang)',
            status: combineEither(
              statusForOp(SpaceOperationalCostCategory.disposableContainer),
              statusForInv(SpaceInvestmentCategory.reusableContainer),
            ),
          ),
          SpaceCostRequirementCheck(
            requirementKey: 'greenhouseStructure',
            label: 'Struktur Greenhouse / Naungan (Milik Sendiri atau Sewa)',
            status: combineEither(
              statusForInv(SpaceInvestmentCategory.greenhouseOrShade),
              statusForOp(SpaceOperationalCostCategory.structureRental),
            ),
          ),
          const SpaceCostRequirementCheck(
            requirementKey: 'rackStructure',
            label: 'Rak / Kerangka Tanam',
            status: SpaceCostCategoryStatus.notApplicable,
          ),
        ]);
        break;

      case SpaceCultivationMethod.rakVertical:
        checks.addAll([
          SpaceCostRequirementCheck(
            requirementKey: 'seedOrSeedling',
            label: 'Benih / Bibit',
            status: statusForOp(SpaceOperationalCostCategory.seedOrSeedling),
          ),
          SpaceCostRequirementCheck(
            requirementKey: 'growingMedia',
            label: 'Media Tanam',
            status: statusForOp(SpaceOperationalCostCategory.growingMedia),
          ),
          SpaceCostRequirementCheck(
            requirementKey: 'fertilizer',
            label: 'Pupuk / Nutrisi',
            status: statusForOp(SpaceOperationalCostCategory.fertilizer),
          ),
          SpaceCostRequirementCheck(
            requirementKey: 'waterAndElectricity',
            label: 'Air dan Listrik',
            status:
                statusForOp(SpaceOperationalCostCategory.waterAndElectricity),
          ),
          SpaceCostRequirementCheck(
            requirementKey: 'labor',
            label: 'Tenaga Kerja',
            status: statusForOp(SpaceOperationalCostCategory.labor),
          ),
          SpaceCostRequirementCheck(
            requirementKey: 'rackStructure',
            label: 'Rak / Kerangka Tanam (Milik Sendiri atau Sewa)',
            status: combineEither(
              statusForInv(SpaceInvestmentCategory.rackOrStructure),
              statusForOp(SpaceOperationalCostCategory.structureRental),
            ),
          ),
          SpaceCostRequirementCheck(
            requirementKey: 'container',
            label: 'Wadah (Sekali Pakai atau Pakai Ulang)',
            status: combineEither(
              statusForOp(SpaceOperationalCostCategory.disposableContainer),
              statusForInv(SpaceInvestmentCategory.reusableContainer),
            ),
          ),
          const SpaceCostRequirementCheck(
            requirementKey: 'greenhouseStructure',
            label: 'Greenhouse / Naungan',
            status: SpaceCostCategoryStatus.notApplicable,
          ),
        ]);
        break;
    }

    final missingKeys = checks
        .where((c) => c.status == SpaceCostCategoryStatus.missingCore)
        .map((c) => c.requirementKey)
        .toList(growable: false);

    final bool hasAnyEffectiveCostEntry =
        opBreakdowns.any((line) => line.computedCostIdr > _epsilon) ||
        operationalItems.any((item) => item.isExplicitZero) ||
        invBreakdowns.any((line) => line.computedCostIdr > _epsilon) ||
        investmentItems.any(
          (item) => item.isExplicitZero || item.purchaseCostIdr > _epsilon,
        );

    final SpaceCostCompleteness completeness;
    if (!hasAnyEffectiveCostEntry) {
      completeness = SpaceCostCompleteness.empty;
    } else if (missingKeys.isEmpty) {
      completeness = SpaceCostCompleteness.complete;
    } else {
      completeness = SpaceCostCompleteness.partial;
    }

    return _CompletenessEvaluation(
      completeness: completeness,
      checks: List.unmodifiable(checks),
      missingKeys: missingKeys,
    );
  }

  _YieldScenarioResolution _resolveYieldScenarios({
    required SpacePlanResult planResult,
    required SpaceMarketableYieldConfig marketableConfig,
    required List<String> assumptions,
    required List<String> warnings,
  }) {
    // Jika pengguna memasukkan simulasi panen manual, selalu pisahkan dari studi.
    if (marketableConfig.hasManualYieldInput) {
      final double bioKg;
      if (marketableConfig.manualYieldPerPlantGram != null) {
        final capacity = planResult.estimatedPlantCapacity!;
        bioKg = (capacity * marketableConfig.manualYieldPerPlantGram!) / 1000.0;
        assumptions.add(
          'Simulasi panen manual pengguna: $capacity tanaman × '
          '${_fmtNum(marketableConfig.manualYieldPerPlantGram!)} g/tanaman = '
          '${_fmtNum(bioKg, decimals: 3)} kg (bukan data hasil penelitian).',
        );
      } else {
        bioKg = marketableConfig.manualTotalYieldKg!;
        assumptions.add(
          'Simulasi total panen manual pengguna: ${_fmtNum(bioKg, decimals: 3)} kg '
          '(bukan data hasil penelitian).',
        );
      }
      warnings.add(
        'Analisis keuntungan menggunakan simulasi panen input manual pengguna, '
        'bukan estimasi hasil panen berbasis penelitian katalog.',
      );
      return _YieldScenarioResolution(
        origin: SpaceYieldInputOrigin.manualUserSimulation,
        biologicalScenarios: [
          _BiologicalScenario(
            type: SpaceProfitScenarioType.manualSimulation,
            label: SpaceProfitScenarioType.manualSimulation.displayName,
            biologicalYieldKg: bioKg,
          ),
        ],
      );
    }

    // Jika tidak ada input manual, hanya boleh memakai estimasi per-tanaman (g/tan) dari planner.
    if (planResult.yieldBasis == SpaceYieldBasis.areaTonPerHa) {
      warnings.add(
        'Data panen penelitian hanya tersedia dalam satuan ton/hektare dan '
        'tidak dikonversi ke gram/tanaman. Proyeksi keuntungan berbasis studi '
        'tidak dibuat; gunakan input simulasi panen manual bila ingin membuat '
        'simulasi tersendiri.',
      );
      return const _YieldScenarioResolution(
        origin: SpaceYieldInputOrigin.unavailable,
        biologicalScenarios: [],
      );
    }

    if (planResult.yieldBasis != SpaceYieldBasis.perPlantGram) {
      warnings.add(
        'Data hasil panen per tanaman tidak tersedia pada rencana ini sehingga '
        'skenario pendapatan dan keuntungan berbasis penelitian tidak dibuat.',
      );
      return const _YieldScenarioResolution(
        origin: SpaceYieldInputOrigin.unavailable,
        biologicalScenarios: [],
      );
    }

    // Teruskan peringatan keterbatasan panen dari Yield Guard.
    if (planResult.yieldIsLowerBoundOnly == true) {
      warnings.add(
        'Dasar hasil panen hanya merupakan batas bawah observasi (bukan '
        'rentang minimum–maksimum). Hanya 1 skenario batas bawah yang ditampilkan.',
      );
      if (planResult.estimatedYieldMinGram == null) {
        return const _YieldScenarioResolution(
          origin: SpaceYieldInputOrigin.unavailable,
          biologicalScenarios: [],
        );
      }
      return _YieldScenarioResolution(
        origin: SpaceYieldInputOrigin.catalogPerPlantStudy,
        biologicalScenarios: [
          _BiologicalScenario(
            type: SpaceProfitScenarioType.lowerBoundOnly,
            label: SpaceProfitScenarioType.lowerBoundOnly.displayName,
            biologicalYieldKg: planResult.estimatedYieldMinGram! / 1000.0,
          ),
        ],
      );
    }

    if (planResult.yieldIsFullCycle == false) {
      warnings.add(
        'Dasar hasil panen merupakan PANEN PARSIAL'
        '${planResult.yieldHarvestCount != null ? ' (${planResult.yieldHarvestCount} kali panen)' : ''}, '
        'bukan satu siklus penuh; proyeksi keuntungan tidak merepresentasikan '
        'keuntungan satu siklus penuh.',
      );
    } else if (planResult.yieldIsFullCycle == null) {
      warnings.add(
        'Sumber penelitian tidak menjelaskan secara lengkap apakah hasil panen '
        'mencakup satu siklus penuh; jangan perlakukan proyeksi keuntungan '
        'sebagai estimasi satu siklus penuh.',
      );
    }

    final scenarios = <_BiologicalScenario>[];
    if (planResult.estimatedYieldMinGram != null) {
      scenarios.add(
        _BiologicalScenario(
          type: SpaceProfitScenarioType.minimum,
          label: SpaceProfitScenarioType.minimum.displayName,
          biologicalYieldKg: planResult.estimatedYieldMinGram! / 1000.0,
        ),
      );
    }
    if (planResult.estimatedYieldRefGram != null) {
      scenarios.add(
        _BiologicalScenario(
          type: SpaceProfitScenarioType.reference,
          label: SpaceProfitScenarioType.reference.displayName,
          biologicalYieldKg: planResult.estimatedYieldRefGram! / 1000.0,
        ),
      );
    }
    if (planResult.estimatedYieldMaxGram != null) {
      scenarios.add(
        _BiologicalScenario(
          type: SpaceProfitScenarioType.maximum,
          label: SpaceProfitScenarioType.maximum.displayName,
          biologicalYieldKg: planResult.estimatedYieldMaxGram! / 1000.0,
        ),
      );
    }

    if (scenarios.isEmpty) {
      return const _YieldScenarioResolution(
        origin: SpaceYieldInputOrigin.unavailable,
        biologicalScenarios: [],
      );
    }

    return _YieldScenarioResolution(
      origin: SpaceYieldInputOrigin.catalogPerPlantStudy,
      biologicalScenarios: scenarios,
    );
  }

  SpaceEconomicReliabilityStatus _computeReliabilityStatus({
    required SpacePlanResult planResult,
    required SpaceYieldInputOrigin yieldOrigin,
    required bool hasScenarios,
    required SpaceCostCompleteness costCompleteness,
    required bool hasPrice,
    required bool isMarketableAssumed,
    required bool isPostHarvestLossAssumed,
    required bool hasAssumedFullOnSharedAsset,
    required SpacePriceOrigin? priceOrigin,
  }) {
    if (!hasScenarios ||
        yieldOrigin == SpaceYieldInputOrigin.unavailable ||
        costCompleteness == SpaceCostCompleteness.empty ||
        !hasPrice) {
      return SpaceEconomicReliabilityStatus.tidakMemadai;
    }

    if (yieldOrigin == SpaceYieldInputOrigin.manualUserSimulation) {
      return SpaceEconomicReliabilityStatus.simulasiManual;
    }

    final isFullStudyBacked =
        planResult.capacityStatus == SpaceValidationStatus.tervalidasiLangsung &&
            planResult.yieldStatus == SpaceValidationStatus.tervalidasiLangsung &&
            planResult.yieldIsFullCycle == true &&
            planResult.yieldIsLowerBoundOnly != true &&
            costCompleteness == SpaceCostCompleteness.complete &&
            !isMarketableAssumed &&
            !isPostHarvestLossAssumed &&
            !hasAssumedFullOnSharedAsset &&
            priceOrigin != SpacePriceOrigin.referenceData;

    if (isFullStudyBacked) {
      return SpaceEconomicReliabilityStatus.terdukungStudiPenuh;
    }

    return SpaceEconomicReliabilityStatus.estimasiParsial;
  }

  String _buildDisplayOutcomeLabel({
    required SpaceProfitOutcomeStatus outcomeStatus,
    required SpaceCostCompleteness costCompleteness,
    required SpaceEconomicReliabilityStatus reliabilityStatus,
  }) {
    if (outcomeStatus == SpaceProfitOutcomeStatus.incomplete) {
      return 'Belum Dapat Dihitung (Data Belum Lengkap)';
    }

    if (costCompleteness == SpaceCostCompleteness.partial) {
      switch (outcomeStatus) {
        case SpaceProfitOutcomeStatus.profit:
          return 'Surplus Sementara (Biaya Belum Lengkap)';
        case SpaceProfitOutcomeStatus.breakEven:
          return 'Impas Sementara (Biaya Belum Lengkap)';
        case SpaceProfitOutcomeStatus.loss:
          return 'Defisit Sementara (Biaya Belum Lengkap)';
        case SpaceProfitOutcomeStatus.incomplete:
          return 'Belum Dapat Dihitung (Data Belum Lengkap)';
      }
    }

    if (reliabilityStatus == SpaceEconomicReliabilityStatus.simulasiManual) {
      switch (outcomeStatus) {
        case SpaceProfitOutcomeStatus.profit:
          return 'Simulasi Untung (Input Manual)';
        case SpaceProfitOutcomeStatus.breakEven:
          return 'Simulasi Impas (Input Manual)';
        case SpaceProfitOutcomeStatus.loss:
          return 'Simulasi Rugi (Input Manual)';
        case SpaceProfitOutcomeStatus.incomplete:
          return 'Belum Dapat Dihitung (Data Belum Lengkap)';
      }
    }

    if (reliabilityStatus == SpaceEconomicReliabilityStatus.estimasiParsial) {
      switch (outcomeStatus) {
        case SpaceProfitOutcomeStatus.profit:
          return 'Estimasi Untung (Data Parsial)';
        case SpaceProfitOutcomeStatus.breakEven:
          return 'Estimasi Impas (Data Parsial)';
        case SpaceProfitOutcomeStatus.loss:
          return 'Estimasi Rugi (Data Parsial)';
        case SpaceProfitOutcomeStatus.incomplete:
          return 'Belum Dapat Dihitung (Data Belum Lengkap)';
      }
    }

    switch (outcomeStatus) {
      case SpaceProfitOutcomeStatus.profit:
        return 'Estimasi Untung (Berbasis Studi)';
      case SpaceProfitOutcomeStatus.breakEven:
        return 'Estimasi Impas (Berbasis Studi)';
      case SpaceProfitOutcomeStatus.loss:
        return 'Estimasi Rugi (Berbasis Studi)';
      case SpaceProfitOutcomeStatus.incomplete:
        return 'Belum Dapat Dihitung (Data Belum Lengkap)';
    }
  }

  double _findCost(List<SpaceCostLineBreakdown> breakdowns, String itemId) {
    for (final line in breakdowns) {
      if (line.itemId == itemId) return line.computedCostIdr;
    }
    return 0.0;
  }

  void _validateNonNegativeNumber(
    double value, {
    required String label,
    required List<String> errors,
  }) {
    if (!value.isFinite) {
      errors.add('$label harus berupa angka yang valid.');
      return;
    }
    if (value < 0) {
      errors.add('$label tidak boleh bernilai negatif.');
    }
  }

  void _validatePercentBound(
    double value, {
    required String label,
    required double minInclusive,
    required List<String> errors,
  }) {
    if (!value.isFinite) {
      errors.add('$label harus berupa angka yang valid.');
      return;
    }
    if (value < minInclusive || value > 100.0 + _epsilon) {
      errors.add('$label harus berada dalam rentang ${_fmtNum(minInclusive)}–100%.');
    }
  }

  String _fmtNum(double value, {int decimals = 2}) {
    if ((value - value.roundToDouble()).abs() < _epsilon) {
      return value.round().toString();
    }
    return value.toStringAsFixed(decimals);
  }
}

class _InvestmentEvaluation {
  final SpaceInvestmentSummary summary;
  final bool hasAssumedFullOnSharedAsset;

  const _InvestmentEvaluation({
    required this.summary,
    required this.hasAssumedFullOnSharedAsset,
  });
}

class _OperationalEvaluation {
  final double baseOperationalCostIdr;
  final double variableCostPerSellableKgIdr;
  final List<SpaceCostLineBreakdown> breakdowns;

  const _OperationalEvaluation({
    required this.baseOperationalCostIdr,
    required this.variableCostPerSellableKgIdr,
    required this.breakdowns,
  });
}

class _CompletenessEvaluation {
  final SpaceCostCompleteness completeness;
  final List<SpaceCostRequirementCheck> checks;
  final List<String> missingKeys;

  const _CompletenessEvaluation({
    required this.completeness,
    required this.checks,
    required this.missingKeys,
  });
}

class _BiologicalScenario {
  final SpaceProfitScenarioType type;
  final String label;
  final double biologicalYieldKg;

  const _BiologicalScenario({
    required this.type,
    required this.label,
    required this.biologicalYieldKg,
  });
}

class _YieldScenarioResolution {
  final SpaceYieldInputOrigin origin;
  final List<_BiologicalScenario> biologicalScenarios;

  const _YieldScenarioResolution({
    required this.origin,
    required this.biologicalScenarios,
  });
}

class _SharedAssetEntry {
  final String planLabel;
  final SpaceInvestmentCostItem item;

  const _SharedAssetEntry({
    required this.planLabel,
    required this.item,
  });
}
