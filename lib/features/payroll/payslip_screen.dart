import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart' show DioException, Options;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_constants.dart';
import '../../core/services/dio_service.dart';
import '../../core/theme/app_theme.dart';
import '../auth/presentation/controllers/auth_controller.dart';
import '../shared/widgets/hospital_ui.dart';
import '../shared/widgets/role_based_drawer.dart';

class PayslipScreen extends StatefulWidget {
  const PayslipScreen({
    super.key,
    this.initialSalaryRecord,
    this.embedded = false,
    this.onOpenDrawer,
  });

  final Map<String, dynamic>? initialSalaryRecord;
  final bool embedded;
  final VoidCallback? onOpenDrawer;

  @override
  State<PayslipScreen> createState() => _PayslipScreenState();
}

class _PayslipScreenState extends State<PayslipScreen> {
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();

  bool _loading = true;
  bool _downloading = false;
  String? _error;

  List<Map<String, dynamic>> _slips = [];
  int _selectedSlipIndex = 0;
  Map<String, dynamic> _businessInfo = {};
  Map<String, dynamic> _hospitalInfo = {};
  Map<String, dynamic> _userProfile = {};

  bool get _isAdminOrPayrollManager =>
      _auth.roleId == AppConstants.roleIdAdmin ||
      _auth.roleId == AppConstants.roleIdSuperAdmin ||
      (_auth.roleId == AppConstants.roleIdStaff &&
          _auth.currentUser?.staffCategoryId ==
              AppConstants.staffCategoryAdmin);

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<dynamic> _safeGet(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    try {
      final res = await _api.get(path, queryParameters: queryParameters);
      return res.data;
    } catch (_) {
      return null;
    }
  }

  Future<dynamic> _safePost(String path, Map<String, dynamic> data) async {
    try {
      final res = await _api.post(path, data: data);
      return res.data;
    } catch (_) {
      return null;
    }
  }

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final user = _auth.currentUser;
      final roleId = user?.roleId ?? 4;
      final hospitalId = _auth.activeHospitalId ?? 1;

      final argMap =
          widget.initialSalaryRecord ??
          (Get.arguments is Map
              ? Map<String, dynamic>.from(Get.arguments as Map)
              : null);

      // Load business/hospital info & user profile in parallel
      final profilePath = roleId == AppConstants.roleIdDoctor
          ? ApiEndpoints.doctorProfile
          : ApiEndpoints.staffProfile;
      final baseResults = await Future.wait<dynamic>([
        _safeGet(ApiEndpoints.getBusinessProfile),
        _safeGet(
          ApiEndpoints.getHospitalProfile,
          queryParameters: {'hospital_id': hospitalId},
        ),
        _safeGet('/saas/me'),
        _safeGet(profilePath),
      ]);

      final bizRaw = baseResults[0];
      if (bizRaw is Map && bizRaw['data'] is Map) {
        _businessInfo = Map<String, dynamic>.from(bizRaw['data'] as Map);
      }
      final hospRaw = baseResults[1];
      if (hospRaw is Map && hospRaw['data'] is Map) {
        _hospitalInfo = Map<String, dynamic>.from(hospRaw['data'] as Map);
      }

      final meRaw = baseResults[2];
      final meUser = (meRaw is Map && meRaw['data'] is Map)
          ? ((meRaw['data'] as Map)['user'] is Map
                ? Map<String, dynamic>.from(
                    (meRaw['data'] as Map)['user'] as Map,
                  )
                : Map<String, dynamic>.from(meRaw['data'] as Map))
          : <String, dynamic>{};

      final profRaw = baseResults[3];
      final profData = (profRaw is Map && profRaw['data'] is Map)
          ? Map<String, dynamic>.from(profRaw['data'] as Map)
          : <String, dynamic>{};

      _userProfile = {...meUser, ...profData};

      final employeeNumber = (_userProfile['employee_number'] ?? user?.id ?? '')
          .toString();

