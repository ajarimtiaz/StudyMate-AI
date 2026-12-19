
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  static late Database db;

  static late Map<String, dynamic> wallet;
  static late Map<String, dynamic> stock;

  static List<Map<String, dynamic>> walletHistory = [];
  static List<Map<String, dynamic>> stockHoldings = [];
  static List<String> stockHistory = [];

  // Initialize database
  static Future<void> init() async {
    String databasePath = await getDatabasesPath();

    db = await openDatabase(
      join(databasePath, 'logic_lab_016.db'),
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE wallet_state (
            id INTEGER PRIMARY KEY,
            balance REAL NOT NULL,
            withdrawn_today REAL NOT NULL,
            withdrawal_count INTEGER NOT NULL,
            wrong_pins INTEGER NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE wallet_history (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            type TEXT NOT NULL,
            amount REAL NOT NULL,
            fee REAL NOT NULL,
            balance REAL NOT NULL,
            beneficiary TEXT
          )
        ''');

        await db.execute('''
          CREATE TABLE stock_state (
            id INTEGER PRIMARY KEY,
            cash REAL NOT NULL,
            day INTEGER NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE stock_holdings (
            symbol TEXT PRIMARY KEY,
            quantity INTEGER NOT NULL,
            average_cost REAL NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE stock_history (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            description TEXT NOT NULL
          )
        ''');

        // Initial wallet balance
        await db.insert('wallet_state', {
          'id': 1,
          'balance': 20000.0,
          'withdrawn_today': 0.0,
          'withdrawal_count': 0,
          'wrong_pins': 0,
        });

        // Initial stock cash
        await db.insert('stock_state', {
          'id': 1,
          'cash': 100000.0,
          'day': 0,
        });
      },
    );

    await loadData();
  }

  // Read saved data from SQLite
  static Future<void> loadData() async {
    wallet = (await db.query('wallet_state')).first;

    stock = (await db.query('stock_state')).first;

    walletHistory = (await db.query(
      'wallet_history',
      orderBy: 'id DESC',
    )).map((row) => Map<String, dynamic>.from(row)).toList();

    stockHoldings = (await db.query(
      'stock_holdings',
    )).map((row) => Map<String, dynamic>.from(row)).toList();

    stockHistory = (await db.query(
      'stock_history',
      orderBy: 'id DESC',
    )).map((row) => row['description'] as String).toList();
  }

  // Save wallet state and history
  static Future<void> saveWallet({
    required double balance,
    required double withdrawnToday,
    required int withdrawalCount,
    required int wrongPins,
    required List<Map<String, dynamic>> history,
  }) async {
    final records = history.reversed.map((item) {
      return <String, dynamic>{
        'type': item['type'],
        'amount': item['amount'],
        'fee': item['fee'],
        'balance': item['balance'],
        'beneficiary': item['beneficiary'],
      };
    }).toList();

    await db.transaction((txn) async {
      await txn.update(
        'wallet_state',
        {
          'balance': balance,
          'withdrawn_today': withdrawnToday,
          'withdrawal_count': withdrawalCount,
          'wrong_pins': wrongPins,
        },
        where: 'id = ?',
        whereArgs: [1],
      );

      await txn.delete('wallet_history');

      for (final item in records) {
        await txn.insert('wallet_history', item);
      }
    });
  }

  // Save stock state, holdings and history
  static Future<void> saveStock({
    required double cash,
    required int day,
    required Map<String, int> shares,
    required Map<String, double> averageCosts,
    required List<String> history,
  }) async {
    final holdings = shares.entries.map((entry) {
      return <String, dynamic>{
        'symbol': entry.key,
        'quantity': entry.value,
        'average_cost': averageCosts[entry.key] ?? 0.0,
      };
    }).toList();

    final records = history.reversed.toList();

    await db.transaction((txn) async {
      await txn.update(
        'stock_state',
        {
          'cash': cash,
          'day': day,
        },
        where: 'id = ?',
        whereArgs: [1],
      );

      await txn.delete('stock_holdings');

      for (final holding in holdings) {
        await txn.insert('stock_holdings', holding);
      }

      await txn.delete('stock_history');

      for (final description in records) {
        await txn.insert('stock_history', {
          'description': description,
        });
      }
    });
  }
}
