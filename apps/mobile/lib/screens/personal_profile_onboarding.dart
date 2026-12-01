import 'package:flutter/material.dart';
import '../services/genealogy_api_service.dart';
import 'member_account_screen.dart';

/// Runs after authentication/MFA. Self-reported details grant no family access.
class PersonalProfileGate extends StatefulWidget {
  const PersonalProfileGate({super.key, required this.api, required this.content,
    required this.onSignOut});
  final GenealogyApiService api;
  final Widget Function(bool findFamilyOnOpen, bool canFindFamily) content;
  final Future<void> Function() onSignOut;

  @override
  State<PersonalProfileGate> createState() => _PersonalProfileGateState();
}

class _PersonalProfileGateState extends State<PersonalProfileGate> {
  late final int _session;
  Map<String, dynamic>? _profile;
  bool _ready = false;
  bool _findFamilyOnOpen = false;
  bool _canFindFamily = false;
  String? _error;
  bool get _current => mounted && widget.api.pushSessionGeneration == _session;

  @override
  void initState() {
    super.initState();
    _session = widget.api.pushSessionGeneration;
    widget.api.sessionChanges.addListener(_changed);
    _load();
  }

  void _changed() {
    if (mounted && !_current) {
      setState(() { _profile = null; _ready = false; _error = null; });
    }
  }

  Future<void> _load() async {
    if (!_current) { return; }
    setState(() => _error = null);
    try {
      final profile = await widget.api.getMyProfile();
      if (!_current) { return; }
      final onboarding = profile['onboarding'];
      setState(() {
        _profile = profile;
        // Older APIs do not advertise onboarding; preserve rolling compatibility.
        _ready = onboarding is! Map || onboarding['required'] != true ||
            onboarding['completed'] == true;
        _canFindFamily = onboarding is Map && onboarding['completed'] == true &&
            onboarding['familyStatus'] == 'UNLINKED';
      });
    } catch (_) {
      if (_current) {
        setState(() => _error = 'प्रोफाइल लोड भएन। फेरि प्रयास गर्नुहोस्।\nCould not load your profile. Please retry.');
      }
    }
  }

  @override
  void dispose() {
    widget.api.sessionChanges.removeListener(_changed);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_current) {
      return const Scaffold(body: Center(child: Text('सत्र बदलियो (Session changed)')));
    }
    if (_ready) { return widget.content(_findFamilyOnOpen, _canFindFamily); }
    if (_profile != null && _error == null) {
      return PersonalProfileOnboarding(api: widget.api, profile: _profile!,
        onCompleted: () {
          if (_current) {
            setState(() {
              _ready = true;
              _findFamilyOnOpen = true;
              _canFindFamily = true;
            });
          }
        },
        onSignOut: widget.onSignOut);
    }
    return Scaffold(body: Center(child: Padding(padding: const EdgeInsets.all(24),
      child: _error == null ? const CircularProgressIndicator() : Column(
        mainAxisSize: MainAxisSize.min, children: [Text(_error!),
          TextButton(onPressed: _load, child: const Text('फेरि प्रयास · Retry')),
          TextButton(onPressed: widget.onSignOut, child: const Text('साइन आउट · Sign out'))]))));
  }
}

class PersonalProfileOnboarding extends StatefulWidget {
  const PersonalProfileOnboarding({super.key, required this.api,
    required this.profile, required this.onCompleted, required this.onSignOut});
  final GenealogyApiService api;
  final Map<String, dynamic> profile;
  final VoidCallback onCompleted;
  final Future<void> Function() onSignOut;

  @override
  State<PersonalProfileOnboarding> createState() => _PersonalProfileOnboardingState();
}

