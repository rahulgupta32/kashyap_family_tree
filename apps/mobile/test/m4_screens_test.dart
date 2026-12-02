import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'native_session_test.dart' show jsonResponse;
import 'package:kashyap_mobile/screens/claim_profile_screen.dart';
import 'package:kashyap_mobile/screens/change_request_screen.dart';
import 'package:kashyap_mobile/screens/profile_privacy_screen.dart';
import 'package:kashyap_mobile/services/genealogy_api_service.dart';

void main() {
  final apiService = GenealogyApiService(client: MockClient((_) async => jsonResponse({'person': {}, 'privacy': {}})));
  apiService.setAuthToken('test_jwt_bearer_token_12345');

  testWidgets('ClaimProfileScreen renders form fields and validates Statement of Truth', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ClaimProfileScreen(
          personId: 'p-401',
          personName: 'रामचन्द्र अधिकारी',
          apiService: apiService,
        ),
      ),
    );

    expect(find.text('रामचन्द्र अधिकारी'), findsOneWidget);
    expect(find.text('सत्यताको घोषणा (Statement of Truth)'), findsOneWidget);
    expect(find.text('Possible match'), findsOneWidget);
    expect(find.text('Back to search'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('दाबी पेश गर्नुहोस् (Submit Claim)'), 200,
      scrollable: find.descendant(
        of: find.byType(ListView),
        matching: find.byType(Scrollable),
      ).first,
    );
    expect(find.text('दाबी पेश गर्नुहोस् (Submit Claim)'), findsOneWidget);
  });

  testWidgets('ChangeRequestScreen renders change request controls', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ChangeRequestScreen(
          personId: 'p-401',
          personName: 'रामचन्द्र अधिकारी',
          apiService: apiService,
        ),
      ),
    );

    expect(find.text('लक्ष्य व्यक्ति: रामचन्द्र अधिकारी'), findsOneWidget);
    expect(find.text('विवरण संशोधन (Edit Details)'), findsOneWidget);
    expect(find.text('प्रस्ताव पेश गर्नुहोस् (Submit Proposal)'), findsOneWidget);
  });

  testWidgets('ProfilePrivacyScreen renders privacy dropdowns and inputs', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ProfilePrivacyScreen(
          apiService: apiService,
        ),
      ),
    );

    await tester.pumpAndSettle();
    expect(find.text('Personal details'), findsOneWidget);
    expect(find.text('Who can see what?'), findsOneWidget);
    expect(find.text('Save changes'), findsOneWidget);
  });

  test('GenealogyApiService handles session auth token state', () {
    final service = GenealogyApiService();
    expect(service.authToken, isNull);
    service.setAuthToken('bearer_token_abc123');
    expect(service.authToken, 'bearer_token_abc123');
  });
}


