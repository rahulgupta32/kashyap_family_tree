import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/genealogy_api_service.dart';
import '../localization/claim_labels.dart';
import '../localization/launch_copy.dart';
import '../widgets/heritage.dart';
import 'claim_status_screen.dart';
import 'my_claims_screen.dart';

class ClaimProfileScreen extends StatefulWidget {
  final String personId, personName;
  final GenealogyApiService apiService;
  const ClaimProfileScreen(
      {super.key,
      required this.personId,
      required this.personName,
      required this.apiService});
  @override
  State<ClaimProfileScreen> createState() => _ClaimProfileScreenState();
}

class _ClaimProfileScreenState extends State<ClaimProfileScreen> {
  static const channel = MethodChannel('kashyap/chat_attachments');
  final description = TextEditingController();
  final List<Map<String, dynamic>> attachments = [];
  late final GenealogyApiService _api;
  late final int _generation;
  bool truth = false, notice = false, busy = false, expired = false;
  bool _openingClaims = false, _recoveryFinished = false;
  String type = 'family_photo';
  String? message;
  String? submittedClaimId;
  bool get success => submittedClaimId != null;
  bool get _showForm => !success && !_recoveryFinished;
  bool get current =>
      mounted &&
      !expired &&
      identical(widget.apiService, _api) &&
      _api.authToken != null &&
      _api.pushSessionGeneration == _generation;
  @override
  void initState() {
    super.initState();
    _api = widget.apiService;
    _generation = _api.pushSessionGeneration;
    _api.sessionChanges.addListener(changed);
  }

  void changed() {
    if (!current && mounted) {
      setState(() {
        expired = true;
        description.clear();
        attachments.clear();
        submittedClaimId = null;
        truth = false;
        notice = false;
        busy = false;
        message = claimLabels['session'];
      });
    }
  }

