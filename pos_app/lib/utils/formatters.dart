import 'package:intl/intl.dart';

final _currencyFormat = NumberFormat.currency(
  locale: 'id_ID',
  symbol: 'Rp ',
  decimalDigits: 0,
);

String formatCurrency(num value) => _currencyFormat.format(value);

final _dateFormat = DateFormat('dd MMM yyyy, HH:mm', 'id_ID');

String formatDate(DateTime date) => _dateFormat.format(date);
