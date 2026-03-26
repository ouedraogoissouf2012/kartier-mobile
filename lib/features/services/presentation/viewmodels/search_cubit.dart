import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:geolocator/geolocator.dart';
import '../../domain/entities/service_offert.dart';
import '../../domain/usecases/search_services_usecase.dart';

// --- State ---
abstract class SearchState extends Equatable {
  @override
  List<Object?> get props => [];
}

class SearchInitial extends SearchState {}

class SearchLocating extends SearchState {}

class SearchLoading extends SearchState {
  final Position position;
  SearchLoading(this.position);
  @override List<Object?> get props => [position];
}

class SearchSuccess extends SearchState {
  final List<ServiceOffert> services;
  final Position position;
  final CategorieService? categorieFiltre;

  SearchSuccess({
    required this.services,
    required this.position,
    this.categorieFiltre,
  });

  @override
  List<Object?> get props => [services.length, position, categorieFiltre];
}

class SearchError extends SearchState {
  final String message;
  SearchError(this.message);
  @override List<Object?> get props => [message];
}

// --- Cubit ---
class SearchCubit extends Cubit<SearchState> {
  final SearchServicesUseCase _searchUseCase;

  SearchCubit(this._searchUseCase) : super(SearchInitial());

  Future<void> locateAndSearch({CategorieService? categorie}) async {
    emit(SearchLocating());

    try {
      final position = await _getCurrentPosition();
      await _search(position, categorie);
    } catch (e) {
      emit(SearchError('Impossible de récupérer votre position'));
    }
  }

  Future<void> filterByCategorie(CategorieService? categorie) async {
    final current = state;
    if (current is! SearchSuccess) return;

    emit(SearchLoading(current.position));
    await _search(current.position, categorie);
  }

  Future<void> _search(Position position, CategorieService? categorie) async {
    try {
      final results = await _searchUseCase.execute(
        latitude: position.latitude,
        longitude: position.longitude,
        categorie: categorie,
      );
      emit(SearchSuccess(
        services: results,
        position: position,
        categorieFiltre: categorie,
      ));
    } catch (e) {
      emit(SearchError('Erreur lors de la recherche'));
    }
  }

  Future<Position> _getCurrentPosition() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) throw Exception('GPS désactivé');

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.deniedForever) {
      throw Exception('Permission GPS refusée définitivement. Activez-la dans les paramètres.');
    }
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw Exception('Permission GPS refusée');
      }
    }

    return Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
      timeLimit: const Duration(seconds: 10),
    );
  }
}
