import '../../utils/currency_formatter.dart';

List<Currency> findCurrencies(String text) {
  String fold(String s) => s
      .toLowerCase()
      .replaceAll('ó', 'o')
      .replaceAll('ñ', 'n')
      .replaceAll('í', 'i')
      .replaceAll('á', 'a')
      .replaceAll('é', 'e')
      .replaceAll('ú', 'u');
  return kCurrencies
      .where((c) => fold('${c.code} ${c.name}').contains(fold(text.trim())))
      .toList();
}
