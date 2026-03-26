import 'package:equatable/equatable.dart';

abstract class Failure extends Equatable {
  final String message;
  const Failure(this.message);

  @override
  List<Object> get props => [message];
}

class ServerFailure extends Failure {
  const ServerFailure(super.message);
}

class NetworkFailure extends Failure {
  const NetworkFailure() : super('Pas de connexion internet');
}

class UnauthorizedFailure extends Failure {
  const UnauthorizedFailure() : super('Session expirée. Veuillez vous reconnecter.');
}

class NotFoundFailure extends Failure {
  const NotFoundFailure(super.message);
}
