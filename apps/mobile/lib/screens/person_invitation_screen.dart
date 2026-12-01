import 'package:flutter/material.dart';
import '../services/genealogy_api_service.dart';

class PersonInvitationScreen extends StatefulWidget {
  const PersonInvitationScreen({super.key, required this.api, this.onLinked});
  final GenealogyApiService api;
  final VoidCallback? onLinked;
  @override
  State<PersonInvitationScreen> createState() => _PersonInvitationScreenState();
}

class _PersonInvitationScreenState extends State<PersonInvitationScreen> {
  final _token = TextEditingController();
  late final int _session;
  bool _busy = false;
  bool _linked = false;
  String? _error;
  bool get _current => mounted && widget.api.pushSessionGeneration == _session;
  @override
  void initState() {
    super.initState();
    _session = widget.api.pushSessionGeneration;
    widget.api.sessionChanges.addListener(_changed);
  }
  void _changed() {
    if (mounted && !_current) {
      _token.clear();
      setState(() { _linked = false; _error = null; });
    }
  }
  Future<void> _redeem() async {
    if (!_current || _busy) { return; }
    if (!RegExp(r'^[A-Za-z0-9_-]{43}$').hasMatch(_token.text.trim())) {
      setState(() => _error = 'पूरा निमन्त्रणा कोड राख्नुहोस्।\nEnter the complete invitation code.');
      return;
    }
    setState(() { _busy = true; _error = null; });
    try {
      final result = await widget.api.requestJson('/person-invitations/redeem',
        method: 'POST', data: {'token': _token.text.trim()});
      if (!_current) { return; }
      if (result is! Map || result['status'] != 'LINKED' || result['personId'] is! String ||
          (result['personId'] as String).isEmpty) {
        throw const FormatException('Family link was not confirmed');
      }
      _token.clear();
      setState(() => _linked = true);
      widget.onLinked?.call();
    } catch (_) {
      if (_current) {
        setState(() => _error = 'निमन्त्रणा स्वीकार भएन। सही खाताबाट साइन इन भएको र कोड म्यादभित्र रहेको जाँच्नुहोस्।\nInvitation could not be accepted. Check that you signed in with the intended account and have a current code.');
      }
    } finally { if (_current) { setState(() => _busy = false); } }
  }
  @override
  void dispose() {
    widget.api.sessionChanges.removeListener(_changed);
    _token.clear(); _token.dispose(); super.dispose();
  }
  @override
  Widget build(BuildContext context) {
    if (!_current) {
      return const Scaffold(body: Center(child: Text('सत्र बदलियो (Session changed)')));
    }
    return Scaffold(appBar: AppBar(title: const Text('परिवारको निमन्त्रणा · Family invitation')),
      body: ListView(padding: const EdgeInsets.all(24), children: [
        if (_linked) ...[
          const Text('वंशावलीसँग जोडियो।\nYour account is linked to its verified family record.'),
          FilledButton(onPressed: () => Navigator.pop(context, true),
            child: const Text('मेरो प्रोफाइल · View my profile')),
        ] else ...[
          const Text('अधिकृत परिवार समीक्षकले तपाईंको खाताका लागि दिएको कोड राख्नुहोस्।\nEnter the code issued for your account by an authorized family reviewer.'),
          const SizedBox(height: 16),
          TextField(key: const Key('person-invitation-token'), controller: _token,
            enabled: !_busy, autocorrect: false, enableSuggestions: false,
            obscureText: true, maxLength: 43,
            decoration: const InputDecoration(labelText: 'निमन्त्रणा कोड · Invitation code')),
          if (_error != null) Semantics(liveRegion: true, child: Text(_error!)),
          FilledButton(key: const Key('person-invitation-redeem'), onPressed: _busy ? null : _redeem,
            child: Text(_busy ? 'जाँच हुँदैछ · Checking…' : 'निमन्त्रणा स्वीकार गर्नुहोस् · Accept invitation')),
        ]
      ]));
  }
}
