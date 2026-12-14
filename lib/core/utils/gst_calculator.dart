import 'dart:math' as math;

class GstLineResult {
  const GstLineResult({
    required this.name,
    required this.gstRate,
    required this.sacOrHsn,
    required this.categoryLabel,
    required this.taxableBase,
    required this.cgstAmount,
    required this.sgstAmount,
    required this.totalTax,
    required this.grossAmount,
  });

  final String name;
  final double gstRate;
  final String sacOrHsn;
  final String categoryLabel;
  final double taxableBase;
  final double cgstAmount;
  final double sgstAmount;
  final double totalTax;
  final double grossAmount;
}

class GstSlabSummary {
  GstSlabSummary({
    required this.rate,
    required this.halfRate,
    this.taxable = 0,
    this.cgst = 0,
    this.sgst = 0,
    this.totalTax = 0,
  });

  final double rate;
  final double halfRate;
  double taxable;
  double cgst;
  double sgst;
  double totalTax;
}

class GstAggregateResult {
  const GstAggregateResult({
    required this.taxMode,
    required this.taxLabel,
    required this.applyIndianRules,
    required this.exemptTotal,
    required this.taxableBaseTotal,
    required this.totalCgst,
    required this.totalSgst,
    required this.totalTax,
    required this.grandTotal,
    required this.slabs,
    required this.lines,
  });

  final String taxMode;
  final String taxLabel;
  final bool applyIndianRules;
  final double exemptTotal;
  final double taxableBaseTotal;
  final double totalCgst;
  final double totalSgst;
  final double totalTax;
  final double grandTotal;
  final List<GstSlabSummary> slabs;
  final List<GstLineResult> lines;
}

class GstCalculator {
  static final RegExp _cosmeticRe = RegExp(
    r'\b(whitening|bleach|bleaching|veneer|veneers|smile\s*design|cosmetic|botox|filler|aesthetic|esthetic|tooth\s*gem|jewel)\b',
    caseSensitive: false,
  );
  static final RegExp _icuRe = RegExp(
    r'\b(icu|ccu|iccu|nicu|picu|sicu|intensive\s*care)\b',
    caseSensitive: false,
  );
  static final RegExp _roomRe = RegExp(
    r'\b(room\s*rent|private\s*room|deluxe\s*room|ward\s*charge|suite\s*room|bed\s*charge)\b',
    caseSensitive: false,
  );

  static double _round2(double v) => (v * 100).roundToDouble() / 100.0;

  static Map<String, dynamic> classifyClinicalItem({
    required String name,
    required double unitPrice,
    String? explicitCategory,
    double? explicitRate,
    String? explicitSac,
    bool applyIndianRules = true,
    double cosmeticRate = 18.0,
    double defaultTaxRate = 0.0,
  }) {
    if (explicitCategory == 'cosmetic_18') {
      final rate = (explicitRate != null && explicitRate > 0)
          ? explicitRate
          : cosmeticRate;
      return {
        'gstRate': rate,
        'sacOrHsn': explicitSac ?? '999339',
        'categoryLabel': 'Cosmetic / Elective',
      };
    }
    if (explicitCategory == 'room_above_5000') {
      final exemptRoom = unitPrice <= 5000;
      return {
        'gstRate': exemptRoom
            ? 0.0
            : ((explicitRate != null && explicitRate > 0) ? explicitRate : 5.0),
        'sacOrHsn': explicitSac ?? '999311',
        'categoryLabel': exemptRoom
            ? 'Room <= 5,000 (Exempt)'
            : 'Non-ICU Room > 5,000 (5%, No ITC)',
      };
    }
    if (explicitCategory == 'healthcare_exempt') {
      return {
        'gstRate': 0.0,
        'sacOrHsn': explicitSac ?? '999312',
        'categoryLabel': 'Healthcare Service (Exempt)',
      };
    }
    if (applyIndianRules) {
      if (_icuRe.hasMatch(name)) {
        return {
          'gstRate': 0.0,
          'sacOrHsn': '999311',
          'categoryLabel': 'ICU Care (Exempt)',
        };
      }
      if (_roomRe.hasMatch(name)) {
        final taxableRoom = unitPrice > 5000;
        return {
          'gstRate': taxableRoom ? 5.0 : 0.0,
          'sacOrHsn': '999311',
          'categoryLabel': taxableRoom
              ? 'Non-ICU Room > 5,000 (5%, No ITC)'
              : 'Room <= 5,000 (Exempt)',
        };
      }
      if (_cosmeticRe.hasMatch(name)) {
        return {
          'gstRate': cosmeticRate,
          'sacOrHsn': '999339',
          'categoryLabel': 'Cosmetic / Elective',
        };
      }
      return {
        'gstRate': 0.0,
        'sacOrHsn': '999312',
        'categoryLabel': 'Healthcare Service (Exempt)',
      };
    }
    return {
      'gstRate': defaultTaxRate,
      'sacOrHsn': explicitSac ?? '9993',
      'categoryLabel': defaultTaxRate > 0 ? 'Taxable' : 'Exempt',
    };
  }

