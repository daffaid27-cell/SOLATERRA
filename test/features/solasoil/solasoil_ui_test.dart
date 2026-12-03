import 'dart:convert';
import 'dart:typed_data';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/solasoil/models/soil_photo_analysis_result.dart';
import 'package:solaterra/features/solasoil/pages/solasoil_page.dart';
import 'package:solaterra/features/solasoil/services/soil_ai_service.dart';
import 'package:solaterra/features/solasoil/services/soil_controller.dart';

final Uint8List _sampleSoilPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
    'SolasoilPage AI Photo Detection renders cleanly on narrow 360x640 screen without manual form or commodity selector',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final mockClient = MockClient((_) async {
        return http.Response(
          jsonEncode({
            'isPhotoSufficient': true,
            'visualCategory': 'Tanah Cokelat Gembur',
            'colorDescription': 'Cokelat sedang',
            'estimatedTexture': 'Lempung gembur',
            'structureAndAggregates': 'Remah halus',
            'surfaceCondition': 'Lembap merata',
            'organicMatterIndication': 'Terlihat humus ringan',
            'foreignMaterials': 'Minimal',
            'visualObservations': ['Permukaan tanah terlihat merata'],
            'potentialStrengths': ['Struktur remah baik untuk aerasi'],
            'potentialWeaknesses': ['pH tidak dapat diketahui dari foto'],
            'recommendations': ['Lakukan uji pH lapangan sebelum pemupukan'],
            'confidenceLevel': 'sedang',
            'unmeasurableParametersNotice':
                SoilPhotoAnalysisResult.mandatoryUnmeasurableNotice,
            'limitations': [
              SoilPhotoAnalysisResult.mandatoryUnmeasurableNotice,
            ],
            'disclaimer': SoilPhotoAnalysisResult.defaultDisclaimer,
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final controller = SoilController(
        aiService: SoilAiService(
          endpointUrl: 'http://127.0.0.1:8787/soil-analyze',
          client: mockClient,
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: SolasoilPage(
            controller: controller,
            onPickPhoto: (_) async => PickedSoilPhoto(
              bytes: _sampleSoilPng,
              fileName: 'soil.png',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('SOLASOIL'), findsOneWidget);
      expect(find.text('Panduan Mengambil Foto Tanah'), findsOneWidget);
      expect(find.byKey(const Key('soil_ph_field')), findsNothing);
      expect(find.byKey(const Key('soil_moisture_field')), findsNothing);
      expect(find.byKey(const Key('soil_texture_dropdown')), findsNothing);

      final scroll = find.byKey(const Key('solasoil_scroll_view'));
      await tester.dragUntilVisible(
        find.byKey(const Key('solasoil_gallery_button')),
        scroll,
        const Offset(0, -160),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('solasoil_gallery_button')));
      await tester.pumpAndSettle();

      await tester.dragUntilVisible(
        find.byKey(const Key('solasoil_analyze_button')),
        scroll,
        const Offset(0, -160),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('solasoil_analyze_button')));
      await tester.pumpAndSettle();

      await tester.dragUntilVisible(
        find.byKey(const Key('solasoil_result_card')),
        scroll,
        const Offset(0, -180),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('solasoil_result_card')), findsOneWidget);
      expect(find.text('Tanah Cokelat Gembur'), findsWidgets);
      expect(tester.takeException(), isNull);

      controller.dispose();
    },
  );
}