  @override
  void didUpdateWidget(covariant ClaimProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.personId != widget.personId) {
      expired = true;
    }
    changed();
  }

  @override
  void dispose() {
    _api.sessionChanges.removeListener(changed);
    description.dispose();
    attachments.clear();
    super.dispose();
  }

  Future<void> choose() async {
    if (!current ||
        busy ||
        !_showForm ||
        _api.hasPendingProfileClaim ||
        attachments.length >= 5 ||
        !notice) {
      return;
    }
    setState(() {
      busy = true;
      message = null;
    });
    final selectedType = type;
    try {
      final file =
          await channel.invokeMapMethod<String, dynamic>('pickProfile');
      if (!current || file == null) {
        return;
      }
      if (!['image/jpeg', 'image/png', 'image/webp']
              .contains(file['mimeType']) ||
          file['dataBase64'] is! String ||
          (file['dataBase64'] as String).length > 13981016) {
        throw const FormatException('Invalid evidence image');
      }
      final result =
          await _api.requestJson('/me/claim-evidence', method: 'POST', data: {
        'mimeType': file['mimeType'],
        'dataBase64': file['dataBase64'],
        'documentType': selectedType,
        'evidenceNoticeAccepted': true
      }) as Map;
      if (current) {
        setState(() => attachments.add({
              'mediaAssetId': result['mediaAssetId'],
              'documentType': result['documentType']
            }));
      }
    } catch (_) {
      if (current) {
        setState(() => message = claimLabels['uploadFailed']);
      }
    } finally {
      if (current) {
        setState(() => busy = false);
      }
    }
  }

  Future<void> _openEarlierClaims() async {
    if (!current || busy || _openingClaims || !_api.hasPendingProfileClaim) {
      return;
    }
    setState(() => _openingClaims = true);
    try {
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => MyClaimsScreen(api: _api),
      ));
    } finally {
      if (current) {
        setState(() {
          _openingClaims = false;
          if (!_api.hasPendingProfileClaim) {
            _recoveryFinished = true;
            message = null;
            description.clear();
            attachments.clear();
            truth = notice = false;
          }
        });
      }
    }
  }

  Future<void> submit() async {
    if (!current || busy || _openingClaims || !_showForm) {
      return;
    }
    if (!_api.hasPendingProfileClaim &&
        (!truth ||
            description.text.trim().isEmpty ||
            description.text.trim().length > 2000)) {
      setState(() => message = claimLabels['required']);
      return;
    }
    setState(() {
      busy = true;
      message = null;
    });
    try {
      if (_api.hasPendingProfileClaim &&
          _api.pendingProfileClaimTargetId != widget.personId) {
        throw StateError('Resolve original pending claim first');
      }
      final registered = _api.hasPendingProfileClaim
          ? await _api.retryPendingProfileClaim()
          : await _api.createProfileClaim({
              'targetPersonId': widget.personId,
              'relationshipDescription': description.text.trim(),
              'statementOfTruth': true,
              'evidenceAttachments':
                  attachments.map((e) => Map<String, dynamic>.from(e)).toList(),
            });
      if (current) {
        setState(() {
          submittedClaimId = registered['id'] as String;
          description.clear();
          attachments.clear();
          truth = notice = false;
        });
      }
    } catch (_) {
      if (current) {
        setState(() {
          message = claimLabels['unconfirmed'];
        });
      }
    } finally {
      if (current) {
        setState(() => busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasUnconfirmed = _api.hasPendingProfileClaim;
    final otherUnconfirmed =
        hasUnconfirmed && _api.pendingProfileClaimTargetId != widget.personId;
    final editable = current && !busy && !_openingClaims && !hasUnconfirmed;
    return Scaffold(
        appBar: AppBar(
            title: Text(context.launchText(
                ne: 'आफ्नो अभिलेख पुष्टि गर्नुहोस्',
                en: 'Confirm your family record'))),
        body: !current
            ? Center(child: Text(claimLabels['session']!))
            : ListView(padding: const EdgeInsets.all(20), children: [
                if (success) ...[
                  Semantics(
                    liveRegion: true,
                    child: HeritageHeading(
                      context.launchText(
                          ne: 'अनुरोध दर्ता भयो', en: 'Request received'),
                      icon: Icons.task_alt,
                      subtitle: context.launchText(
                          ne: 'समीक्षाको नतिजा हेर्न स्थिति खोल्नुहोस्।',
                          en: 'Open review status to see whether your family link has been verified.'),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: current
                        ? () {
                            if (!current) return;
                            Navigator.of(context).push(MaterialPageRoute<void>(
                              builder: (_) => ClaimStatusScreen(
                                  claimId: submittedClaimId!, api: _api),
                            ));
                          }
                        : null,
                    icon: const Icon(Icons.fact_check_outlined),
                    label: Text(claimLabels['check']!),
                  ),
                ] else if (_recoveryFinished) ...[
                  HeritageHeading(
                    context.launchText(
                        ne: 'मेरा दाबीहरू हेर्नुहोस्', en: 'Check My claims'),
                    icon: Icons.fact_check_outlined,
                    subtitle: context.launchText(
                        ne: 'पहिलेको प्रयास जाँचिएको छ। अर्को अनुरोध पठाउनुअघि मेरा दाबीमा स्थिति हेर्नुहोस्।',
                        en: 'Your earlier attempt was checked. Review its outcome before making another request.'),
                  ),
                ] else ...[
                  HeritageHeading(
                    context.launchText(
                        ne: 'सम्भावित मिलान', en: 'Possible match'),
                    icon: Icons.person_search_outlined,
                    subtitle: context.launchText(
                        ne: 'आफू र आफ्नो परिवारसँग विवरण मिल्छ कि हेर्नुहोस्।',
                        en: 'Check whether this record matches you and your family.'),
                  ),
                  Card(
                      child: ListTile(
                    leading: const Icon(Icons.person_outline),
                    title: Text(widget.personName),
                  )),
                  if (!hasUnconfirmed) ...[
                    Text(context.launchText(
                        ne: 'मिलानबारे निश्चित हुनुहुन्न भने खोजमा फर्कनुहोस् वा निमन्त्रणा पठाउने व्यक्तिसँग सहयोग माग्नुहोस्।',
                        en: 'If you are unsure, return to search or ask the person who invited you for help.')),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton.icon(
                        onPressed:
                            busy ? null : () => Navigator.maybePop(context),
                        icon: const Icon(Icons.search),
                        label: Text(context.launchText(
                            ne: 'खोजमा फर्कनुहोस्', en: 'Back to search')),
                      ),
                    ),
                    HeritageHeading(
                      context.launchText(
                          ne: 'निजी समीक्षा', en: 'Private review'),
                      icon: Icons.lock_outline,
                      subtitle: context.launchText(
                          ne: 'समीक्षकले तपाईंको विवरण जाँच्छन्। नजिकका परिवारका सदस्यले यो अनुरोध समीक्षा गर्न पाउँदैनन्।',
                          en: 'Reviewers check the details you send. Immediate family members cannot review this request.'),
                    ),
                  ],
                  if (hasUnconfirmed)
                    Text(otherUnconfirmed
                        ? context.launchText(
                            ne:
                                'अर्को अभिलेखका लागि पठाएको अनुरोध पुष्टि हुन बाँकी छ।',
                            en:
                                'An earlier request for a different record is still unconfirmed.')
                        : context.launchText(
                            ne: 'यो अनुरोध दर्ता भयो कि पुष्टि हुन बाँकी छ।',
                            en: 'We’re still waiting to confirm whether this request was received.')),
                  if (message != null)
                    Semantics(liveRegion: true, child: Text(message!)),
                  if (hasUnconfirmed)
                    TextButton(
                      onPressed:
                          busy || _openingClaims ? null : _openEarlierClaims,
                      child: Text(context.launchText(
                          ne: 'मेरा दाबी खोल्नुहोस्', en: 'Open my claims')),
                    ),
                  TextField(
                      key: const ValueKey('claim-description'),
                      controller: description,
                      enabled: editable,
                      maxLines: 3,
                      maxLength: 2000,
                      decoration: InputDecoration(
                        labelText: claimLabels['description'],
                        hintText: context.launchText(
                            ne: 'परिवारको शाखा वा अभिलेखमा भएको आफन्तको नाम',
                            en: 'Family branch or a relative named in the record'),
                      )),
                  CheckboxListTile(
                      value: truth,
                      onChanged: editable
                          ? (value) {
                              if (current) {
                                setState(() => truth = value ?? false);
                              }
                            }
                          : null,
                      title: Text(claimLabels['truth']!)),
                  HeritageHeading(
                    context.launchText(
                        ne: 'वैकल्पिक प्रमाण', en: 'Optional evidence'),
                    subtitle: claimLabels['notice']!,
                  ),
                  CheckboxListTile(
                      key: const ValueKey('claim-evidence-notice'),
                      value: notice,
                      onChanged: editable
                          ? (value) {
                              if (current) {
                                setState(() => notice = value ?? false);
                              }
                            }
                          : null,
                      title: Text(claimLabels['noticeCheck']!)),
                  DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: type,
                      decoration: const InputDecoration(
                          labelText: 'प्रमाण प्रकार (Evidence category)'),
                      items: const [
                        DropdownMenuItem(
                            value: 'family_photo',
                            child: Text('पारिवारिक फोटो (Family photo)',
                                overflow: TextOverflow.ellipsis)),
                        DropdownMenuItem(
                            value: 'event_invitation',
                            child: Text(
                                'कार्यक्रम निमन्त्रणा (Event invitation)',
                                overflow: TextOverflow.ellipsis)),
                        DropdownMenuItem(
                            value: 'clan_record',
                            child: Text('पारिवारिक अभिलेख (Family record)',
                                overflow: TextOverflow.ellipsis))
                      ],
                      onChanged: editable
                          ? (value) {
                              if (current && value != null) {
                                setState(() => type = value);
                              }
                            }
                          : null),
                  OutlinedButton(
                      onPressed: editable && notice && attachments.length < 5
                          ? choose
                          : null,
                      child: Text(claimLabels['upload']!)),
                  for (final a in attachments)
                    ListTile(
                        title: Text(a['documentType'] as String),
                        trailing: IconButton(
                            tooltip: claimLabels['remove'],
                            icon: const Icon(Icons.remove_circle_outline),
                            onPressed: editable
                                ? () {
                                    if (current) {
                                      setState(() => attachments.remove(a));
                                    }
                                  }
                                : null)),
                  if (busy) const Center(child: CircularProgressIndicator()),
                  ElevatedButton(
                      onPressed: !current ||
                              busy ||
                              _openingClaims ||
                              !_showForm ||
                              (_api.hasPendingProfileClaim &&
                                  _api.pendingProfileClaimTargetId !=
                                      widget.personId)
                          ? null
                          : submit,
                      child: Text(claimLabels[
                          !_api.hasPendingProfileClaim ? 'submit' : 'retry']!)),
                ],
              ]));
  }
}
