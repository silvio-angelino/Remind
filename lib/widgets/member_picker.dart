import 'package:flutter/material.dart';

import 'common.dart';

/// "Cognome Nome", come negli elenchi dell'area riservata.
String memberListName(Map<String, dynamic> member) =>
    '${member['last_name'] ?? ''} ${member['first_name'] ?? ''}'.trim();

/// "Nome Cognome", dentro una frase.
String memberFullName(Map<String, dynamic> member) =>
    '${member['first_name'] ?? ''} ${member['last_name'] ?? ''}'.trim();

/// Vero se il nome contiene tutte le parole cercate, in qualsiasi ordine e
/// senza badare a maiuscole e accenti.
bool memberMatches(Map<String, dynamic> member, String query) {
  final name = _plain(memberListName(member));
  return _plain(
    query,
  ).split(RegExp(r'\s+')).where((word) => word.isNotEmpty).every(name.contains);
}

String _plain(String value) => value
    .toLowerCase()
    .replaceAll(RegExp('[àáâä]'), 'a')
    .replaceAll(RegExp('[èéêë]'), 'e')
    .replaceAll(RegExp('[ìíîï]'), 'i')
    .replaceAll(RegExp('[òóôö]'), 'o')
    .replaceAll(RegExp('[ùúûü]'), 'u')
    .replaceAll(RegExp("['’]"), ' ');

/// Fa scegliere una persona dall'elenco, con la ricerca. Restituisce null
/// se si chiude senza scegliere, una mappa vuota se si tocca [noneLabel].
Future<Map<String, dynamic>?> pickMember(
  BuildContext context, {
  required String title,
  required List<Map<String, dynamic>> members,
  String? noneLabel,
}) {
  final sorted = [...members]
    ..sort(
      (a, b) => _plain(memberListName(a)).compareTo(_plain(memberListName(b))),
    );

  return showModalBottomSheet<Map<String, dynamic>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: cardSurfaceColor(context),
    builder: (_) =>
        _MemberPicker(title: title, members: sorted, noneLabel: noneLabel),
  );
}

class _MemberPicker extends StatefulWidget {
  final String title;
  final List<Map<String, dynamic>> members;
  final String? noneLabel;

  const _MemberPicker({
    required this.title,
    required this.members,
    required this.noneLabel,
  });

  @override
  State<_MemberPicker> createState() => _MemberPickerState();
}

class _MemberPickerState extends State<_MemberPicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final found = widget.members
        .where((member) => memberMatches(member, _query))
        .toList();

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.72,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Text(
                widget.title,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: primaryTextColorOf(context),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: TextField(
                textCapitalization: TextCapitalization.words,
                autocorrect: false,
                decoration: darkFieldDecoration(hint: 'Cerca nome o cognome')
                    .copyWith(
                      prefixIcon: const Icon(Icons.search_rounded),
                      fillColor: Theme.of(context).scaffoldBackgroundColor,
                    ),
                onChanged: (value) => setState(() => _query = value),
              ),
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.viewPaddingOf(context).bottom + 12,
                ),
                children: [
                  if (widget.noneLabel != null && _query.trim().isEmpty)
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 20,
                      ),
                      title: Text(
                        widget.noneLabel!,
                        style: TextStyle(color: accentColorOf(context)),
                      ),
                      onTap: () => Navigator.pop(context, <String, dynamic>{}),
                    ),
                  for (final member in found)
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 20,
                      ),
                      title: Text(memberListName(member)),
                      subtitle: member['service_group'] == null
                          ? null
                          : Text('Gruppo ${member['service_group']}'),
                      onTap: () => Navigator.pop(context, member),
                    ),
                  if (found.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(28),
                      child: Text(
                        'Nessuna persona con questo nome.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          color: secondaryTextColorOf(context),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
