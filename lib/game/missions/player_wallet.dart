/// Immutable ledger entry recording a granted mission reward transaction.
class RewardTransaction {
  const RewardTransaction({
    required this.transactionId,
    required this.missionId,
    required this.amount,
    required this.worldGeneration,
  })  : assert(amount >= 0),
        assert(worldGeneration >= 1);

  final String transactionId;
  final String missionId;
  final int amount;
  final int worldGeneration;

  Map<String, dynamic> toJsonMap() => {
        'transaction_id': transactionId,
        'mission_id': missionId,
        'amount': amount,
        'world_generation': worldGeneration,
      };

  static RewardTransaction fromJsonMap(Map<String, dynamic> map) {
    final txId = map['transaction_id'];
    final missionId = map['mission_id'];
    final amount = map['amount'];
    final gen = map['world_generation'];
    if (txId is! String || txId.trim().isEmpty) {
      throw const FormatException('Missing or empty transaction_id.');
    }
    if (missionId is! String || missionId.trim().isEmpty) {
      throw const FormatException('Missing or empty transaction mission_id.');
    }
    if (amount is! int || amount < 0) {
      throw FormatException('Invalid transaction amount: $amount');
    }
    if (gen is! int || gen < 1) {
      throw FormatException('Invalid transaction world_generation: $gen');
    }
    return RewardTransaction(
      transactionId: txId.trim(),
      missionId: missionId.trim(),
      amount: amount,
      worldGeneration: gen,
    );
  }
}

/// Persistent duplication-safe player coin wallet backed by stable transaction IDs.
class PlayerWallet {
  PlayerWallet({
    int initialBalance = 0,
    Iterable<RewardTransaction> initialTransactions = const [],
  }) : assert(initialBalance >= 0) {
    _balance = initialBalance;
    for (final tx in initialTransactions) {
      _transactions[tx.transactionId] = tx;
    }
  }

  int _balance = 0;
  final Map<String, RewardTransaction> _transactions =
      <String, RewardTransaction>{};

  int get balance => _balance;
  List<RewardTransaction> get transactions =>
      List<RewardTransaction>.unmodifiable(_transactions.values);
  int get transactionCount => _transactions.length;

  static String firstCompletionTransactionId(String missionId) =>
      'first_complete:$missionId';

  static String rewardedAdBonusTransactionId(
    String missionId,
    int completionGeneration,
  ) =>
      'rewarded_ad_bonus:$missionId:$completionGeneration';

  bool hasTransaction(String transactionId) =>
      _transactions.containsKey(transactionId);

  bool hasClaimedMissionReward(String missionId) =>
      hasTransaction(firstCompletionTransactionId(missionId));

  /// Grants [amount] coins once for [transactionId].
  /// Returns `true` if newly granted, `false` if already claimed or invalid.
  bool grantReward({
    required String transactionId,
    required String missionId,
    required int amount,
    required int worldGeneration,
  }) {
    final safeId = transactionId.trim();
    if (safeId.isEmpty || amount <= 0 || worldGeneration < 1) {
      return false;
    }
    if (_transactions.containsKey(safeId)) {
      return false;
    }
    _transactions[safeId] = RewardTransaction(
      transactionId: safeId,
      missionId: missionId,
      amount: amount,
      worldGeneration: worldGeneration,
    );
    _balance += amount;
    return true;
  }

  /// Hydrates wallet state cleanly from verified persisted data.
  void restore({
    required int balance,
    required List<RewardTransaction> transactions,
  }) {
    if (balance < 0) {
      throw FormatException('Wallet balance cannot be negative: $balance');
    }
    _transactions.clear();
    int ledgerSum = 0;
    for (final tx in transactions) {
      if (_transactions.containsKey(tx.transactionId)) {
        throw FormatException('Duplicate transaction_id: ${tx.transactionId}');
      }
      _transactions[tx.transactionId] = tx;
      ledgerSum += tx.amount;
    }
    if (balance < ledgerSum) {
      throw FormatException(
        'Wallet balance ($balance) is less than verified transaction total ($ledgerSum).',
      );
    }
    _balance = balance;
  }

  void clear() {
    _balance = 0;
    _transactions.clear();
  }
}
