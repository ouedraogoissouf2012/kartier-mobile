/// Un identifiant de conversation est un UUID attribué par le serveur (`@PathVariable UUID` du
/// backend, `gen_random_uuid()` en base), sous sa forme canonique : 8-4-4-4-12 chiffres
/// hexadécimaux.
///
/// Seul un tel identifiant ouvre la page d'une conversation : un segment littéral d'adresse
/// (l'ancienne route « /chat/new », que « /chat/:conversationId » masquait, #21) n'est jamais pris
/// pour l'identifiant d'une conversation.
bool estIdentifiantConversation(String valeur) => _uuidCanonique.hasMatch(valeur);

final _uuidCanonique = RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$');
