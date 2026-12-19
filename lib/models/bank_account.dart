class BankAccount {
  final String id;
  final String bankName;
  final String accountHolder;
  final String accountNumber;

  const BankAccount({
    required this.id,
    required this.bankName,
    required this.accountHolder,
    required this.accountNumber,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'bank_name': bankName,
        'account_holder': accountHolder,
        'account_number': accountNumber,
      };

  factory BankAccount.fromMap(Map<String, dynamic> map) => BankAccount(
        id: map['id'] as String,
        bankName: map['bank_name'] as String,
        accountHolder: map['account_holder'] as String,
        accountNumber: map['account_number'] as String,
      );

  String get label => '$bankName • $accountNumber ($accountHolder)';
}
