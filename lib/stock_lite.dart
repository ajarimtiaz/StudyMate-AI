import 'database_helper.dart';
import 'package:flutter/material.dart';
import 'dart:math';

class StockLite extends StatefulWidget {
  final VoidCallback onBack;

  const StockLite({super.key, required this.onBack});

  @override
  State<StockLite> createState() => _StockLiteState();
}

class _StockLiteState extends State<StockLite> {
  double cash =
  (DatabaseHelper.stock['cash'] as num).toDouble();

  int day = DatabaseHelper.stock['day'] as int;

  final Map<String, List<double>> prices = {
    'ENGRO': [300, 315, 297],
    'HBL': [150, 147, 159],
    'LUCK': [800, 840, 780],
    'OGDC': [120, 126, 132],
    'PSO': [250, 240, 270],
  };

  Map<String, int> shares = {
    for (final item in DatabaseHelper.stockHoldings)
      item['symbol'] as String: item['quantity'] as int,
  };

  Map<String, double> averageCosts = {
    for (final item in DatabaseHelper.stockHoldings)
      item['symbol'] as String:
      (item['average_cost'] as num).toDouble(),
  };

  List<String> history =
  List.of(DatabaseHelper.stockHistory);

  String money(double value) {
    return 'Rs. ${value.toStringAsFixed(2)}';
  }

  double price(String stock) {
    return prices[stock]![day];
  }

  int quantity(String stock) {
    return shares[stock] ?? 0;
  }

  double average(String stock) {
    return averageCosts[stock] ?? 0;
  }

  double get holdingsValue {
    double total = 0;

    for (String stock in prices.keys) {
      total += quantity(stock) * price(stock);
    }

    return total;
  }

  double get portfolioValue => cash + holdingsValue;

  Color changeColor(double value) {
    if (value > 0) return Colors.green;
    if (value < 0) return Colors.red;
    return Colors.grey;
  }

