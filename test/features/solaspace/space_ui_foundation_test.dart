// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';
import 'package:solaterra/features/solaspace/models/space_economics_models.dart';
import 'package:solaterra/features/solaspace/models/space_plan_record.dart';
import 'package:solaterra/features/solaspace/services/space_economics_service.dart';
import 'package:solaterra/features/solaspace/services/space_planner_service.dart';
import 'package:solaterra/features/solaspace/widgets/space_layout_canvas.dart';
import 'package:solaterra/features/solaspace/widgets/space_ui_formatters.dart';
import 'package:solaterra/features/solaspace/widgets/space_validation_badges.dart';

Widget _wrapForWidgetTest(Widget child) {
  return MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: child,
      ),
    ),
  );
}

void main() {
  group('1. SpaceUiFormatters — Rupiah, angka, berat, luas, persentase & null',
      () {
    test('memformat Rupiah Indonesia untuk positif, nol, negatif, dan desimal',
        () {
      expect(SpaceUiFormatters.formatRupiah(0), 'Rp0');
      expect(SpaceUiFormatters.formatRupiah(-0.0), 'Rp0');
      expect(SpaceUiFormatters.formatRupiah(-0.001), 'Rp0');
      expect(SpaceUiFormatters.formatRupiah(500), 'Rp500');
      expect(SpaceUiFormatters.formatRupiah(1500000), 'Rp1.500.000');
      expect(SpaceUiFormatters.formatRupiah(-250000), '-Rp250.000');
      expect(
        SpaceUiFormatters.formatRupiah(1500.75, decimals: 2),
        'Rp1.500,75',
      );
      expect(
        SpaceUiFormatters.formatRupiah(1500.5, decimals: 2),
        'Rp1.500,50',
      );
      expect(
        SpaceUiFormatters.formatRupiah(
          1500.5,
          decimals: 2,
          trimTrailingZeros: true,
        ),
        'Rp1.500,5',
      );
      expect(
        SpaceUiFormatters.formatRupiah(125000, includeSymbol: false),
        '125.000',
      );
    });

    test('memformat angka bulat, desimal, berat, luas, dan persentase', () {
      expect(SpaceUiFormatters.formatInteger(0), '0');
      expect(SpaceUiFormatters.formatInteger(-0.0), '0');
      expect(SpaceUiFormatters.formatInteger(1250000), '1.250.000');
      expect(SpaceUiFormatters.formatInteger(-4500), '-4.500');

      expect(SpaceUiFormatters.formatDecimal(1234.567, decimals: 2), '1.234,57');
      expect(
        SpaceUiFormatters.formatDecimal(
          1234.5,
          decimals: 2,
          trimTrailingZeros: true,
        ),
        '1.234,5',
      );
      expect(
        SpaceUiFormatters.formatDecimal(
          1234.5,
          decimals: 2,
          trimTrailingZeros: false,
        ),
        '1.234,50',
      );
      expect(SpaceUiFormatters.formatDecimal(999.999, decimals: 2), '1.000');
      expect(SpaceUiFormatters.formatDecimal(-0.001, decimals: 2), '0');
      expect(SpaceUiFormatters.formatDecimal(-12.34, decimals: 2), '-12,34');

      expect(SpaceUiFormatters.formatGrams(608.0), '608 g');
      expect(SpaceUiFormatters.formatGrams(450.8), '450,8 g');
      expect(SpaceUiFormatters.formatGrams(1250.5), '1.250,5 g');

      expect(SpaceUiFormatters.formatKilograms(0), '0 kg');
      expect(SpaceUiFormatters.formatKilograms(24.32), '24,32 kg');
      expect(SpaceUiFormatters.formatKilograms(1250.5), '1.250,5 kg');

      expect(SpaceUiFormatters.formatWeightFromGrams(608), '608 g');
      expect(SpaceUiFormatters.formatWeightFromGrams(1000), '1 kg');
      expect(SpaceUiFormatters.formatWeightFromGrams(24320), '24,32 kg');
      expect(
        SpaceUiFormatters.formatWeightFromGrams(24320, autoConvertToKg: false),
        '24.320 g',
      );

      expect(SpaceUiFormatters.formatAreaSqm(0), '0 m²');
      expect(SpaceUiFormatters.formatAreaSqm(11.2), '11,2 m²');
      expect(SpaceUiFormatters.formatAreaSqm(1250.75), '1.250,75 m²');

      expect(SpaceUiFormatters.formatPercent(0), '0%');
      expect(SpaceUiFormatters.formatPercent(90), '90%');
      expect(SpaceUiFormatters.formatPercent(12.35, decimals: 2), '12,35%');
      expect(SpaceUiFormatters.formatPercent(-5.5), '-5,5%');
    });

    test('menangani null, NaN, dan Infinity secara aman dengan placeholder',
        () {
      for (final invalid in <num?>[
        null,
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ]) {
        expect(SpaceUiFormatters.formatInteger(invalid), '—');
        expect(SpaceUiFormatters.formatDecimal(invalid), '—');
        expect(SpaceUiFormatters.formatRupiah(invalid), '—');
        expect(SpaceUiFormatters.formatGrams(invalid), '—');
        expect(SpaceUiFormatters.formatKilograms(invalid), '—');
        expect(SpaceUiFormatters.formatWeightFromGrams(invalid), '—');
        expect(SpaceUiFormatters.formatAreaSqm(invalid), '—');
        expect(SpaceUiFormatters.formatPercent(invalid), '—');
      }

      expect(
        SpaceUiFormatters.formatRupiah(null, placeholder: 'Belum diisi'),
        'Belum diisi',
      );
      expect(
        SpaceUiFormatters.formatKilograms(null, placeholder: 'N/A'),
        'N/A',
      );
    });

    test('formatter hanya presentasi dan tidak mengubah nilai asli model domain',
        () {
      const planner = SpacePlannerService();
      const economics = SpaceEconomicsService();

      final planResult = planner.calculatePlan(
        const SpacePlanRequest(
          title: 'Uji Integritas Formatter',
          cropId: SpaceCropId.kentangKonsumsi,
          method: SpaceCultivationMethod.bedengan,
          dimensions: SpaceDimensions(lengthCm: 400, widthCm: 280),
          specId: 'kentang_konsumsi_bedengan_atlantik_hamdani_2016',
          furrowWidthCm: 40,
        ),
      );
      final econResult = economics.calculateEconomics(
        method: SpaceCultivationMethod.bedengan,
        planResult: planResult,
        input: const SpaceEconomicsInput(
          operationalCosts: [
            SpaceOperationalCostItem(
              id: 'seed',
              name: 'Benih',
              category: SpaceOperationalCostCategory.seedOrSeedling,
              basisUnit: SpaceCostBasisUnit.perPlant,
              unitCostIdr: 1234.56,
              quantityPerBasis: 1,
            ),
            SpaceOperationalCostItem(
              id: 'fert',
              name: 'Pupuk',
              category: SpaceOperationalCostCategory.fertilizer,
              basisUnit: SpaceCostBasisUnit.perCycleLumpSum,
              unitCostIdr: 40000.33,
              quantityPerBasis: 1,
            ),
            SpaceOperationalCostItem(
              id: 'pest',
              name: 'Pestisida',
              category: SpaceOperationalCostCategory.pestControl,
              basisUnit: SpaceCostBasisUnit.perCycleLumpSum,
              unitCostIdr: 15000.11,
              quantityPerBasis: 1,
            ),
            SpaceOperationalCostItem(
              id: 'labor',
              name: 'Tenaga Kerja',
              category: SpaceOperationalCostCategory.labor,
              basisUnit: SpaceCostBasisUnit.perCycleLumpSum,
              unitCostIdr: 75000.77,
              quantityPerBasis: 1,
            ),
          ],
          marketableConfig: SpaceMarketableYieldConfig(
            marketablePercent: 87.5,
            postHarvestLossPercent: 4.25,
          ),
          sellingPrice: SpaceSellingPriceSpec(pricePerUnitIdr: 16333.33),
        ),
      );

      final refScenario = econResult.scenarios.firstWhere(
        (s) => s.scenarioType == SpaceProfitScenarioType.reference,
      );

      final rawArea = planResult.effectiveAreaSqm!;
      final rawYieldGram = planResult.estimatedYieldRefGram!;
      final rawNetSellableKg = refScenario.netSellableKg;
      final rawNetProfit = refScenario.netProfitIdr!;
      final rawMargin = refScenario.profitMarginPercent!;

      // Format seluruh nilai ke teks presentasi
      expect(SpaceUiFormatters.formatAreaSqm(rawArea), isNotEmpty);
      expect(SpaceUiFormatters.formatWeightFromGrams(rawYieldGram), isNotEmpty);
      expect(SpaceUiFormatters.formatKilograms(rawNetSellableKg), isNotEmpty);
      expect(SpaceUiFormatters.formatRupiah(rawNetProfit), startsWith('Rp'));
      expect(SpaceUiFormatters.formatPercent(rawMargin), endsWith('%'));

      // Nilai asli presisi penuh pada model tidak berubah sama sekali
      expect(planResult.effectiveAreaSqm, equals(rawArea));
      expect(planResult.estimatedYieldRefGram, equals(rawYieldGram));
      expect(refScenario.netSellableKg, equals(rawNetSellableKg));
      expect(refScenario.netProfitIdr, equals(rawNetProfit));
      expect(refScenario.profitMarginPercent, equals(rawMargin));
      // Pastikan nilai profit asli masih memiliki pecahan (tidak dibulatkan permanen)
      expect((refScenario.netProfitIdr! - refScenario.netProfitIdr!.round()).abs(),
          greaterThan(1e-6));
    });
  });

  group('2. SpaceValidationBadges — label enum sebenarnya & palet SOLATERRA',
      () {
    test('SpaceBadgePalette memetakan warna sesuai kategori tema SOLATERRA', () {
      // Validasi agronomi
      expect(
        SpaceBadgePalette.forValidationStatus(
          SpaceValidationStatus.tervalidasiLangsung,
        ).borderColor,
        SpaceColors.leafGreen,
      );
      expect(
        SpaceBadgePalette.forValidationStatus(
          SpaceValidationStatus.tervalidasiParsial,
        ).borderColor,
        SpaceColors.potatoGold,
      );
      expect(
        SpaceBadgePalette.forValidationStatus(
          SpaceValidationStatus.belumTervalidasi,
        ).foregroundColor,
        SpaceColors.eggplantPurple,
      );
      expect(
        SpaceBadgePalette.forValidationStatus(
          SpaceValidationStatus.tidakDirekomendasikan,
        ).foregroundColor,
        SpaceColors.tomatoRed,
      );

      // Keandalan ekonomi
      expect(
        SpaceBadgePalette.forEconomicReliability(
          SpaceEconomicReliabilityStatus.terdukungStudiPenuh,
        ).foregroundColor,
        SpaceColors.forestGreen,
      );
      expect(
        SpaceBadgePalette.forEconomicReliability(
          SpaceEconomicReliabilityStatus.estimasiParsial,
        ).borderColor,
        SpaceColors.potatoGold,
      );
      expect(
        SpaceBadgePalette.forEconomicReliability(
          SpaceEconomicReliabilityStatus.simulasiManual,
        ).foregroundColor,
        SpaceColors.eggplantPurple,
      );
      expect(
        SpaceBadgePalette.forEconomicReliability(
          SpaceEconomicReliabilityStatus.tidakMemadai,
        ).foregroundColor,
        SpaceColors.tomatoRed,
      );

      // Kelengkapan biaya
      expect(
        SpaceBadgePalette.forCostCompleteness(SpaceCostCompleteness.complete)
            .borderColor,
        SpaceColors.leafGreen,
      );
      expect(
        SpaceBadgePalette.forCostCompleteness(SpaceCostCompleteness.partial)
            .borderColor,
        SpaceColors.potatoGold,
      );
      expect(
        SpaceBadgePalette.forCostCompleteness(SpaceCostCompleteness.empty)
            .foregroundColor,
        SpaceColors.tomatoRed,
      );

      // Hasil ekonomi
      expect(
        SpaceBadgePalette.forProfitOutcome(SpaceProfitOutcomeStatus.profit)
            .borderColor,
        SpaceColors.leafGreen,
      );
      expect(
        SpaceBadgePalette.forProfitOutcome(SpaceProfitOutcomeStatus.breakEven)
            .borderColor,
        SpaceColors.potatoGold,
      );
      expect(
        SpaceBadgePalette.forProfitOutcome(SpaceProfitOutcomeStatus.loss)
            .foregroundColor,
        SpaceColors.tomatoRed,
      );
      expect(
        SpaceBadgePalette.forProfitOutcome(SpaceProfitOutcomeStatus.incomplete)
            .foregroundColor,
        SpaceColors.eggplantPurple,
      );
    });

    testWidgets(
        'badge validasi agronomi, kapasitas, dan hasil panen menampilkan label enum sebenarnya dan ikon',
        (tester) async {
      await tester.pumpWidget(
        _wrapForWidgetTest(
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SpaceValidationStatusBadge(
                status: SpaceValidationStatus.tervalidasiLangsung,
              ),
              SpaceValidationStatusBadge.capacity(
                status: SpaceValidationStatus.tervalidasiParsial,
              ),
              SpaceValidationStatusBadge.yieldEstimate(
                status: SpaceValidationStatus.belumTervalidasi,
              ),
              SpaceValidationStatusBadge(
                status: SpaceValidationStatus.tidakDirekomendasikan,
              ),
            ],
          ),
        ),
      );

      expect(
        find.text(SpaceValidationStatus.tervalidasiLangsung.label),
        findsOneWidget,
      );
      expect(
        find.text('Kapasitas: ${SpaceValidationStatus.tervalidasiParsial.label}'),
        findsOneWidget,
      );
      expect(
        find.text(
          'Hasil Panen: ${SpaceValidationStatus.belumTervalidasi.label}',
        ),
        findsOneWidget,
      );
      expect(
        find.text(SpaceValidationStatus.tidakDirekomendasikan.label),
        findsOneWidget,
      );
      // Setiap badge wajib merender ikon + teks agar warna bukan satu-satunya pembeda
      expect(find.byType(Icon), findsNWidgets(4));
    });

    testWidgets(
        'badge keandalan ekonomi, kelengkapan biaya, hasil ekonomi, dan kategori biaya sesuai enum',
        (tester) async {
      await tester.pumpWidget(
        _wrapForWidgetTest(
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SpaceEconomicReliabilityBadge(
                status: SpaceEconomicReliabilityStatus.terdukungStudiPenuh,
              ),
              SpaceEconomicReliabilityBadge(
                status: SpaceEconomicReliabilityStatus.simulasiManual,
              ),
              SpaceCostCompletenessBadge(
                completeness: SpaceCostCompleteness.partial,
              ),
              SpaceProfitOutcomeBadge(
                status: SpaceProfitOutcomeStatus.profit,
              ),
              SpaceProfitOutcomeBadge(
                status: SpaceProfitOutcomeStatus.profit,
                displayLabel: 'SURPLUS SEMENTARA (BIAYA PARSIAL)',
              ),
              SpaceCostCategoryStatusBadge(
                status: SpaceCostCategoryStatus.explicitZero,
              ),
            ],
          ),
        ),
      );

      expect(
        find.text(SpaceEconomicReliabilityStatus.terdukungStudiPenuh.label),
        findsOneWidget,
      );
      expect(
        find.text(SpaceEconomicReliabilityStatus.simulasiManual.label),
        findsOneWidget,
      );
      expect(
        find.text(SpaceCostCompleteness.partial.label),
        findsOneWidget,
      );
      expect(
        find.text(SpaceProfitOutcomeStatus.profit.label),
        findsOneWidget,
      );
      expect(
        find.text('SURPLUS SEMENTARA (BIAYA PARSIAL)'),
        findsOneWidget,
      );
      expect(
        find.text(SpaceCostCategoryStatus.explicitZero.displayName),
        findsOneWidget,
      );
      expect(find.byType(Icon), findsNWidgets(6));
    });
  });

  group('3. SpaceWarningBanner — menampilkan pesan domain secara verbatim', () {
    testWidgets('menampilkan ketujuh varian banner sesuai pesan domain',
        (tester) async {
      await tester.pumpWidget(
        _wrapForWidgetTest(
          Column(
            children: [
              SpaceWarningBanner.agronomic(
                messages: const ['Jarak parit diinput manual oleh pengguna.'],
              ),
              SpaceWarningBanner.yieldAssumptions(
                messages: const ['Data panen hanya mencatat 3 kali petik.'],
              ),
              SpaceWarningBanner.marketableAssumptions(
                messages: const ['Hasil layak jual diasumsikan sementara 100%.'],
              ),
              SpaceWarningBanner.postHarvestLossAssumptions(
                messages: const ['Susut pascapanen diasumsikan sementara 0%.'],
              ),
              SpaceWarningBanner.assetAllocationAssumptions(
                messages: const ['Alokasi greenhouse diasumsikan 100%.'],
              ),
              SpaceWarningBanner.incompleteCost(
                messages: const ['Kategori biaya inti Tenaga Kerja belum diisi.'],
              ),
              SpaceWarningBanner.sharedAssetConflict(
                messages: const [
                  'Total alokasi aset bersama "gh-utara" adalah 120% (melebihi 100%).',
                  'Konflik harga pembelian aset pada grup "gh-utara".',
                ],
              ),
            ],
          ),
        ),
      );

      expect(find.text('Peringatan Agronomi'), findsOneWidget);
      expect(
        find.text('Jarak parit diinput manual oleh pengguna.'),
        findsOneWidget,
      );
      expect(find.text('Asumsi & Batasan Hasil Panen'), findsOneWidget);
      expect(
        find.text('Data panen hanya mencatat 3 kali petik.'),
        findsOneWidget,
      );
      expect(find.text('Asumsi Hasil Layak Jual'), findsOneWidget);
      expect(
        find.text('Hasil layak jual diasumsikan sementara 100%.'),
        findsOneWidget,
      );
      expect(find.text('Asumsi Susut Pascapanen'), findsOneWidget);
      expect(
        find.text('Susut pascapanen diasumsikan sementara 0%.'),
        findsOneWidget,
      );
      expect(find.text('Asumsi Alokasi Aset Investasi'), findsOneWidget);
      expect(
        find.text('Alokasi greenhouse diasumsikan 100%.'),
        findsOneWidget,
      );
      expect(find.text('Kelengkapan Biaya Produksi'), findsOneWidget);
      expect(
        find.text('Kategori biaya inti Tenaga Kerja belum diisi.'),
        findsOneWidget,
      );
      expect(find.text('Konflik Alokasi Aset Bersama'), findsOneWidget);
      expect(
        find.text(
          'Total alokasi aset bersama "gh-utara" adalah 120% (melebihi 100%).',
        ),
        findsOneWidget,
      );
      expect(
        find.text('Konflik harga pembelian aset pada grup "gh-utara".'),
        findsOneWidget,
      );
    });

    testWidgets(
        'banner dengan daftar pesan kosong atau hanya spasi tidak merender kotak',
        (tester) async {
      await tester.pumpWidget(
        _wrapForWidgetTest(
          Column(
            children: [
              SpaceWarningBanner.agronomic(messages: const []),
              SpaceWarningBanner.sharedAssetConflict(
                messages: const ['   ', ''],
              ),
              const SpaceSharedAssetNoticeBanner(
                validation: SpaceSharedAssetValidationResult(),
              ),
            ],
          ),
        ),
      );

      expect(find.text('Peringatan Agronomi'), findsNothing);
      expect(find.text('Konflik Alokasi Aset Bersama'), findsNothing);
      expect(find.byType(Icon), findsNothing);
    });

    testWidgets(
        'SpaceSharedAssetNoticeBanner meneruskan errors dan warnings dari domain apa adanya',
        (tester) async {
      const validation = SpaceSharedAssetValidationResult(
        totalAllocationPercentByGroup: {'gh-1': 110.0},
        errors: ['Total alokasi grup gh-1 melebihi 100%.'],
        warnings: ['Aset Pompa belum memiliki sharedAssetGroupId.'],
      );

      await tester.pumpWidget(
        _wrapForWidgetTest(
          const SpaceSharedAssetNoticeBanner(validation: validation),
        ),
      );

      expect(find.text('Konflik Alokasi Aset Bersama'), findsOneWidget);
      expect(
        find.text('Total alokasi grup gh-1 melebihi 100%.'),
        findsOneWidget,
      );
      expect(find.text('Peringatan Aset Bersama'), findsOneWidget);
      expect(
        find.text('Aset Pompa belum memiliki sharedAssetGroupId.'),
        findsOneWidget,
      );
    });
  });
}
