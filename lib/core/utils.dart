/// دوال مساعدة مستقلة لتحليل وتنسيق المبالغ المالية (بدون اعتمادات خارجية).

/// يقبل الأرقام العربية (٠-٩) والإنجليزية، ويتجاهل فواصل الآلاف.
double? parseAmount(String s) {
  const ar = '٠١٢٣٤٥٦٧٨٩';
  final b = StringBuffer();
  for (final ch in s.trim().runes.map(String.fromCharCode)) {
    final i = ar.indexOf(ch);
    if (i >= 0) {
      b.write(i);
    } else if (ch == ',' || ch == '،') {
      continue;
    } else if (ch == '٫') {
      b.write('.');
    } else {
      b.write(ch);
    }
  }
  return double.tryParse(b.toString());
}

/// تنسيق المبلغ بصيغة #,##0.## بدون الحاجة لمكتبة intl.
String fmtMoney(num v) {
  final neg = v < 0;
  final abs = v.abs();
  final fixed = abs.toStringAsFixed(2);
  final parts = fixed.split('.');
  final intPart = parts[0];
  var fracPart = parts[1];
  while (fracPart.endsWith('0')) {
    fracPart = fracPart.substring(0, fracPart.length - 1);
  }
  final buf = StringBuffer();
  for (var i = 0; i < intPart.length; i++) {
    final fromEnd = intPart.length - i;
    if (i > 0 && fromEnd % 3 == 0) buf.write(',');
    buf.write(intPart[i]);
  }
  if (fracPart.isNotEmpty) {
    buf.write('.');
    buf.write(fracPart);
  }
  return neg ? '-$buf' : buf.toString();
}
