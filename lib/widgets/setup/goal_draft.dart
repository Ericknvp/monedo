import '../../utils/currency_formatter.dart';
import '../../models/goal.dart';

class SetupGoalDraft {
  String title = '', target = '', saved = '';
  double? get amount => CurrencyFormatter.parse(target);
  double? get initial =>
      saved.trim().isEmpty ? 0 : CurrencyFormatter.parse(saved);
  bool get valid =>
      title.trim().isNotEmpty &&
      amount != null &&
      amount! > 0 &&
      initial != null &&
      initial! >= 0 &&
      initial! <= amount!;
  double get progress => valid ? initial! / amount! : 0;
  GoalModel create(String uid) => GoalModel(
      id: '',
      userId: uid,
      title: title.trim(),
      targetAmount: amount!,
      savedAmount: initial!,
      createdAt: DateTime.now());
  void changeCurrency(Currency next) {
    if (amount != null) {
      target = CurrencyFormatter.formatNumber(amount!, currency: next);
    }
    if (saved.isNotEmpty && initial != null) {
      saved = CurrencyFormatter.formatNumber(initial!, currency: next);
    }
  }
}
