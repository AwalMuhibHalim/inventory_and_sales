class GoogleSheetsSettings {
  final bool enabled;
  final String webhookUrl;
  final String secretToken;
  final String productsSheetName;
  final String transactionsSheetName;
  final String itemsSheetName;
  final bool autoSync;
  final DateTime? lastSyncAt;
  final String? lastSyncStatus;

  const GoogleSheetsSettings({
    this.enabled = false,
    this.webhookUrl = '',
    this.secretToken = '',
    this.productsSheetName = 'Products',
    this.transactionsSheetName = 'Transactions',
    this.itemsSheetName = 'TransactionItems',
    this.autoSync = true,
    this.lastSyncAt,
    this.lastSyncStatus,
  });

  bool get isConfigured => enabled && webhookUrl.trim().isNotEmpty;

  GoogleSheetsSettings copyWith({
    bool? enabled,
    String? webhookUrl,
    String? secretToken,
    String? productsSheetName,
    String? transactionsSheetName,
    String? itemsSheetName,
    bool? autoSync,
    DateTime? lastSyncAt,
    String? lastSyncStatus,
    bool clearLastSyncStatus = false,
  }) {
    return GoogleSheetsSettings(
      enabled: enabled ?? this.enabled,
      webhookUrl: webhookUrl ?? this.webhookUrl,
      secretToken: secretToken ?? this.secretToken,
      productsSheetName: productsSheetName ?? this.productsSheetName,
      transactionsSheetName: transactionsSheetName ?? this.transactionsSheetName,
      itemsSheetName: itemsSheetName ?? this.itemsSheetName,
      autoSync: autoSync ?? this.autoSync,
      lastSyncAt: lastSyncAt ?? this.lastSyncAt,
      lastSyncStatus: clearLastSyncStatus ? null : (lastSyncStatus ?? this.lastSyncStatus),
    );
  }
}