class _PersonalProfileOnboardingState extends State<PersonalProfileOnboarding> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _birth = TextEditingController();
  final _father = TextEditingController();
  final _mother = TextEditingController();
  late final int _session;
  String _language = 'ne';
  String _calendar = 'AD';
  String? _error;
  bool _busy = false;
  bool get _current => mounted && widget.api.pushSessionGeneration == _session;

  @override
  void initState() {
    super.initState();
    _session = widget.api.pushSessionGeneration;
    final personal = widget.profile['personalProfile'];
    if (personal is Map) {
      _name.text = personal['fullName']?.toString() ?? '';
      _language = personal['nameLanguage'] == 'en' ? 'en' : 'ne';
      _father.text = personal['fatherName']?.toString() ?? '';
      _mother.text = personal['motherName']?.toString() ?? '';
      final birth = personal['birthDate'];
      if (birth is Map) {
        _calendar = birth['calendar'] == 'BS' ? 'BS' : 'AD';
        _birth.text = birth['value']?.toString() ?? '';
      }
    }
  }

  Future<void> _save() async {
    if (!_current || _busy || !_form.currentState!.validate()) { return; }
    setState(() { _busy = true; _error = null; });
    try {
      await widget.api.completePersonalProfile(fullName: _name.text.trim(),
        nameLanguage: _language, calendar: _calendar, birthDate: _birth.text.trim(),
        fatherName: _father.text.trim(), motherName: _mother.text.trim());
      if (_current) { widget.onCompleted(); }
    } catch (error) {
      if (_current) {
        setState(() => _error = error is ApiRequestException && error.statusCode == 503
          ? 'प्रमाणित BS मिति डेटा उपलब्ध छैन। आफ्नो वास्तविक AD जन्ममिति थाहा भए मात्र AD रोज्नुहोस्।\nApproved BS date data is unavailable. Use AD only if you know your actual AD birth date.'
          : 'प्रोफाइल सुरक्षित भएन। विवरण जाँचेर पुनः प्रयास गर्नुहोस्।\nProfile was not saved. Check your details and retry.');
      }
    } finally {
      if (_current) { setState(() => _busy = false); }
    }
  }

  @override
  void dispose() {
    _name.dispose(); _birth.dispose(); _father.dispose(); _mother.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('व्यक्तिगत प्रोफाइल · Your profile'), actions: [
      IconButton(tooltip: 'खाता र गोपनीयता · Account and privacy',
        onPressed: _busy ? null : () => Navigator.push(context,
          MaterialPageRoute(builder: (_) => MemberAccountScreen(api: widget.api,
            onSignOut: widget.onSignOut))), icon: const Icon(Icons.manage_accounts_outlined)),
      TextButton(onPressed: _busy ? null : widget.onSignOut,
        child: const Text('साइन आउट · Sign out'))]),
    body: Form(key: _form, child: ListView(padding: const EdgeInsets.all(24), children: [
      Text('आफ्नो विवरण राख्नुहोस्\nComplete your personal profile',
        style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 12),
      const Text('यी विवरणले वंशावली सम्बन्ध पुष्टि गर्दैनन्। सुरक्षित गरेपछि परिवार खोज्न सक्नुहुन्छ।\nThese details do not verify family relationships. Save your profile, then find your family.'),
      const SizedBox(height: 20),
      TextFormField(key: const Key('onboarding-name'), controller: _name, enabled: !_busy,
        maxLength: 200, decoration: const InputDecoration(labelText: 'पूरा नाम · Full name'),
        validator: (v) => v == null || v.trim().isEmpty ? 'पूरा नाम आवश्यक छ · Full name is required' : null),
      DropdownButtonFormField<String>(initialValue: _language,
        decoration: const InputDecoration(labelText: 'नामको भाषा · Name language'),
        items: const [DropdownMenuItem(value: 'ne', child: Text('नेपाली')),
          DropdownMenuItem(value: 'en', child: Text('English'))],
        onChanged: _busy ? null : (v) => setState(() => _language = v!)),
      const SizedBox(height: 16),
      DropdownButtonFormField<String>(initialValue: _calendar,
        decoration: const InputDecoration(labelText: 'जन्ममितिको पात्रो · Birth date calendar'),
        items: const [DropdownMenuItem(value: 'AD', child: Text('AD · Gregorian')),
          DropdownMenuItem(value: 'BS', child: Text('BS · विक्रम संवत्'))],
        onChanged: _busy ? null : (v) => setState(() { _calendar = v!; _birth.clear(); _error = null; })),
      TextFormField(key: const Key('onboarding-birth'), controller: _birth, enabled: !_busy,
        decoration: const InputDecoration(labelText: 'जन्ममिति · Birth date', hintText: 'YYYY-MM-DD'),
        validator: (v) => v == null || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(v.trim())
          ? 'YYYY-MM-DD मा पूरा जन्ममिति आवश्यक छ · A complete birth date is required' : null),
      const SizedBox(height: 16),
      TextFormField(key: const Key('onboarding-father'), controller: _father, enabled: !_busy,
        maxLength: 200, decoration: const InputDecoration(labelText: 'बुबाको नाम थाहा भए · Father’s name if known')),
      TextFormField(key: const Key('onboarding-mother'), controller: _mother, enabled: !_busy,
        maxLength: 200, decoration: const InputDecoration(labelText: 'आमाको नाम थाहा भए · Mother’s name if known')),
      if (_error != null) Semantics(liveRegion: true, child: Text(_error!)),
      const SizedBox(height: 16),
      FilledButton(key: const Key('onboarding-save'), onPressed: _busy ? null : _save,
        child: Text(_busy ? 'सुरक्षित हुँदैछ · Saving…' : 'सुरक्षित गरी परिवार खोज्नुहोस् · Save and find my family')),
    ])));
}
