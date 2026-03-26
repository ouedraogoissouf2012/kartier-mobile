class NotificationModel {
  final String id;
  final String titre;
  final String message;
  final bool lue;
  final DateTime createdAt;

  const NotificationModel({
    required this.id,
    required this.titre,
    required this.message,
    required this.lue,
    required this.createdAt,
  });

  factory NotificationModel.fromJson(Map<String, dynamic> json) {
    return NotificationModel(
      id: json['id'] as String,
      titre: json['titre'] as String,
      message: json['message'] as String,
      lue: json['lue'] as bool? ?? false,
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }
}
