import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:kashyap_mobile/main.dart';
import 'package:kashyap_mobile/screens/personal_profile_onboarding.dart';
import 'package:kashyap_mobile/services/genealogy_api_service.dart';
import 'native_session_test.dart' show jsonResponse;

const incomplete = <String, dynamic>{
  'id': 'fictional-member',
  'onboarding': {'required': true, 'completed': false, 'familyStatus': 'UNLINKED'},
};

void main() {
  Future<void> render(WidgetTester tester, GenealogyApiService api) async {
    await tester.pumpWidget(MaterialApp(home: PersonalProfileGate(api: api,
      onSignOut: () async {}, content: (findFamily, _) => Scaffold(body: Text(findFamily
        ? 'Find my family destination' : 'Home destination')))));
    await tester.pumpAndSettle();
  }
  Future<void> fill(WidgetTester tester) async {
    await tester.enterText(find.byKey(const Key('onboarding-name')), 'Fictional Member');
    await tester.enterText(find.byKey(const Key('onboarding-birth')), '2000-02-29');
    await tester.scrollUntilVisible(find.byKey(const Key('onboarding-save')), 250,
      scrollable: find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first);
    await tester.pumpAndSettle();
  }

  testWidgets('required self profile gates family UI and submits original date before continuing', (tester) async {
    Map<String, dynamic>? submitted;
    final api = GenealogyApiService(client: MockClient((request) async {
      if (request.method == 'GET') { return jsonResponse(incomplete); }
      expect(request.url.path, '/profile/onboarding');
      submitted = jsonDecode(request.body) as Map<String, dynamic>;
      return jsonResponse({'onboarding': {'completed': true, 'familyStatus': 'UNLINKED'}});
    }))..setAuthToken('fictional-session');
    addTearDown(api.dispose);
    await render(tester, api);
    expect(find.text('Find my family destination'), findsNothing);
    await fill(tester);
    await tester.tap(find.byKey(const Key('onboarding-save')));
    await tester.pumpAndSettle();
    expect(submitted, {'fullName': 'Fictional Member', 'nameLanguage': 'ne',
      'birthDate': {'calendar': 'AD', 'value': '2000-02-29'}});
    expect(find.text('Find my family destination'), findsOneWidget);
  });

  testWidgets('missing required name and complete DOB send no mutation', (tester) async {
    var writes = 0;
    final api = GenealogyApiService(client: MockClient((request) async {
      if (request.method != 'GET') { writes++; }
      return jsonResponse(incomplete);
    }))..setAuthToken('fictional-session');
    addTearDown(api.dispose);
    await render(tester, api);
    await tester.scrollUntilVisible(find.byKey(const Key('onboarding-save')), 250,
      scrollable: find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first);
    await tester.tap(find.byKey(const Key('onboarding-save')));
    await tester.pumpAndSettle();
    expect(writes, 0);
    expect(find.textContaining('Full name is required'), findsOneWidget);
    expect(find.textContaining('A complete birth date is required'), findsOneWidget);
  });

  testWidgets('save requires confirmed completion and retains entered details on failure', (tester) async {
    final api = GenealogyApiService(client: MockClient((request) async =>
      jsonResponse(request.method == 'GET' ? incomplete : {'status': 'UNKNOWN'})))
      ..setAuthToken('fictional-session');
    addTearDown(api.dispose);
    await render(tester, api);
    await fill(tester);
    await tester.tap(find.byKey(const Key('onboarding-save')));
    await tester.pumpAndSettle();
    expect(find.text('Find my family destination'), findsNothing);
    expect(find.textContaining('Profile was not saved'), findsOneWidget);
    expect(tester.widget<TextFormField>(find.byKey(const Key('onboarding-name'))).controller!.text, 'Fictional Member');
  });

  testWidgets('duplicate tap commits once and replacement session cannot receive late save', (tester) async {
    var writes = 0;
    final response = Completer<void>();
    final api = GenealogyApiService(client: MockClient((request) async {
      if (request.method == 'GET') { return jsonResponse(incomplete); }
      writes++;
      await response.future;
      return jsonResponse({'onboarding': {'completed': true}});
    }))..setAuthToken('original-session');
    addTearDown(api.dispose);
    await render(tester, api);
    await fill(tester);
    await tester.tap(find.byKey(const Key('onboarding-save')));
    await tester.tap(find.byKey(const Key('onboarding-save')));
    await tester.pump();
    expect(writes, 1);
    api.setAuthToken('replacement-session');
    await tester.pump();
    expect(find.byKey(const Key('onboarding-name')), findsNothing);
    response.complete();
    await tester.pumpAndSettle();
    expect(find.text('Find my family destination'), findsNothing);
    expect(find.text('सत्र बदलियो (Session changed)'), findsOneWidget);
  });

  testWidgets('legacy linked or older API profile does not force unknown DOB', (tester) async {
    final api = GenealogyApiService(client: MockClient((_) async =>
      jsonResponse({'personId': 'fictional-legacy-person'})))..setAuthToken('fictional-session');
    addTearDown(api.dispose);
    await render(tester, api);
    expect(find.text('Home destination'), findsOneWidget);
  });

  testWidgets('saving in the app opens family discovery with a trusted invitation entry', (tester) async {
    final api = GenealogyApiService(client: MockClient((request) async {
      switch (request.url.path) {
        case '/auth/mfa/status':
          return jsonResponse({'required': false, 'verified': false, 'enrolled': false});
        case '/profile/me':
          return jsonResponse(incomplete);
        case '/profile/onboarding':
          return jsonResponse({'onboarding': {'completed': true, 'familyStatus': 'UNLINKED'}});
        case '/genealogy/search':
          return jsonResponse({'items': [], 'total': 0});
        default:
          return jsonResponse({}, 404);
      }
    }));
    addTearDown(api.dispose);
    await tester.pumpWidget(KashyapApp(apiService: api, initialToken: 'fictional-session'));
    await tester.pumpAndSettle();
    await fill(tester);
    await tester.tap(find.byKey(const Key('onboarding-save')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Find my family'), findsOneWidget);
    await tester.tap(find.textContaining('Use invitation code'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('person-invitation-token')), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('returning unlinked members can redeem an invitation from Home', (tester) async {
    var redeems = 0;
    final api = GenealogyApiService(client: MockClient((request) async {
      switch (request.url.path) {
        case '/auth/mfa/status':
          return jsonResponse({'required': false, 'verified': false, 'enrolled': false});
        case '/profile/me':
          return jsonResponse({'onboarding': {'required': false,
            'completed': true, 'familyStatus': 'UNLINKED'}});
        case '/genealogy/search':
          return jsonResponse({'items': [], 'total': 0});
        case '/person-invitations/redeem':
          redeems++;
          expect(request.method, 'POST');
          expect(jsonDecode(request.body), {'token': 'a' * 43});
          return jsonResponse({'status': 'LINKED', 'personId': 'fictional-person'});
        default:
          return jsonResponse({}, 404);
      }
    }));
    addTearDown(api.dispose);
    await tester.pumpWidget(KashyapApp(apiService: api, initialToken: 'fictional-session'));
    await tester.pumpAndSettle();
    expect(tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex, 0);
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Find my family'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Use invitation code'));
    await tester.pumpAndSettle();
    expect(redeems, 0);
    await tester.enterText(find.byKey(const Key('person-invitation-token')), 'a' * 43);
    await tester.tap(find.byKey(const Key('person-invitation-redeem')));
    await tester.pumpAndSettle();
    expect(find.textContaining('linked to its verified family record'), findsOneWidget);
    expect(redeems, 1);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.textContaining('Use invitation code'), findsNothing);
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Find my family'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
