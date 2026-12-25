import '../utils/money.dart';

class GoalModel {
  final DateTime? deadline;
  final bool archived;
  final double? initialSaved;
  String get progressLabel => isCompleted
      ? '100 %'
      : progressPercent > 0 && progressPercent < .01
          ? '<1 %'
          : '${cents(targetAmount) > 0 ? cents(savedAmount) * 100 ~/ cents(targetAmount) : 0} %';
  double? monthlyPlan(DateTime today, {bool wholeUnits = false}) {
    final end = deadline;
    if (end == null ||
        isCompleted ||
        end.isBefore(DateTime(today.year, today.month, today.day))) return null;
    final months = (end.year - today.year) * 12 + end.month - today.month + 1;
    final plan = units((cents(remaining) + months - 1) ~/ months);
    return wholeUnits
        ? plan.ceilToDouble().clamp(0.0, remaining).toDouble()
        : plan;
  }

  final String id;
  final String userId;
  final String title;
  final double targetAmount; // Precio total de la meta
  final double savedAmount; // Cuánto se ha ahorrado hasta ahora
  final String? imageUrl; // URL de imagen de la meta (opcional)
  final String? note;
  final DateTime createdAt;

  GoalModel({
    required this.id,
    this.initialSaved,
    this.deadline,
    this.archived = false,
    required this.userId,
    required this.title,
    required this.targetAmount,
    required this.savedAmount,
    this.imageUrl,
    this.note,
    required this.createdAt,
  });

  double get progressPercent =>
      targetAmount > 0 ? (savedAmount / targetAmount).clamp(0.0, 1.0) : 0.0;

  bool get isCompleted =>
      targetAmount > 0 && cents(savedAmount) >= cents(targetAmount);

  double get remaining => units(cents(targetAmount) - cents(savedAmount))
      .clamp(0.0, double.infinity);

  factory GoalModel.fromMap(Map<String, dynamic> map, String id) {
    return GoalModel(
      id: id,
      archived: map["archived"] == true,
      deadline: DateTime.tryParse(map["deadline"]?.toString() ?? ""),
      initialSaved: (map['initialSaved'] as num?)?.toDouble(),
      userId: map['userId'] ?? '',
      title: map['title'] ?? '',
      targetAmount: (map['targetAmount'] ?? 0).toDouble(),
      savedAmount: (map['savedAmount'] ?? 0).toDouble(),
      imageUrl: map['imageUrl'],
      note: map['note'],
      createdAt: DateTime.parse(map['createdAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      if (deadline != null) 'deadline': deadline!.toIso8601String(),
      if (archived) 'archived': true,
      'title': title,
      'targetAmount': targetAmount,
      'savedAmount': savedAmount,
      'imageUrl': imageUrl,
      'note': note,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  GoalModel copyWith({
    String? id,
    String? userId,
    String? title,
    double? targetAmount,
    double? savedAmount,
    String? imageUrl,
    bool removeImage = false,
    String? note,
    bool clearNote = false,
    DateTime? deadline,
    bool clearDeadline = false,
    DateTime? createdAt,
  }) {
    return GoalModel(
      id: id ?? this.id,
      initialSaved: initialSaved,
      archived: archived,
      deadline: clearDeadline ? null : deadline ?? this.deadline,
      userId: userId ?? this.userId,
      title: title ?? this.title,
      targetAmount: targetAmount ?? this.targetAmount,
      savedAmount: savedAmount ?? this.savedAmount,
      imageUrl: removeImage ? null : (imageUrl ?? this.imageUrl),
      note: clearNote ? null : note ?? this.note,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