  static GstAggregateResult aggregate({
    required List<Map<String, dynamic>> items,
    bool isPharmacy = false,
    bool isInpatientPackage = false,
    String taxMode = 'inclusive',
    String taxLabel = 'GST',
    bool applyIndianRules = true,
    double defaultPharmacyGstRate = 5.0,
    double cosmeticGstRate = 18.0,
    double defaultTaxRate = 0.0,
    double discountAmount = 0.0,
  }) {
    final normalizedMode = taxMode == 'exclusive' ? 'exclusive' : 'inclusive';
    final rawTotals = items.map((e) {
      final qty = math.max<double>(1, double.tryParse('${e['qty'] ?? 1}') ?? 1);
      final price = math.max<double>(
        0,
        double.tryParse('${e['price'] ?? 0}') ?? 0,
      );
      final explicitTotal = double.tryParse('${e['total'] ?? ''}');
      return explicitTotal != null
          ? math.max<double>(0, explicitTotal)
          : qty * price;
    }).toList();

    final sumRaw = rawTotals.fold<double>(0, (a, b) => a + b);
    final safeDisc = math.min<double>(
      sumRaw,
      math.max<double>(0, discountAmount),
    );
    final ratio = sumRaw > 0
        ? math.max<double>(0, (sumRaw - safeDisc) / sumRaw)
        : 1.0;

    var exemptTotal = 0.0;
    var taxableBaseTotal = 0.0;
    var totalCgst = 0.0;
    var totalSgst = 0.0;
    var totalTax = 0.0;
    var grandTotal = 0.0;

    final slabsByRate = <double, GstSlabSummary>{};
    final lineResults = <GstLineResult>[];

    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      final name = (item['name'] ?? '').toString();
      final unitPrice = double.tryParse('${item['price'] ?? 0}') ?? 0.0;
      final explicitRate = double.tryParse('${item['gst_rate'] ?? ''}');

      late final double rate;
      late final String sacOrHsn;
      late final String categoryLabel;

      if (isPharmacy) {
        if (isInpatientPackage && applyIndianRules) {
          rate = 0.0;
          sacOrHsn = (item['hsn_code'] ?? '999311').toString();
          categoryLabel = 'Inpatient Bundle (Exempt)';
        } else {
          rate = (explicitRate != null && explicitRate >= 0)
              ? explicitRate
              : defaultPharmacyGstRate;
          sacOrHsn = (item['hsn_code'] ?? '3004').toString();
          categoryLabel = rate > 0 ? 'HSN $sacOrHsn' : '0% Exempt Medicine';
        }
      } else {
        final cls = classifyClinicalItem(
          name: name,
          unitPrice: unitPrice,
          explicitCategory: item['tax_category']?.toString(),
          explicitRate: explicitRate,
          explicitSac: item['sac_code']?.toString(),
          applyIndianRules: applyIndianRules,
          cosmeticRate: cosmeticGstRate,
          defaultTaxRate: defaultTaxRate,
        );
        rate = (cls['gstRate'] as num).toDouble();
        sacOrHsn = cls['sacOrHsn'].toString();
        categoryLabel = cls['categoryLabel'].toString();
      }

      final netInput = rawTotals[i] * ratio;
      double base;
      double tax;
      double gross;
      if (rate <= 0) {
        base = _round2(netInput);
        tax = 0.0;
        gross = base;
      } else if (normalizedMode == 'exclusive') {
        base = _round2(netInput);
        tax = _round2(base * (rate / 100.0));
        gross = _round2(base + tax);
      } else {
        gross = _round2(netInput);
        base = _round2(gross / (1.0 + rate / 100.0));
        tax = _round2(gross - base);
      }

      final cgst = _round2(tax / 2.0);
      final sgst = _round2(tax - cgst);

      if (rate <= 0) {
        exemptTotal = _round2(exemptTotal + base);
      } else {
        taxableBaseTotal = _round2(taxableBaseTotal + base);
        totalCgst = _round2(totalCgst + cgst);
        totalSgst = _round2(totalSgst + sgst);
        totalTax = _round2(totalTax + tax);

        final slab = slabsByRate.putIfAbsent(
          rate,
          () => GstSlabSummary(rate: rate, halfRate: _round2(rate / 2.0)),
        );
        slab.taxable = _round2(slab.taxable + base);
        slab.cgst = _round2(slab.cgst + cgst);
        slab.sgst = _round2(slab.sgst + sgst);
        slab.totalTax = _round2(slab.totalTax + tax);
      }

      grandTotal = _round2(grandTotal + gross);

      lineResults.add(
        GstLineResult(
          name: name,
          gstRate: rate,
          sacOrHsn: sacOrHsn,
          categoryLabel: categoryLabel,
          taxableBase: base,
          cgstAmount: cgst,
          sgstAmount: sgst,
          totalTax: tax,
          grossAmount: gross,
        ),
      );
    }

    final sortedSlabs = slabsByRate.values.toList()
      ..sort((a, b) => a.rate.compareTo(b.rate));

    return GstAggregateResult(
      taxMode: normalizedMode,
      taxLabel: taxLabel,
      applyIndianRules: applyIndianRules,
      exemptTotal: exemptTotal,
      taxableBaseTotal: taxableBaseTotal,
      totalCgst: totalCgst,
      totalSgst: totalSgst,
      totalTax: totalTax,
      grandTotal: grandTotal,
      slabs: sortedSlabs,
      lines: lineResults,
    );
  }
}
