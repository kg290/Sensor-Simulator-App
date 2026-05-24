import 'package:flutter_test/flutter_test.dart';

import 'package:edi_sensor_app/main.dart';

void main() {
  testWidgets('renders EDI sensor simulator shell', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());

    expect(find.text('EDI Sensor Simulator'), findsOneWidget);
    expect(find.text('Connection'), findsOneWidget);
    expect(find.text('Active Sensor'), findsOneWidget);
  });
}
