import 'package:flutter_test/flutter_test.dart';
import 'package:dravya_setu/core/models.dart';

void main() {
  group('Identification response mapping', () {
    test('preserves unknown results without fabricating a plant', () {
      final result = Identification.fromJson({
        'request_id': 'req-1',
        'status': 'UNKNOWN',
        'plant_id': null,
        'confidence': null,
        'images': [],
        'warnings': ['Image was unclear'],
      });

      expect(result.status, 'UNKNOWN');
      expect(result.plantId, isNull);
      expect(result.confidence, isNull);
      expect(result.warnings, ['Image was unclear']);
    });

    test('maps known plant evidence and heatmap URLs when returned', () {
      final result = Identification.fromJson({
        'request_id': 'req-2',
        'status': 'KNOWN',
        'plant_id': 'PLANT_033',
        'confidence': 0.92,
        'images': [
          {
            'sequence_number': 1,
            'image_url': 'https://example.invalid/plant.jpg',
            'heatmap_urls': ['https://example.invalid/heatmap.jpg'],
          },
        ],
        'explanation': {'heatmap_url': 'https://example.invalid/heatmap.jpg'},
      });

      expect(result.plantId, 'PLANT_033');
      expect(result.confidence, 0.92);
      expect(result.images.single.url, 'https://example.invalid/plant.jpg');
      expect(result.images.single.heatmaps.single, contains('heatmap'));
    });
  });
}