      final loadedSlips = <Map<String, dynamic>>[];

      if (argMap != null && argMap.isNotEmpty) {
        loadedSlips.add(argMap);
      }

      if (roleId == AppConstants.roleIdDoctor ||
          roleId == AppConstants.roleIdStaff) {
        final staffType = roleId == AppConstants.roleIdDoctor
            ? 'doctor'
            : 'staff';
        final salRes = await _safePost(ApiEndpoints.getStaffSalary, {
          'staff_type': staffType,
          'staff_id': employeeNumber.isNotEmpty
              ? employeeNumber
              : '${user?.id ?? 0}',
        });
        if (salRes is Map && salRes['data'] is List) {
          for (final item in (salRes['data'] as List).whereType<Map>()) {
            loadedSlips.add(Map<String, dynamic>.from(item));
          }
        }
      }

      // Admin or payroll manager can also browse all branch payslips via list_salaries
      if (_isAdminOrPayrollManager) {
        final listRes = await _safePost(ApiEndpoints.listSalaries, {
          'hospital_id': hospitalId,
        });
        if (listRes is Map && listRes['data'] is List) {
          for (final monthGroup in (listRes['data'] as List).whereType<Map>()) {
            final groupList = monthGroup['salary_list'];
            if (groupList is List) {
              for (final entry in groupList.whereType<Map>()) {
                loadedSlips.add({
                  ...Map<String, dynamic>.from(entry),
                  'period_date': monthGroup['date'],
                });
              }
            }
          }
        }
      }

      // Deduplicate by primary key if argMap overlapped
      final seen = <String>{};
      final uniqueSlips = <Map<String, dynamic>>[];
      for (final s in loadedSlips) {
        final key =
            '${s['type'] ?? ''}_${s['staff_salary_id'] ?? s['doctor_salary_id'] ?? s['id'] ?? s['created_at'] ?? ''}_${s['staff_id'] ?? s['doctor_id'] ?? ''}';
        if (seen.add(key)) {
          uniqueSlips.add(s);
        }
      }

