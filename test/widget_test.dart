import 'package:flutter_test/flutter_test.dart';
import 'package:forge_app/api_service.dart';

void main() {
  test('API base URL is set', () {
    expect(ApiService.baseUrl, startsWith('https://'));
  });
}
