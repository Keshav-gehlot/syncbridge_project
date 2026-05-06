import 'package:flutter_test/flutter_test.dart';

// --- Simple detection logic extracted for pure-dart unit testing ---
// These mirror the detection logic inside VivoCompat and OneplusCompat
// so they can be tested without platform channels.

bool _isVivoFromManufacturer(String manufacturer) {
  final m = manufacturer.toLowerCase();
  return m.contains('vivo') || m.contains('iqoo');
}

bool _isOnePlusFromManufacturer(String manufacturer) {
  return manufacturer.toLowerCase() == 'oneplus';
}

void main() {
  group('OEM Device Detection', () {
    group('VivoCompat Detection', () {
      test('identifies lowercase "vivo" manufacturer', () {
        expect(_isVivoFromManufacturer('vivo'), isTrue);
      });

      test('identifies mixed-case "Vivo" manufacturer', () {
        expect(_isVivoFromManufacturer('Vivo'), isTrue);
      });

      test('identifies "iqoo" manufacturer (iQOO sub-brand)', () {
        expect(_isVivoFromManufacturer('iqoo'), isTrue);
      });

      test('identifies mixed-case "iQOO" manufacturer', () {
        expect(_isVivoFromManufacturer('iQOO'), isTrue);
      });

      test('does NOT identify Samsung as Vivo', () {
        expect(_isVivoFromManufacturer('samsung'), isFalse);
      });

      test('does NOT identify OnePlus as Vivo', () {
        expect(_isVivoFromManufacturer('oneplus'), isFalse);
      });

      test('does NOT identify Google Pixel as Vivo', () {
        expect(_isVivoFromManufacturer('Google'), isFalse);
      });
    });

    group('OneplusCompat Detection', () {
      test('identifies lowercase "oneplus" manufacturer', () {
        expect(_isOnePlusFromManufacturer('oneplus'), isTrue);
      });

      test('identifies mixed-case "OnePlus" manufacturer', () {
        expect(_isOnePlusFromManufacturer('OnePlus'), isTrue);
      });

      test('does NOT identify Samsung as OnePlus', () {
        expect(_isOnePlusFromManufacturer('samsung'), isFalse);
      });

      test('does NOT identify Vivo as OnePlus', () {
        expect(_isOnePlusFromManufacturer('vivo'), isFalse);
      });

      test('does NOT identify Xiaomi as OnePlus', () {
        expect(_isOnePlusFromManufacturer('xiaomi'), isFalse);
      });

      test('does NOT identify OnePlus variants with extra suffixes', () {
        // Make sure we match exactly "oneplus" only
        expect(_isOnePlusFromManufacturer('oneplustech'), isFalse);
      });
    });

    group('Mutual Exclusivity', () {
      const manufacturers = ['samsung', 'google', 'xiaomi', 'oppo', 'realme', 'huawei'];
      
      for (final m in manufacturers) {
        test('$m is not identified as Vivo or OnePlus', () {
          expect(_isVivoFromManufacturer(m), isFalse);
          expect(_isOnePlusFromManufacturer(m), isFalse);
        });
      }

      test('Vivo device is not identified as OnePlus', () {
        const m = 'vivo';
        expect(_isVivoFromManufacturer(m), isTrue);
        expect(_isOnePlusFromManufacturer(m), isFalse);
      });

      test('OnePlus device is not identified as Vivo', () {
        const m = 'oneplus';
        expect(_isVivoFromManufacturer(m), isFalse);
        expect(_isOnePlusFromManufacturer(m), isTrue);
      });
    });
  });
}