      if (mounted) {
        setState(() {
          _slips = uniqueSlips;
          _selectedSlipIndex = 0;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Failed to fetch payslip data: $e');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Map<String, dynamic>? get _activeSlip =>
      (_slips.isNotEmpty && _selectedSlipIndex < _slips.length)
      ? _slips[_selectedSlipIndex]
      : null;

  double _numVal(dynamic v) {
    if (v is num) return v.toDouble();
    return double.tryParse(v?.toString() ?? '') ?? 0;
  }

  DateTime _slipDate(Map<String, dynamic> slip) {
    final raw = (slip['created_at'] ?? slip['updated_at'] ?? '').toString();
    return DateTime.tryParse(raw) ?? DateTime.now();
  }

  String _slipTitle(Map<String, dynamic> slip) {
    final dt = _slipDate(slip);
    final monthStr = DateFormat('MMMM yyyy').format(dt);
    final name = (slip['staff_name'] ?? _auth.currentUser?.name ?? '')
        .toString()
        .trim();
    if (_isAdminOrPayrollManager && name.isNotEmpty) {
      return '$name • $monthStr';
    }
    return monthStr;
  }

  Future<Uint8List> _buildPayslipPdfBytes(
    PdfPageFormat format,
    Map<String, dynamic> slip,
  ) async {
    final doc = pw.Document();
    final dt = _slipDate(slip);
    final monthYear = DateFormat('MMMM yyyy').format(dt);

    final clinicName =
        (_businessInfo['name'] ??
                _hospitalInfo['name'] ??
                _auth.currentHospital?['name'] ??
                'Witte Dental')
            .toString();
    final clinicPhone = (_businessInfo['phone'] ?? _hospitalInfo['phone'] ?? '')
        .toString();
    final clinicEmail = (_businessInfo['email'] ?? _hospitalInfo['email'] ?? '')
        .toString();

    final empName =
        (slip['staff_name'] ??
                _userProfile['name'] ??
                _auth.currentUser?.name ??
                'Employee')
            .toString()
            .trim();
    final empId =
        (slip['staff_id'] ??
                slip['doctor_id'] ??
                _userProfile['employee_number'] ??
                _auth.currentUser?.id ??
                '-')
            .toString();
    final designation =
        (slip['doctor_department_name'] ??
                slip['staff_category_name'] ??
                (_auth.roleId == AppConstants.roleIdDoctor
                    ? 'Doctor'
                    : _auth.staffCategoryName.isNotEmpty
                    ? _auth.staffCategoryName
                    : 'Staff'))
            .toString();

    final basic = _numVal(slip['salary']);
    final allowance = _numVal(slip['allowance']);
    final otc = _numVal(slip['otc']);
    final totalEarnings = basic + allowance + otc;

    final incomeTax = _numVal(slip['income_tax']);
    final epf = _numVal(slip['epf']);
    final totalDeductions = incomeTax + epf;

    final netSalary = _numVal(slip['gross_salary']) != 0
        ? _numVal(slip['gross_salary'])
        : (totalEarnings - totalDeductions);

    final moneyFmt = NumberFormat('#,##0', 'en_IN');
    String fmt(double v) => 'INR ${moneyFmt.format(v.round())}';

    final primary = PdfColor.fromHex('#145BD9');
    final lightBg = PdfColor.fromHex('#F4F7FB');
    final border = PdfColor.fromHex('#CBD5E1');

    pw.Widget cell(
      String text, {
      bool bold = false,
      pw.TextAlign align = pw.TextAlign.left,
    }) {
      return pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: pw.Text(
          text,
          textAlign: align,
          style: pw.TextStyle(
            fontSize: 10.5,
            fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          ),
        ),
      );
    }

    doc.addPage(
      pw.Page(
        pageFormat: format,
        margin: const pw.EdgeInsets.all(28),
        build: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            // Clinic Header
            pw.Container(
              padding: const pw.EdgeInsets.only(bottom: 14),
              decoration: pw.BoxDecoration(
                border: pw.Border(
                  bottom: pw.BorderSide(color: primary, width: 2.5),
                ),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        clinicName,
                        style: pw.TextStyle(
                          fontSize: 18,
                          fontWeight: pw.FontWeight.bold,
                          color: primary,
                        ),
                      ),
                      if (clinicPhone.isNotEmpty)
                        pw.Padding(
                          padding: const pw.EdgeInsets.only(top: 4),
                          child: pw.Text(
                            'Phone: $clinicPhone',
                            style: const pw.TextStyle(fontSize: 9.5),
                          ),
                        ),
                      if (clinicEmail.isNotEmpty)
                        pw.Padding(
                          padding: const pw.EdgeInsets.only(top: 2),
                          child: pw.Text(
                            'Email: $clinicEmail',
                            style: const pw.TextStyle(fontSize: 9.5),
                          ),
                        ),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text(
                        'SALARY SLIP',
                        style: pw.TextStyle(
                          fontSize: 14,
                          fontWeight: pw.FontWeight.bold,
                          color: primary,
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        monthYear,
                        style: pw.TextStyle(
                          fontSize: 11,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        'Generated: ${DateFormat('dd MMM yyyy').format(dt)}',
                        style: const pw.TextStyle(fontSize: 9),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 18),

            // Employee Summary Box
            pw.Container(
              padding: const pw.EdgeInsets.all(12),
              decoration: pw.BoxDecoration(
                color: lightBg,
                borderRadius: pw.BorderRadius.circular(6),
                border: pw.Border.all(color: border),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'Employee Name: $empName',
                        style: pw.TextStyle(
                          fontSize: 11,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        'Designation: $designation',
                        style: const pw.TextStyle(fontSize: 10),
                      ),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text(
                        'Employee ID: $empId',
                        style: pw.TextStyle(
                          fontSize: 10.5,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        'Pay Period: $monthYear',
                        style: const pw.TextStyle(fontSize: 10),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 18),

            // Earnings vs Deductions Table
            pw.Table(
              border: pw.TableBorder.all(color: border),
              children: [
                pw.TableRow(
                  decoration: pw.BoxDecoration(color: lightBg),
                  children: [
                    cell('Earnings', bold: true),
                    cell('Amount', bold: true, align: pw.TextAlign.right),
                    cell('Deductions', bold: true),
                    cell('Amount', bold: true, align: pw.TextAlign.right),
                  ],
                ),
                pw.TableRow(
                  children: [
                    cell('Basic Salary'),
                    cell(fmt(basic), align: pw.TextAlign.right),
                    cell('Income Tax'),
                    cell(fmt(incomeTax), align: pw.TextAlign.right),
                  ],
                ),
                pw.TableRow(
                  children: [
                    cell('Allowance'),
                    cell(fmt(allowance), align: pw.TextAlign.right),
                    cell('EPF'),
                    cell(fmt(epf), align: pw.TextAlign.right),
                  ],
                ),
                pw.TableRow(
                  children: [
                    cell('OTC / Bonus'),
                    cell(fmt(otc), align: pw.TextAlign.right),
                    cell(''),
                    cell(''),
                  ],
                ),
                pw.TableRow(
                  decoration: pw.BoxDecoration(color: lightBg),
                  children: [
                    cell('Total Earnings', bold: true),
                    cell(
                      fmt(totalEarnings),
                      bold: true,
                      align: pw.TextAlign.right,
                    ),
                    cell('Total Deductions', bold: true),
                    cell(
                      fmt(totalDeductions),
                      bold: true,
                      align: pw.TextAlign.right,
                    ),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 16),

            // Net Salary Banner
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              decoration: pw.BoxDecoration(
                color: primary,
                borderRadius: pw.BorderRadius.circular(6),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    'NET SALARY PAYABLE',
                    style: pw.TextStyle(
                      color: PdfColors.white,
                      fontSize: 12,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.Text(
                    fmt(netSalary),
                    style: pw.TextStyle(
                      color: PdfColors.white,
                      fontSize: 14,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),

            pw.Spacer(),
            pw.Center(
              child: pw.Text(
                '**** This is a system-generated payslip and does not require a physical signature ****',
                style: pw.TextStyle(
                  fontSize: 9,
                  color: PdfColors.grey600,
                  fontStyle: pw.FontStyle.italic,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    return doc.save();
  }

  Future<void> _downloadPayslipPdf(Map<String, dynamic> slip) async {
    setState(() => _downloading = true);
    try {
      final bytes = await _buildPayslipPdfBytes(PdfPageFormat.a4, slip);
      final dt = _slipDate(slip);
      final safeMonth = DateFormat('MMMM_yyyy').format(dt);
      final empName = (slip['staff_name'] ?? _auth.currentUser?.name ?? 'Staff')
          .toString()
          .replaceAll(RegExp('[^A-Za-z0-9]+'), '_');
      final filename = 'Salary_Slip_${empName}_$safeMonth.pdf';

      Directory? dir;
      try {
        dir = await getDownloadsDirectory();
      } catch (_) {}
      dir ??= await getApplicationDocumentsDirectory();
      final outFile = File('${dir.path}/$filename');
      await outFile.writeAsBytes(bytes, flush: true);

      if (mounted) {
        Get.snackbar(
          'Payslip Downloaded',
          'Saved $filename (${(bytes.length / 1024).toStringAsFixed(1)} KB)',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: AppTheme.successColor,
          colorText: Colors.white,
        );
      }

      // Also open native OS share/save sheet so Android/iOS users can save/export immediately
      await Printing.sharePdf(bytes: bytes, filename: filename);
    } catch (e) {
      Get.snackbar(
        'Download Failed',
        '$e',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.red.withValues(alpha: 0.9),
        colorText: Colors.white,
      );
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  Future<void> _openGeneratePayslipSheet() async {
    if (!_isAdminOrPayrollManager) return;

    var loadingEmployees = true;
    List<Map<String, dynamic>> staffList = [];
    List<Map<String, dynamic>> doctorList = [];
    var employeeType = 'staff';
    String? selectedEmpId;
    var submitting = false;

    final salaryCtrl = TextEditingController();
    final allowanceCtrl = TextEditingController(text: '0');
    final otcCtrl = TextEditingController(text: '0');
    final taxCtrl = TextEditingController(text: '0');
    final epfCtrl = TextEditingController(text: '0');

    double parseAmt(TextEditingController ctrl) =>
        double.tryParse(ctrl.text.trim()) ?? 0;

    double computeNet() =>
        parseAmt(salaryCtrl) +
        parseAmt(allowanceCtrl) +
        parseAmt(otcCtrl) -
        parseAmt(taxCtrl) -
        parseAmt(epfCtrl);

    String employeeIdOf(Map<String, dynamic> emp) {
      final empNo = (emp['employee_number'] ?? '').toString().trim();
      return empNo.isNotEmpty ? empNo : (emp['id'] ?? '').toString().trim();
    }

    String? savedSlipId;
    final generated = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        var didTriggerLoad = false;
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            if (!didTriggerLoad) {
              didTriggerLoad = true;
              Future.wait([
                _safeGet(ApiEndpoints.getStaffList),
                _safeGet(ApiEndpoints.getDoctorList),
              ]).then((results) {
                List<Map<String, dynamic>> parseRows(dynamic res) {
                  final raw = (res is Map && res['data'] is List)
                      ? res['data'] as List
                      : (res is List ? res : const <dynamic>[]);
                  return raw
                      .whereType<Map>()
                      .map((e) => Map<String, dynamic>.from(e))
                      .where((e) => employeeIdOf(e).isNotEmpty)
                      .toList();
                }

                staffList = parseRows(results[0]);
                doctorList = parseRows(results[1]);
                final activeRows = employeeType == 'staff'
                    ? staffList
                    : doctorList;
                selectedEmpId = activeRows.isNotEmpty
                    ? employeeIdOf(activeRows.first)
                    : null;
                if (ctx.mounted) {
                  setModalState(() => loadingEmployees = false);
                }
              });
            }

            final activeList = employeeType == 'staff' ? staffList : doctorList;
            final netAmount = computeNet();

            return Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                20,
                16,
                MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(ctx).size.height * 0.85,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Generate Payslip',
                        style: Theme.of(ctx).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 12),
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(
                            value: 'staff',
                            label: Text('Staff'),
                            icon: Icon(Icons.badge_outlined),
                          ),
                          ButtonSegment(
                            value: 'doctor',
                            label: Text('Doctor'),
                            icon: Icon(Icons.medical_services_outlined),
                          ),
                        ],
                        selected: {employeeType},
                        onSelectionChanged: (sel) {
                          final next = sel.first;
                          setModalState(() {
                            employeeType = next;
                            final list = employeeType == 'staff'
                                ? staffList
                                : doctorList;
                            selectedEmpId = list.isNotEmpty
                                ? employeeIdOf(list.first)
                                : null;
                          });
                        },
                      ),
                      const SizedBox(height: 12),
                      if (loadingEmployees)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 16),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else if (activeList.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            'No ${employeeType == 'staff' ? 'staff' : 'doctors'} available in this hospital.',
                            style: TextStyle(
                              color: Theme.of(ctx).colorScheme.error,
                            ),
                          ),
                        )
                      else
                        DropdownButtonFormField<String>(
                          initialValue:
                              activeList.any(
                                (e) => employeeIdOf(e) == selectedEmpId,
                              )
                              ? selectedEmpId
                              : null,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: employeeType == 'staff'
                                ? 'Select Staff Member *'
                                : 'Select Doctor *',
                          ),
                          items: activeList.map((e) {
                            final id = employeeIdOf(e);
                            final name = (e['name'] ?? 'Employee').toString();
                            final subtitle =
                                (e['staff_category_name'] ??
                                        e['department_name'] ??
                                        e['employee_number'] ??
                                        '')
                                    .toString();
                            return DropdownMenuItem<String>(
                              value: id,
                              child: Text(
                                subtitle.isNotEmpty
                                    ? '$name ($subtitle)'
                                    : name,
                                overflow: TextOverflow.ellipsis,
                              ),
                            );
                          }).toList(),
                          onChanged: (v) =>
                              setModalState(() => selectedEmpId = v),
                        ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: salaryCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp('[0-9.]')),
                        ],
                        decoration: const InputDecoration(
                          labelText: 'Basic Salary *',
                          prefixText: '₹ ',
                        ),
                        onChanged: (_) => setModalState(() {}),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: allowanceCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(
                                  RegExp('[0-9.]'),
                                ),
                              ],
                              decoration: const InputDecoration(
                                labelText: 'Allowance',
                                prefixText: '₹ ',
                              ),
                              onChanged: (_) => setModalState(() {}),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: otcCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(
                                  RegExp('[0-9.]'),
                                ),
                              ],
                              decoration: const InputDecoration(
                                labelText: 'Bonus / OTC',
                                prefixText: '₹ ',
                              ),
                              onChanged: (_) => setModalState(() {}),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: taxCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(
                                  RegExp('[0-9.]'),
                                ),
                              ],
                              decoration: const InputDecoration(
                                labelText: 'Income Tax',
                                prefixText: '₹ ',
                              ),
                              onChanged: (_) => setModalState(() {}),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: epfCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(
                                  RegExp('[0-9.]'),
                                ),
                              ],
                              decoration: const InputDecoration(
                                labelText: 'EPF Deduction',
                                prefixText: '₹ ',
                              ),
                              onChanged: (_) => setModalState(() {}),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Theme.of(ctx).colorScheme.primaryContainer
                              .withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Estimated Net Salary',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            Text(
                              '₹${netAmount.toStringAsFixed(2)}',
                              style: Theme.of(ctx).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      FilledButton.icon(
                        onPressed:
                            submitting ||
                                loadingEmployees ||
                                selectedEmpId == null
                            ? null
                            : () async {
                                final basic = parseAmt(salaryCtrl);
                                if (basic <= 0) {
                                  Get.snackbar(
                                    'Validation',
                                    'Please enter a valid Basic Salary.',
                                    snackPosition: SnackPosition.BOTTOM,
                                  );
                                  return;
                                }
                                if (netAmount < 0) {
                                  Get.snackbar(
                                    'Validation',
                                    'Deductions cannot exceed total earnings.',
                                    snackPosition: SnackPosition.BOTTOM,
                                  );
                                  return;
                                }
                                setModalState(() => submitting = true);
                                try {
                                  final endpoint = employeeType == 'staff'
                                      ? ApiEndpoints.storeStaffSalary
                                      : ApiEndpoints.storeDoctorSalary;
                                  final payload = <String, dynamic>{
                                    employeeType == 'staff'
                                            ? 'staff_id'
                                            : 'doctor_id':
                                        selectedEmpId,
                                    'salary': basic,
                                    'allowance': parseAmt(allowanceCtrl),
                                    'otc': parseAmt(otcCtrl),
                                    'income_tax': parseAmt(taxCtrl),
                                    'epf': parseAmt(epfCtrl),
                                  };
                                  final res = await _api.post(
                                    endpoint,
                                    data: payload,
                                    options: Options(
                                      validateStatus: (s) =>
                                          s != null && s <= 500,
                                      extra: const {'suppressErrorPage': true},
                                    ),
                                  );
                                  final body = res.data;
                                  if (res.statusCode != null &&
                                      res.statusCode! < 300 &&
                                      body is Map &&
                                      body['status'] == true) {
                                    if (body['data'] is Map) {
                                      savedSlipId = body['data']['id']
                                          ?.toString();
                                    }
                                    if (ctx.mounted) {
                                      Navigator.of(ctx).pop(true);
                                    }
                                  } else {
                                    Get.snackbar(
                                      'Payslip Error',
                                      ApiServices.extractErrorMessage(
                                        body,
                                        fallback: 'Failed to generate payslip',
                                      ),
                                      snackPosition: SnackPosition.BOTTOM,
                                    );
                                  }
                                } on DioException catch (e) {
                                  Get.snackbar(
                                    'Payslip Error',
                                    ApiServices.extractErrorMessage(
                                      e.response?.data,
                                      fallback:
                                          e.message ?? 'Failed to save salary',
                                    ),
                                    snackPosition: SnackPosition.BOTTOM,
                                  );
                                } finally {
                                  if (ctx.mounted) {
                                    setModalState(() => submitting = false);
                                  }
                                }
                              },
                        icon: const Icon(Icons.receipt_long_rounded),
                        label: Text(
                          submitting ? 'Generating...' : 'Generate Payslip',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    if (generated == true) {
      Get.snackbar(
        'Payslip Generated',
        'Salary record saved and payslip PDF is ready.',
        snackPosition: SnackPosition.BOTTOM,
      );
      await _loadData();
      if (mounted && savedSlipId != null) {
        final idx = _slips.indexWhere(
          (s) => s['id']?.toString() == savedSlipId,
        );
        if (idx >= 0) {
          setState(() => _selectedSlipIndex = idx);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = _activeSlip;

    return Scaffold(
      drawer: !widget.embedded && widget.initialSalaryRecord == null
          ? const RoleBasedDrawer()
          : null,
      appBar: AppBar(
        leading: widget.embedded && widget.onOpenDrawer != null
            ? IconButton(
                tooltip: 'Menu',
                icon: const Icon(Icons.menu),
                onPressed: widget.onOpenDrawer,
              )
            : null,
        title: const Text('Salary Payslip'),
        actions: [
          if (_isAdminOrPayrollManager)
            IconButton(
              tooltip: 'Generate Payslip',
              onPressed: _openGeneratePayslipSheet,
              icon: const Icon(Icons.add_card_rounded),
            ),
          const HospitalThemeAction(),
          if (active != null)
            IconButton(
              tooltip: 'Download Payslip PDF',
              onPressed: _downloading
                  ? null
                  : () => _downloadPayslipPdf(active),
              icon: _downloading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.download_rounded),
            ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loadData,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      floatingActionButton: (_isAdminOrPayrollManager && active == null)
          ? FloatingActionButton.extended(
              onPressed: _openGeneratePayslipSheet,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Generate Payslip'),
            )
          : null,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_error!, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _loadData,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            )
          : active == null
          ? const HospitalEmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'Payslip not generated yet',
              subtitle: 'Once payroll processes salary for this period, your payslip PDF will appear here.',
            )
          : Column(
              children: [
                if (_slips.length > 1)
                  Container(
                    height: 52,
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: _slips.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (_, idx) {
                        return ChoiceChip(
                          label: Text(_slipTitle(_slips[idx])),
                          selected: _selectedSlipIndex == idx,
                          onSelected: (_) =>
                              setState(() => _selectedSlipIndex = idx),
                        );
                      },
                    ),
                  ),
                Expanded(
                  child: PdfPreview(
                    key: ValueKey(_selectedSlipIndex),
                    build: (format) => _buildPayslipPdfBytes(format, active),
                    canChangeOrientation: false,
                    canChangePageFormat: false,
                    canDebug: false,
                    pdfFileName:
                        'Salary_Slip_${DateFormat('MMMM_yyyy').format(_slipDate(active))}.pdf',
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _downloading
                            ? null
                            : () => _downloadPayslipPdf(active),
                        icon: const Icon(Icons.download_for_offline_rounded),
                        label: Text(
                          _downloading
                              ? 'Generating PDF...'
                              : 'Download Payslip PDF',
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
