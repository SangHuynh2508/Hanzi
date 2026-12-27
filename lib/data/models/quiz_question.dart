import 'package:equatable/equatable.dart';

import '../repositories/card_repository.dart';

/// A 4-option question about [card]: meanings (Trắc nghiệm) or words (Nghe).
class QuizQuestion extends Equatable {
  const QuizQuestion({
    required this.card,
    required this.options,
    required this.correctIndex,
  });

  final CardItem card;
  final List<String> options;
  final int correctIndex;

  @override
  List<Object?> get props => [card, options, correctIndex];
}
