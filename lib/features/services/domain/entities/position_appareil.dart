import 'package:equatable/equatable.dart';

/// Position de l'appareil, autour de laquelle chercher des services.
class PositionAppareil extends Equatable {
  const PositionAppareil({required this.latitude, required this.longitude});

  /// En degrés décimaux (WGS 84).
  final double latitude;

  /// En degrés décimaux (WGS 84).
  final double longitude;

  @override
  List<Object?> get props => [latitude, longitude];
}
