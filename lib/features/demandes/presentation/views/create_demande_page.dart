import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../services/domain/entities/service_offert.dart';
import '../../domain/repositories/demande_repository.dart';
import '../../../../injection/injection.dart';

class CreateDemandePage extends StatefulWidget {
  final String? prestataireId;
  final String? prestataireNom;
  final CategorieService? categorieInitiale;

  const CreateDemandePage({
    super.key,
    this.prestataireId,
    this.prestataireNom,
    this.categorieInitiale,
  });

  @override
  State<CreateDemandePage> createState() => _CreateDemandePageState();
}

class _CreateDemandePageState extends State<CreateDemandePage> {
  final _formKey = GlobalKey<FormState>();
  final _titreCtrl    = TextEditingController();
  final _descCtrl     = TextEditingController();
  final _adresseCtrl  = TextEditingController();
  late CategorieService _categorie;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _categorie = widget.categorieInitiale ?? CategorieService.plomberie;
  }

  @override
  void dispose() {
    _titreCtrl.dispose();
    _descCtrl.dispose();
    _adresseCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);

    try {
      await getIt<DemandeRepository>().createDemande(
        prestataireId: widget.prestataireId,
        categorie:     _categorie,
        titre:         _titreCtrl.text.trim(),
        description:   _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim(),
        adresse:       _adresseCtrl.text.trim().isEmpty ? null : _adresseCtrl.text.trim(),
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Demande envoyée avec succès')),
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Erreur lors de l\'envoi de la demande'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.prestataireNom != null
              ? 'Demande à ${widget.prestataireNom}'
              : 'Nouvelle demande',
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.prestataireNom != null) ...[
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.person_outline),
                    title: Text(widget.prestataireNom!),
                    subtitle: const Text('Prestataire sélectionné'),
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // Catégorie
              DropdownButtonFormField<CategorieService>(
                initialValue: _categorie,
                decoration: const InputDecoration(
                  labelText: 'Type de service',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.category_outlined),
                ),
                items: CategorieService.values
                    .map((c) => DropdownMenuItem(value: c, child: Text(c.label)))
                    .toList(),
                onChanged: (v) => setState(() => _categorie = v!),
              ),
              const SizedBox(height: 16),

              // Titre
              TextFormField(
                controller: _titreCtrl,
                decoration: const InputDecoration(
                  labelText: 'Titre de la demande',
                  hintText: 'Ex: Réparation robinet qui fuit',
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                    (v == null || v.trim().length < 3) ? 'Titre trop court' : null,
              ),
              const SizedBox(height: 16),

              // Description
              TextFormField(
                controller: _descCtrl,
                decoration: const InputDecoration(
                  labelText: 'Description (optionnel)',
                  hintText: 'Décrivez votre problème en détail...',
                  border: OutlineInputBorder(),
                ),
                minLines: 3,
                maxLines: 6,
              ),
              const SizedBox(height: 16),

              // Adresse
              TextFormField(
                controller: _adresseCtrl,
                decoration: const InputDecoration(
                  labelText: 'Adresse d\'intervention (optionnel)',
                  hintText: 'Ex: Rue des Baobabs, Quartier Bastos',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.place_outlined),
                ),
              ),
              const SizedBox(height: 32),

              FilledButton.icon(
                onPressed: _loading ? null : _submit,
                icon: _loading
                    ? const SizedBox(
                        width: 18, height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.send_outlined),
                label: const Text('Envoyer la demande'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
