import 'database_helper.dart';
import 'package:flutter/material.dart';

class BankEase extends StatefulWidget {
  final VoidCallback onBack;

  const BankEase({super.key, required this.onBack});

  @override
  State<BankEase> createState() => _BankEaseState();
}

class _BankEaseState extends State<BankEase> {
  String name = 'Your Name';

  double balance =
  (DatabaseHelper.wallet['balance'] as num).toDouble();

  double withdrawnToday =
  (DatabaseHelper.wallet['withdrawn_today'] as num).toDouble();

  int withdrawalCount =
  DatabaseHelper.wallet['withdrawal_count'] as int;

  int wrongPins =
  DatabaseHelper.wallet['wrong_pins'] as int;

  final double dailyLimit = 25000;
  final double minimumBalance = 1000;

  String filter = 'All';

  List<Map<String, dynamic>> history =
  List.of(DatabaseHelper.walletHistory);

  void message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text)),
    );
  }

  String money(double amount) {
    return 'Rs. ${amount.toStringAsFixed(2)}';
  }

  void record(String type, double amount, double fee) {
    history.insert(0, {
      'type': type,
      'amount': amount,
      'fee': fee,
      'balance': balance,
    });
  }

  Future<double?> askAmount(String title) async {
    String input = '';

    return showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(
          keyboardType: const TextInputType.numberWithOptions(
            decimal: true,
          ),
          decoration: const InputDecoration(
            labelText: 'Enter amount',
          ),
          onChanged: (value) => input = value,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(
                context,
                double.tryParse(input) ?? 0.0,
              );
            },
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
  }
  Future<void> saveData() async {
    await DatabaseHelper.saveWallet(
      balance: balance,
      withdrawnToday: withdrawnToday,
      withdrawalCount: withdrawalCount,
      wrongPins: wrongPins,
      history: history,
    );
  }
  Future<void> deposit() async {
    double? amount = await askAmount('Deposit');

    if (amount == null || !mounted) return;

    if (!amount.isFinite || amount < 100 || amount > 50000) {
      message('Deposit must be between Rs. 100 and Rs. 50,000');
      return;
    }

    setState(() {
      balance += amount;
      record('Deposit', amount, 0);
    });

    await saveData();

    if (!mounted) return;

    message('Deposit successful');
  }

  Future<void> withdraw() async {
    double? amount = await askAmount('Withdraw');

    if (amount == null || !mounted) return;

    if (!amount.isFinite || amount <= 0 || amount % 500 != 0) {
      message('Amount must be a multiple of 500');
      return;
    }

    if (withdrawnToday + amount > dailyLimit) {
      message('Daily limit of Rs. 25,000 exceeded');
      return;
    }

    double fee = withdrawalCount < 3 ? 0 : 50;

    if (balance - amount - fee < minimumBalance) {
      message(
        'Insufficient balance (minimum Rs. 1,000 must remain)',
      );
      return;
    }

    setState(() {
      balance -= amount + fee;
      withdrawnToday += amount;
      withdrawalCount++;
      record('Withdrawal', amount, fee);
    });

    await saveData();

    if (!mounted) return;

    message('Withdrawal successful');
  }

  Future<void> transfer() async {
    if (wrongPins >= 3) {
      message('Transfers blocked: too many wrong PIN attempts');
      return;
    }

    String beneficiary = 'Ali (PK-1001)';
    String input = '';

    double? amount = await showDialog<double>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, updateDialog) {
          return AlertDialog(
            title: const Text('Transfer'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButton<String>(
                  isExpanded: true,
                  value: beneficiary,
                  items: [
                    'Ali (PK-1001)',
                    'Sara (PK-1002)',
                    'Ahmed (PK-1003)',
                  ].map((person) {
                    return DropdownMenuItem(
                      value: person,
                      child: Text(person),
                    );
                  }).toList(),
                  onChanged: (value) {
                    updateDialog(() {
                      beneficiary = value!;
                    });
                  },
                ),
                TextField(
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Transfer amount',
                  ),
                  onChanged: (value) => input = value,
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(
                    context,
                    double.tryParse(input) ?? 0.0,
                  );
                },
                child: const Text('Continue'),
              ),
            ],
          );
        },
      ),
    );

    if (amount == null || !mounted) return;

    if (!amount.isFinite || amount <= 0) {
      message('Enter a valid amount');
      return;
    }

    double fee = amount * 0.01;

    if (fee < 10) fee = 10;
    if (fee > 200) fee = 200;

    if (balance - amount - fee < minimumBalance) {
      message(
        'Insufficient balance (minimum Rs. 1,000 must remain)',
      );
      return;
    }

    if (amount > 10000) {
      String enteredPin = '';

      String? pin = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Enter PIN'),
          content: TextField(
            keyboardType: TextInputType.number,
            obscureText: true,
            maxLength: 4,
            onChanged: (value) => enteredPin = value,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context, enteredPin);
              },
              child: const Text('Confirm'),
            ),
          ],
        ),
      );

      if (pin == null || !mounted) return;

      if (pin != '1234') {
        setState(() => wrongPins++);
        await saveData();

        if (!mounted) return;
        if (wrongPins >= 3) {
          message('Transfers blocked: too many wrong PIN attempts');
        } else {
          message('Wrong PIN (${3 - wrongPins} attempts left)');
        }

        return;
      }
    }

    setState(() {
      balance -= amount + fee;
      record('Transfer', amount, fee);
      history.first['beneficiary'] = beneficiary;
    });

    await saveData();

    if (!mounted) return;

    message('Transfer successful');
  }

  @override
  Widget build(BuildContext context) {
    Map<String, String> filterTypes = {
      'Deposits': 'Deposit',
      'Withdrawals': 'Withdrawal',
      'Transfers': 'Transfer',
    };

    final filteredHistory = history.where((item) {
      return filter == 'All' ||
          item['type'] == filterTypes[filter];
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('BankEase'),
        backgroundColor: Colors.blue.shade100,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: widget.onBack,
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Card(
              color: Colors.blue.shade50,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Account Holder: Ajar'),
                    const SizedBox(height: 10),
                    Text(
                      money(balance),
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Text('Current Balance'),
                    const SizedBox(height: 10),
                    Text(
                      'Withdrawn Today: ${money(withdrawnToday)}',
                    ),
                    Text(
                      'Remaining Limit: '
                          '${money(dailyLimit - withdrawnToday)}',
                    ),
                  ],
                ),
              ),
            ),
            Wrap(
              spacing: 6,
              children: [
                ElevatedButton(
                  onPressed: deposit,
                  child: const Text('Deposit'),
                ),
                ElevatedButton(
                  onPressed: withdraw,
                  child: const Text('Withdraw'),
                ),
                ElevatedButton(
                  onPressed: transfer,
                  child: const Text('Transfer'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              'Transaction History',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  'All',
                  'Deposits',
                  'Withdrawals',
                  'Transfers',
                ].map((item) {
                  return Padding(
                    padding: const EdgeInsets.all(3),
                    child: FilterChip(
                      label: Text(item),
                      selected: filter == item,
                      onSelected: (_) {
                        setState(() => filter = item);
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: filteredHistory.length,
                itemBuilder: (context, index) {
                  final item = filteredHistory[index];
                  bool credit = item['type'] == 'Deposit';

                  return Card(
                    child: ListTile(
                      title: Text(
                        '${item['type']}: '
                            '${money(item['amount'])}',
                        style: TextStyle(
                          color: credit ? Colors.green : Colors.red,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      subtitle: Text(
                        '${item['beneficiary'] == null ? '' : "${item['beneficiary']}\n"}'
                            'Fee: ${money(item['fee'])}\n'
                            'Balance After: ${money(item['balance'])}',
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}