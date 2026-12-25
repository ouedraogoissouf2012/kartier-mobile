import 'package:flutter_bloc/flutter_bloc.dart';

/// Exécute [action] et renvoie, dans l'ordre, tous les états émis par [cubit]
/// pendant celle-ci. Comparer la liste entière (et pas seulement une
/// sous-séquence) garantit qu'aucun état parasite n'est émis.
Future<List<S>> etatsEmisPendant<S>(
  BlocBase<S> cubit,
  Future<void> Function() action,
) async {
  final etats = <S>[];
  final abonnement = cubit.stream.listen(etats.add);
  try {
    await action();
    // Le flux d'un cubit livre ses états de façon asynchrone : on laisse la
    // file d'événements se vider avant de relever la liste.
    await Future<void>.delayed(Duration.zero);
  } finally {
    await abonnement.cancel();
  }
  return etats;
}
