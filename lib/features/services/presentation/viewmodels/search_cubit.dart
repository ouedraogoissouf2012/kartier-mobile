import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import '../../../../core/error/failures.dart';
import '../../domain/entities/position_appareil.dart';
import '../../domain/entities/service_offert.dart';
import '../../domain/services/localisation_appareil.dart';
import '../../domain/usecases/search_services_usecase.dart';

// --- State ---
abstract class SearchState extends Equatable {
  @override
  List<Object?> get props => [];
}

class SearchInitial extends SearchState {}

class SearchLocating extends SearchState {}

class SearchLoading extends SearchState {
  final PositionAppareil position;
  SearchLoading(this.position);
  @override List<Object?> get props => [position];
}

class SearchSuccess extends SearchState {
  /// Dans l'ordre exact du serveur, du plus pertinent au moins pertinent (#17) : jamais retrié.
  final List<ServiceOffert> services;
  final PositionAppareil position;
  final CategorieService? categorieFiltre;

  SearchSuccess({
    required this.services,
    required this.position,
    this.categorieFiltre,
  });

  @override
  List<Object?> get props => [services, position, categorieFiltre];
}

class SearchError extends SearchState {
  final String message;
  SearchError(this.message);
  @override List<Object?> get props => [message];
}

// --- Cubit ---
class SearchCubit extends Cubit<SearchState> {
  final SearchServicesUseCase _searchUseCase;
  final LocalisationAppareil _localisation;

  /// Numéro de la dernière recherche lancée : seule sa réponse est affichée. Une réponse tardive
  /// (filtre lent puis « Ma position ») n'écrase jamais des résultats plus récents.
  int _derniereRecherche = 0;

  SearchCubit(this._searchUseCase, this._localisation) : super(SearchInitial());

  static const messagePositionIndisponible = 'Impossible de récupérer votre position';
  static const messageEchecRecherche = 'Erreur lors de la recherche';

  Future<void> locateAndSearch({CategorieService? categorie}) async {
    final recherche = ++_derniereRecherche;
    emit(SearchLocating());

    final PositionAppareil position;
    try {
      position = await _localisation.positionActuelle();
    } catch (erreur, pile) {
      if (_depassee(recherche)) return;
      // Un refus de localisation est attendu ; toute autre erreur est une anomalie, signalée à
      // l'observateur des blocs. L'écran reste présentable dans les deux cas.
      if (erreur is! EchecLocalisation) addError(erreur, pile);
      emit(SearchError(messagePositionIndisponible));
      return;
    }
    if (_depassee(recherche)) return;
    await _search(recherche, position, categorie);
  }

  Future<void> filterByCategorie(CategorieService? categorie) async {
    final current = state;
    if (current is! SearchSuccess) return;

    final recherche = ++_derniereRecherche;
    emit(SearchLoading(current.position));
    await _search(recherche, current.position, categorie);
  }

  Future<void> _search(int recherche, PositionAppareil position, CategorieService? categorie) async {
    try {
      final results = await _searchUseCase.execute(
        latitude: position.latitude,
        longitude: position.longitude,
        categorie: categorie,
      );
      if (_depassee(recherche)) return;
      emit(SearchSuccess(
        services: results,
        position: position,
        categorieFiltre: categorie,
      ));
    } catch (erreur, pile) {
      if (_depassee(recherche)) return;
      if (erreur is! Failure) addError(erreur, pile);
      emit(SearchError(messageEchecRecherche));
    }
  }

  /// La page est fermée, ou une recherche plus récente a été lancée depuis [recherche].
  bool _depassee(int recherche) => isClosed || recherche != _derniereRecherche;
}
