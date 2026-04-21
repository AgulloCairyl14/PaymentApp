import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../config/stripe_config.dart';

class CheckoutPage extends StatefulWidget {
  final String productName;
  final double price;
  final int quantity;

  const CheckoutPage({
    super.key,
    required this.productName,
    required this.price,
    required this.quantity,
  });

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  final _cardNumberController = TextEditingController();
  final _expMonthController = TextEditingController();
  final _expYearController = TextEditingController();
  final _cvcController = TextEditingController();
  bool _isLoading = false;

  double get _totalAmount => widget.price * widget.quantity;

  void _handlePayment() async {
    // Basic Validation
    if (_cardNumberController.text.isEmpty ||
        _expMonthController.text.isEmpty ||
        _expYearController.text.isEmpty ||
        _cvcController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill in all card details')),
      );
      return;
    }

    setState(() => _isLoading = true);

    final result = await StripeServices.processPayment(
      amount: _totalAmount,
      cardNumber: _cardNumberController.text,
      expMonth: _expMonthController.text,
      expYear: _expYearController.text,
      cvc: _cvcController.text,
    );

    // Check if the widget is still in the tree before updating UI
    if (!mounted) return;
    setState(() => _isLoading = false);

    if (result['success']) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) =>
            AlertDialog(
              title: const Text('Payment Successful'),
              content: Text('Successfully paid ₱${_totalAmount.toStringAsFixed(
                  2)} for ${widget.productName}.'),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.pop(ctx); // Close dialog
                    Navigator.pop(context); // Return to Product Page
                  },
                  child: const Text('OK'),
                ),
              ],
            ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result['error'] ?? 'Payment failed'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  void dispose() {
    _cardNumberController.dispose();
    _expMonthController.dispose();
    _expYearController.dispose();
    _cvcController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Order Summary
            Card(
              elevation: 4,
              child: ListTile(
                title: Text(widget.productName,
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text('Quantity: ${widget.quantity}'),
                trailing: Text('₱${_totalAmount.toStringAsFixed(2)}',
                    style: const TextStyle(fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.greenAccent)),
              ),
            ),
            const SizedBox(height: 30),
            const Text("Card Information",
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),

            // Card Number
            TextField(
              controller: _cardNumberController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Card Number',
                hintText: 'xxxx xxxx xxxx xxxx',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 15),

            // MM / YYYY / CVC Row
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _expMonthController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                        labelText: 'MM', border: OutlineInputBorder()),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _expYearController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                        labelText: 'YYYY', border: OutlineInputBorder()),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _cvcController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                        labelText: 'CVC', border: OutlineInputBorder()),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 40),

            // Pay Button
            _isLoading
                ? const Center(child: CircularProgressIndicator())
                : ElevatedButton(
              onPressed: _handlePayment,
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
                backgroundColor: Colors.deepPurple,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
              ),
              child: Text('Pay ₱${_totalAmount.toStringAsFixed(2)}',
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }
}

class StripeServices {
  static const Map<String, String> _testTokens = {
    '5444444555785124': 'tok_visa',
    '4242424242424242': 'tok_visa',
  };

  static Future<Map<String, dynamic>> processPayment({
    required double amount,
    required String cardNumber,
    required String expMonth,
    required String expYear,
    required String cvc,
  }) async {
    try {
      final amountInCentavos = (amount * 100).round().toString();
      final cleanCard = cardNumber.replaceAll(' ', '');
      final token = _testTokens[cleanCard];

      if (token == null) {
        return {
          'success': false,
          'error': 'Invalid test card number. Use 4242...4242'
        };
      }

      final response = await http.post(
        Uri.parse('${StripeConfig.apiUrl}/payment_intents'),
        headers: {
          'Authorization': 'Bearer ${StripeConfig.secretKey}',
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'amount': amountInCentavos,
          'currency': 'php',
          'payment_method_data[type]': 'card',
          'payment_method_data[card][token]': token,
          'confirm': 'true',
          'return_url': 'https://example.com/return',
        },
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 200 && data['status'] == 'succeeded') {
        return {'success': true};
      } else {
        return {
          'success': false,
          'error': data['error'] != null
              ? data['error']['message']
              : 'Payment failed'
        };
      }
    } catch (e) {
      return {'success': false, 'error': 'Connection Error: ${e.toString()}'};
    }
  }
}