import 'package:flutter/material.dart';
import 'app_colors.dart';
import 'reclamation_service.dart';
import 'reclamation_ui.dart';
import 'reclamation_utils.dart';

Future<bool?> afficherResumeReclamations(
  BuildContext context,
  List<Map<String, dynamic>> groupe, {
  required bool modeEmploye,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (contexteFenetre) => _ResumeReclamations(
      groupe: groupe,
      modeEmploye: modeEmploye,
    ),
  );
}

class _ResumeReclamations extends StatefulWidget {
  const _ResumeReclamations({
    required this.groupe,
    required this.modeEmploye,
  });

  final List<Map<String, dynamic>> groupe;
  final bool modeEmploye;

  @override
  State<_ResumeReclamations> createState() => _ResumeReclamationsState();
}

class _ResumeReclamationsState extends State<_ResumeReclamations> {
  bool _enCours = false;

  Future<void> _changerStatut(String nouveauStatut) async {
    setState(() => _enCours = true);
    try {
      final ids = widget.groupe.map((r) => r['reclamation_nr'] as int).toList();
      await ReclamationService.modifierStatutGroupe(
        reclamationNrs: ids,
        nouveauStatut: nouveauStatut,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _enCours = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Impossible de changer le statut : $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final first = widget.groupe.first;
    final categorie = categorieParCode(first['categorie']);
    final String? statut = first['statut'] as String?;
    final Color statusColor = couleurStatut(statut);
    final int nombre = widget.groupe.length;

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 14),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.58,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: const [
          BoxShadow(
            color: Color(0x330D1F3C),
            blurRadius: 24,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 4,
            margin: const EdgeInsets.only(top: 12, bottom: 10),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(categorie.icone, color: statusColor, size: 26),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        nombre > 1
                            ? '${categorie.libelle} ($nombre signalements)'
                            : categorie.libelle,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: darkBlue,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        categorie.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Colors.black.withValues(alpha: 0.62),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
          const Divider(height: 18),
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              itemCount: nombre,
              itemBuilder: (contexte, i) => _DetailItem(
                reclamation: widget.groupe[i],
                numero: nombre > 1 ? i + 1 : null,
              ),
            ),
          ),
          if (widget.modeEmploye)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: _enCours
                          ? null
                          : () => _changerStatut(ReclamationService.statutRefuse),
                      style: FilledButton.styleFrom(
                        backgroundColor: statusNotApprovedRed,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: const Text('Refuser'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      onPressed: _enCours
                          ? null
                          : () => _changerStatut(ReclamationService.statutEnCours),
                      style: FilledButton.styleFrom(
                        backgroundColor: statusInProgressAmber,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: const Text('En cours'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      onPressed: _enCours
                          ? null
                          : () => _changerStatut(ReclamationService.statutResolu),
                      style: FilledButton.styleFrom(
                        backgroundColor: statusFinishedGreen,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: const Text('Terminé'),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _DetailItem extends StatelessWidget {
  const _DetailItem({required this.reclamation, this.numero});

  final Map<String, dynamic> reclamation;
  final int? numero;

  @override
  Widget build(BuildContext context) {
    final String? statut = reclamation['statut'] as String?;
    final List<String> photos = List<String>.from(
      (reclamation['photos'] as List?) ?? const [],
    );
    final String description = (reclamation['description'] as String?) ?? '';

    return Container(
      margin: EdgeInsets.only(bottom: numero != null ? 12 : 0),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: fieldBackground,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: fieldBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (numero != null)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Text(
                    '#$numero',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: darkBlue,
                    ),
                  ),
                ),
              buildStatutBadge(statut),
              const Spacer(),
              Text(
                libelleDanger(reclamation['danger_level'] as String?),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: darkBlue,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            descriptionStatut(statut),
            style: TextStyle(
              fontSize: 12.5,
              fontStyle: FontStyle.italic,
              color: Colors.black.withValues(alpha: 0.68),
            ),
          ),
          const SizedBox(height: 10),
          _infoRow(Icons.location_on_outlined, '${reclamation['route_name']}'),
          const SizedBox(height: 4),
          _infoRow(
            Icons.my_location_outlined,
            '${(reclamation['latitude'] as num).toStringAsFixed(5)}, '
            '${(reclamation['longitude'] as num).toStringAsFixed(5)}',
          ),
          const SizedBox(height: 4),
          _infoRow(
            Icons.schedule_rounded,
            formaterDate(reclamation['date_reclamation'], avecHeure: true),
          ),
          if (description.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              description,
              style: const TextStyle(fontSize: 13.5, color: darkBlue),
            ),
          ],
          if (photos.isNotEmpty) ...[
            const SizedBox(height: 10),
            SizedBox(
              height: 84,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final chemin in photos) _PhotoThumbnail(chemin: chemin),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _infoRow(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 16, color: darkBlue.withValues(alpha: 0.7)),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontSize: 13, color: darkBlue),
          ),
        ),
      ],
    );
  }
}

class _PhotoThumbnail extends StatefulWidget {
  const _PhotoThumbnail({required this.chemin});
  final String chemin;

  @override
  State<_PhotoThumbnail> createState() => _PhotoThumbnailState();
}

class _PhotoThumbnailState extends State<_PhotoThumbnail> {
  late final Future<String> _url = ReclamationService.urlPhoto(widget.chemin);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          width: 84,
          height: 84,
          child: FutureBuilder<String>(
            future: _url,
            builder: (contexte, snapshot) {
              if (snapshot.hasError) {
                return const ColoredBox(
                  color: Colors.black12,
                  child: Icon(Icons.broken_image_outlined),
                );
              }
              if (!snapshot.hasData) {
                return const Center(
                  child: CircularProgressIndicator(strokeWidth: 2),
                );
              }
              return Image.network(snapshot.data!, fit: BoxFit.cover);
            },
          ),
        ),
      ),
    );
  }
}