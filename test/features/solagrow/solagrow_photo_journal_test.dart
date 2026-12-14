import 'dart:convert';
import 'dart:typed_data';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/solagrow/models/solagrow_models.dart';
import 'package:solaterra/features/solagrow/services/grow_ai_config.dart';
import 'package:solaterra/features/solagrow/services/grow_ai_service.dart';
import 'package:solaterra/features/solagrow/widgets/solagrow_photo_journal_section.dart';
import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('1. GrowAiConfig menyelesaikan endpoint /grow-analyze dengan benar', () {
    expect(
      GrowAiConfig.resolveEndpointUrl(
        explicitEndpoint: '',
        sharedBaseUrl: 'https://solacare-worker.example.workers.dev/',
      ),
      'https://solacare-worker.example.workers.dev/grow-analyze',
    );
    expect(
      GrowAiConfig.resolveEndpointUrl(
        explicitEndpoint: '',
        solacareEndpoint: 'https://worker.example.dev/analyze',
      ),
      'https://worker.example.dev/grow-analyze',
    );
  });

  test('2. SolagrowPlantRecord menyimpan & memulihkan photoJournal dengan kompatibilitas mundur', () {
    final now = DateTime(2026, 12, 9, 10, 30);
    final plant = SolagrowPlantRecord(
      id: 'grow_1',
      name: 'Cabai Rawit Teras',
      cropId: SpaceCropId.cabaiRawit,
      plantingDate: now.subtract(const Duration(days: 15)),
      height: 22.0,
      note: 'Segar',
      history: const [],
      photoJournal: [
        SolagrowPhotoJournalEntry(
          id: 'j1',
          recordedAt: now,
          cloudPhotoPath: 'uid_1/solagrow_journal/j1.jpg',
          aiAnalysis: const SolagrowAiJournalAnalysis(
            isPhotoSufficient: true,
            visualCondition: 'Daun hijau segar',
            growthObservation: 'Tajuk tampak rimbun',
            plantPartsObservation: 'Daun dan batang kokoh',
            stressOrIssueIndication: 'Tidak ada gejala stres berat',
            comparisonWithPrevious: 'Dokumentasi awal',
            careRecommendations: ['Siram pagi hari'],
            growthStatus: 'baik',
            confidenceLevel: 'tinggi',
            limitations: ['Tidak mengukur tinggi cm'],
            disclaimer: 'Indikatif visual',
          ),
        ),
      ],
    );

    final decoded = SolagrowPlantRecord.fromJson(
      jsonDecode(jsonEncode(plant.toJson())) as Map<String, dynamic>,
    );
    expect(decoded.photoJournal.length, 1);
    expect(decoded.photoJournal.first.cloudPhotoPath, 'uid_1/solagrow_journal/j1.jpg');
    expect(decoded.photoJournal.first.aiAnalysis?.visualCondition, 'Daun hijau segar');
  });

  testWidgets('3. Smart Photo Journal mengambil foto, memanggil AI, menyimpan otomatis & tampil di Timeline/Galeri', (tester) async {
    final mockClient = MockClient((request) async {
      expect(request.url.toString(), 'https://mock.worker.dev/grow-analyze');
      return http.Response(
        jsonEncode({
          'isPhotoSufficient': true,
          'visualCondition': 'Daun hijau cerah dan batang tegak.',
          'growthObservation': 'Tampak pertambahan tajuk dari foto.',
          'plantPartsObservation': 'Daun muda muncul di pucuk.',
          'stressOrIssueIndication': 'Tidak ada bercak atau layu.',
          'comparisonWithPrevious': 'Dokumentasi awal tanaman.',
          'careRecommendations': ['Lanjutkan penyiraman pagi hari.'],
          'growthStatus': 'baik',
          'confidenceLevel': 'tinggi',
          'limitations': ['Estimasi visual tanpa alat ukur.'],
          'disclaimer': 'Indikatif visual.',
        }),
        200,
      );
    });

    final plant = SolagrowPlantRecord(
      id: 'grow_test_1',
      name: 'Cabai Rawit Blok 1',
      cropId: SpaceCropId.cabaiRawit,
      plantingDate: DateTime.now().subtract(const Duration(days: 10)),
      height: 15.0,
      note: '',
      history: const [],
    );

    SolagrowPhotoJournalEntry? savedEntry;
    final fakeBytes = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3, 4]);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: SolagrowPhotoJournalSection(
              plants: [plant],
              aiService: GrowAiService(
                client: mockClient,
                endpointOverride: 'https://mock.worker.dev/grow-analyze',
              ),
              imagePickerOverride: (_) async => XFile.fromData(
                fakeBytes,
                name: 'daily.jpg',
              ),
              onEntrySaved: (_, entry) async {
                savedEntry = entry;
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('solagrow_journal_camera_btn')));
    await tester.pumpAndSettle();

    expect(savedEntry, isNotNull);
    expect(savedEntry!.aiAnalysis?.visualCondition, 'Daun hijau cerah dan batang tegak.');
    expect(find.textContaining('Daun hijau cerah dan batang tegak.'), findsWidgets);
  });
}
