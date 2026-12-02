import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/insights/insight_widgets.dart';

void main() {
  testWidgets('a 24-hour axis puts each label where its hour is', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 480,
          child: MiniBars(
            values: List<double?>.filled(24, 1),
            color: Colors.blue,
            axis: const ['00', '06', '12', '18'],
          ),
        ),
      ),
    ));
    double x(String label) => tester.getTopLeft(find.text(label)).dx;
    expect(x('00'), 0);
    expect(x('06'), 120); // 6 hours of 24
    expect(x('12'), 240);
    expect(x('18'), 360);
  });
}