  void message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text)),
    );
  }

  double changePercent(String stock) {
    if (day == 0) return 0;

    double previous = prices[stock]![day - 1];

    return (price(stock) - previous) / previous * 100;
  }

  Future<int?> askQuantity(String title) async {
    String input = '';

    return showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Enter quantity',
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
                int.tryParse(input) ?? 0,
              );
            },
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
  }
  Future<void> saveData() async {
    await DatabaseHelper.saveStock(
      cash: cash,
      day: day,
      shares: shares,
      averageCosts: averageCosts,
      history: history,
    );
  }
  Future<void> trade(String stock, bool isBuy) async {
    int? qty = await askQuantity(
      '${isBuy ? "Buy" : "Sell"} $stock',
    );

    if (qty == null || !mounted) return;

    if (qty <= 0 || qty % 10 != 0) {
      message('Quantity must be a multiple of 10');
      return;
    }

    double currentPrice = price(stock);
    double tradeValue = currentPrice * qty;
    double commission = max(20.0, tradeValue * 0.0015);

    int oldQty = quantity(stock);
    double oldAverage = average(stock);

    if (isBuy) {
      double totalCost = tradeValue + commission;

      if (cash < totalCost) {
        message('Insufficient cash');
        return;
      }

      double cashAfter = cash - totalCost;

      double holdingsAfter = holdingsValue + tradeValue;

      double portfolioAfter = cashAfter + holdingsAfter;

      double stockValueAfter = (oldQty + qty) * currentPrice;

      if (stockValueAfter > portfolioAfter * 0.40) {
        message('Exceeds 40% limit for one stock');
        return;
      }

      double newAverage =
          (oldQty * oldAverage + qty * currentPrice) /
              (oldQty + qty);

      setState(() {
        cash = cashAfter;
        shares[stock] = oldQty + qty;
        averageCosts[stock] = newAverage;

        history.insert(
          0,
          'BUY $stock\n'
              'Quantity: $qty | Price: ${money(currentPrice)}\n'
              'Commission: ${money(commission)}',
        );
      });

      await saveData();

      if (!mounted) return;

      message('Buy successful');
    } else {
      if (qty > oldQty) {
        message('You only have $oldQty shares');
        return;
      }

      double realizedProfit =
          (currentPrice - oldAverage) * qty - commission;

      double tax = realizedProfit > 0
          ? realizedProfit * 0.15
          : 0;

      double received = tradeValue - commission - tax;

      setState(() {
        cash += received;
        shares[stock] = oldQty - qty;

        if (shares[stock] == 0) {
          shares.remove(stock);
          averageCosts.remove(stock);
        }

        history.insert(
          0,
          'SELL $stock\n'
              'Quantity: $qty | Price: ${money(currentPrice)}\n'
              'Commission: ${money(commission)}\n'
              'Realized P/L: ${money(realizedProfit)}\n'
              'Tax: ${money(tax)}',
        );
      });

      await saveData();

      if (!mounted) return;

      message('Sell successful');
    }
  }

  Widget marketScreen() {
    return Column(
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Day ${day + 1}',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                ElevatedButton(
                  onPressed: day < 2
                      ? () async {
                    setState(() => day++);
                    await saveData();
                  }
                      : null,
                  child: const Text('Next Day'),
                ),
              ],
            ),
          ),
        ),
        Text('Available Cash: ${money(cash)}'),
        Expanded(
          child: ListView(
            children: prices.keys.map((stock) {
              double change = changePercent(stock);

              return Card(
                margin: const EdgeInsets.all(8),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        stock,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text('Price: ${money(price(stock))}'),
                      Text(
                        'Change: ${change.toStringAsFixed(2)}%',
                        style: TextStyle(
                          color: changeColor(change),
                        ),
                      ),
                      Row(
                        children: [
                          ElevatedButton(
                            onPressed: () => trade(stock, true),
                            child: const Text('Buy'),
                          ),
                          const SizedBox(width: 12),
                          ElevatedButton(
                            onPressed: () => trade(stock, false),
                            child: const Text('Sell'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget portfolioScreen() {
    double overallReturn =
        (portfolioValue - 100000) / 100000 * 100;

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          color: Colors.blue.shade50,
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Cash: ${money(cash)}'),
                Text('Holdings Value: ${money(holdingsValue)}'),
                Text(
                  'Total Portfolio: ${money(portfolioValue)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
                Text(
                  'Overall Return: '
                      '${overallReturn.toStringAsFixed(2)}%',
                  style: TextStyle(
                    color: changeColor(overallReturn),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (shares.isEmpty)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Text('No holdings yet'),
            ),
          ),
        ...shares.keys.map((stock) {
          int qty = quantity(stock);
          double avg = average(stock);
          double current = price(stock);
          double value = qty * current;
          double profit = (current - avg) * qty;
          double profitPercent = (current - avg) / avg * 100;

          return Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    stock,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text('Quantity: $qty'),
                  Text('Average Cost: ${money(avg)}'),
                  Text('Current Price: ${money(current)}'),
                  Text('Market Value: ${money(value)}'),
                  Text(
                    'Unrealized P/L: ${money(profit)} '
                        '(${profitPercent.toStringAsFixed(2)}%)',
                    style: TextStyle(
                      color: changeColor(profit),
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget historyScreen() {
    if (history.isEmpty) {
      return const Center(
        child: Text('No trades yet'),
      );
    }

    return ListView.builder(
      itemCount: history.length,
      itemBuilder: (context, index) {
        return Card(
          margin: const EdgeInsets.all(8),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              history[index],
              style: TextStyle(
                color: history[index].startsWith('BUY')
                    ? Colors.blue
                    : Colors.deepOrange,
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('StockLite'),
          backgroundColor: Colors.green.shade100,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: widget.onBack,
          ),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Market'),
              Tab(text: 'Portfolio'),
              Tab(text: 'Trade History'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            marketScreen(),
            portfolioScreen(),
            historyScreen(),
          ],
        ),
      ),
    );
  }
}
