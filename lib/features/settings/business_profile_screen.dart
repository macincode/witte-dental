import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../core/constants/api_endpoints.dart';
import '../../core/controllers/theme_controller.dart';
import '../../core/services/dio_service.dart';
import '../../core/theme/app_theme.dart';
import '../auth/presentation/controllers/auth_controller.dart';
import '../shared/widgets/role_based_drawer.dart';

class BusinessProfileScreen extends StatefulWidget {
  const BusinessProfileScreen({super.key});

  @override
  State<BusinessProfileScreen> createState() => _BusinessProfileScreenState();
}

class _BusinessProfileScreenState extends State<BusinessProfileScreen> {
  final ApiServices _api = Get.find<ApiServices>();
  final _formKey = GlobalKey<FormState>();

  final _nameCtrl = TextEditingController();
  final _ownerNameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _prefixCtrl = TextEditingController();
  final _streetCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _stateCtrl = TextEditingController();
  final _postalCtrl = TextEditingController();
  final _countryCtrl = TextEditingController();
  final _latCtrl = TextEditingController();
  final _lngCtrl = TextEditingController();
  final _gstCtrl = TextEditingController();
  final _panCtrl = TextEditingController();

  bool _isLoading = true;
  bool _saving = false;
  String? _loadError;

  Map<String, dynamic> _originalData = <String, dynamic>{};
  Map<String, dynamic> _originalAddressMap = <String, dynamic>{};
  Map<String, dynamic> _originalTaxMap = <String, dynamic>{};
  bool _addressWasMap = false;
  bool _taxWasMap = false;

  String _businessType = '';
  String _status = '';
  String _slug = '';
  String _createdAt = '';
  String _subscriptionPlan = '';
  String _subscriptionStatus = '';
  int _branchCount = 0;
  Worker? _hospitalSwitchWorker;

  @override
  void initState() {
    super.initState();
    if (Get.isRegistered<AuthController>()) {
      _hospitalSwitchWorker = ever(
        Get.find<AuthController>().hospitalSwitchVersion,
        (_) {
          if (mounted) _loadProfile();
        },
      );
    }
    _loadProfile();
  }

  @override
  void dispose() {
    _hospitalSwitchWorker?.dispose();
    _nameCtrl.dispose();
    _ownerNameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _prefixCtrl.dispose();
    _streetCtrl.dispose();
    _cityCtrl.dispose();
    _stateCtrl.dispose();
    _postalCtrl.dispose();
    _countryCtrl.dispose();
    _latCtrl.dispose();
    _lngCtrl.dispose();
    _gstCtrl.dispose();
    _panCtrl.dispose();
    super.dispose();
  }

  Map<String, dynamic>? _decodeMap(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
    if (value is String) {
      final trimmed = value.trim();
      if (trimmed.startsWith('{') && trimmed.endsWith('}')) {
        try {
          final decoded = jsonDecode(trimmed);
          if (decoded is Map) return Map<String, dynamic>.from(decoded);
        } catch (_) {
          return null;
        }
      }
    }
    return null;
  }

  Map<String, dynamic>? _extractBusinessMap(dynamic body) {
    final root = _decodeMap(body);
    if (root == null) return null;
    final dataNode = _decodeMap(root['data']);
    return _decodeMap(root['business']) ??
        _decodeMap(dataNode?['business']) ??
        dataNode ??
        root;
  }

  String _firstNonEmpty(Map<String, dynamic> map, List<String> keys) {
    for (final key in keys) {
      final value = map[key];
      if (value != null && value.toString().trim().isNotEmpty) {
        return value.toString().trim();
      }
    }
    return '';
  }

  String _formatLabel(String raw) {
    if (raw.trim().isEmpty) return '';
    return raw
        .replaceAll('_', ' ')
        .replaceAll('-', ' ')
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .map((w) => '${w[0].toUpperCase()}${w.substring(1).toLowerCase()}')
        .join(' ');
  }

  String _formatDate(String raw) {
    if (raw.trim().isEmpty) return '';
    final parsed = DateTime.tryParse(raw.trim());
    if (parsed == null) return raw.trim();
    return DateFormat('dd MMM yyyy').format(parsed.toLocal());
  }

  String get _formattedAddressPreview {
    final parts = [
      _streetCtrl.text.trim(),
      _cityCtrl.text.trim(),
      _stateCtrl.text.trim(),
      _postalCtrl.text.trim(),
      _countryCtrl.text.trim(),
    ].where((p) => p.isNotEmpty).toList();
    return parts.join(', ');
  }

  void _applyProfileData(Map<String, dynamic> data) {
    _originalData = Map<String, dynamic>.from(data);

    _nameCtrl.text = _firstNonEmpty(data, ['name', 'business_name']);
    _ownerNameCtrl.text = _firstNonEmpty(data, ['owner_name', 'contact_name']);
    _emailCtrl.text = _firstNonEmpty(data, ['email', 'owner_email']);
    _phoneCtrl.text = _firstNonEmpty(data, ['phone', 'owner_phone']);
    _prefixCtrl.text = _firstNonEmpty(data, ['patient_reg_prefix']);

    _businessType = _firstNonEmpty(data, ['business_type', 'type']);
    _status = _firstNonEmpty(data, ['status']);
    _slug = _firstNonEmpty(data, ['slug']);
    _createdAt = _firstNonEmpty(data, ['created_at']);

    final subscription = _decodeMap(data['subscription']);
    final plan = _decodeMap(subscription?['plan']);
    _subscriptionPlan = _firstNonEmpty(plan ?? <String, dynamic>{}, ['name']);
    if (_subscriptionPlan.isEmpty && subscription != null) {
      _subscriptionPlan = _firstNonEmpty(subscription, ['plan_name']);
    }
    _subscriptionStatus = _firstNonEmpty(subscription ?? <String, dynamic>{}, [
      'status',
    ]);

    final hospitals = data['hospitals'];
    _branchCount = hospitals is List ? hospitals.length : 0;

    // Parse address (handles both structured JSON/Map and plain String)
    final rawAddress = data['address'];
    final addrMap = _decodeMap(rawAddress);
    if (addrMap != null) {
      _addressWasMap = true;
      _originalAddressMap = addrMap;
      _streetCtrl.text = _firstNonEmpty(addrMap, [
        'street',
        'address',
        'address_line_1',
        'line1',
        'line_1',
      ]);
      final line2 = _firstNonEmpty(addrMap, [
        'address_line_2',
        'line2',
        'line_2',
      ]);
      if (line2.isNotEmpty) {
        _streetCtrl.text = _streetCtrl.text.isEmpty
            ? line2
            : '${_streetCtrl.text}, $line2';
      }
      _cityCtrl.text = _firstNonEmpty(addrMap, ['city', 'town']);
      _stateCtrl.text = _firstNonEmpty(addrMap, ['state', 'province']);
      _postalCtrl.text = _firstNonEmpty(addrMap, [
        'pincode',
        'postal_code',
        'zip',
        'zip_code',
      ]);
      _countryCtrl.text = _firstNonEmpty(addrMap, ['country']);
      _latCtrl.text = _firstNonEmpty(data, ['latitude', 'lat']).isNotEmpty
          ? _firstNonEmpty(data, ['latitude', 'lat'])
          : _firstNonEmpty(addrMap, ['latitude', 'lat']);
      _lngCtrl.text =
          _firstNonEmpty(data, ['longitude', 'lng', 'lon']).isNotEmpty
          ? _firstNonEmpty(data, ['longitude', 'lng', 'lon'])
          : _firstNonEmpty(addrMap, ['longitude', 'lng', 'lon']);
    } else {
      _addressWasMap = false;
      _originalAddressMap = <String, dynamic>{};
      _streetCtrl.text = (rawAddress ?? '').toString().trim();
      _cityCtrl.text = _firstNonEmpty(data, ['city']);
      _stateCtrl.text = _firstNonEmpty(data, ['state']);
      _postalCtrl.text = _firstNonEmpty(data, [
        'pincode',
        'postal_code',
        'zip',
      ]);
      _countryCtrl.text = _firstNonEmpty(data, ['country']);
      _latCtrl.text = _firstNonEmpty(data, ['latitude', 'lat']);
      _lngCtrl.text = _firstNonEmpty(data, ['longitude', 'lng', 'lon']);
    }

    // Parse tax details (handles tax_details or taxIds as structured Map or JSON string)
    final taxMap = _decodeMap(data['tax_details'] ?? data['taxIds']);
    if (taxMap != null) {
      _taxWasMap = true;
      _originalTaxMap = taxMap;
      _gstCtrl.text = _firstNonEmpty(taxMap, [
        'gst',
        'gstin',
        'GSTIN',
        'gst_number',
        'tax_id',
      ]);
      _panCtrl.text = _firstNonEmpty(taxMap, [
        'pan',
        'PAN',
        'pan_number',
        'registration_number',
      ]);
    } else {
      _taxWasMap = false;
      _originalTaxMap = <String, dynamic>{};
      _gstCtrl.text = _firstNonEmpty(data, ['gst', 'gstin', 'GSTIN', 'tax_id']);
      _panCtrl.text = _firstNonEmpty(data, ['pan', 'PAN', 'pan_number']);
    }
  }

  Future<void> _loadProfile() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final response = await _api.get(ApiEndpoints.getBusinessProfile);
      final data = _extractBusinessMap(response.data);
      if (data != null && mounted) {
        setState(() => _applyProfileData(data));
      } else if (mounted) {
        setState(() => _loadError = 'Unable to parse business profile data.');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loadError = 'Could not load business profile: $e');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  dynamic _buildAddressPayload() {
    final street = _streetCtrl.text.trim();
    final city = _cityCtrl.text.trim();
    final state = _stateCtrl.text.trim();
    final postal = _postalCtrl.text.trim();
    final country = _countryCtrl.text.trim();

    if (_addressWasMap ||
        city.isNotEmpty ||
        state.isNotEmpty ||
        postal.isNotEmpty ||
        country.isNotEmpty) {
      if (_addressWasMap) {
        final updated = Map<String, dynamic>.from(_originalAddressMap);
        final streetKey =
            updated.containsKey('address') && !updated.containsKey('street')
            ? 'address'
            : (updated.containsKey('line1') && !updated.containsKey('street')
                  ? 'line1'
                  : 'street');
        final postalKey =
            updated.containsKey('postal_code') &&
                !updated.containsKey('pincode')
            ? 'postal_code'
            : (updated.containsKey('zip') && !updated.containsKey('pincode')
                  ? 'zip'
                  : 'pincode');

        updated[streetKey] = street;
        updated['city'] = city;
        updated['state'] = state;
        updated[postalKey] = postal;
        if (country.isNotEmpty || updated.containsKey('country')) {
          updated['country'] = country;
        }
        return updated;
      }
    }
    return _formattedAddressPreview;
  }

  Future<void> _saveProfile() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    try {
      final email = _emailCtrl.text.trim();
      final phone = _phoneCtrl.text.trim();
      final ownerName = _ownerNameCtrl.text.trim();
      final prefix = _prefixCtrl.text.trim();
      final lat = _latCtrl.text.trim();
      final lng = _lngCtrl.text.trim();
      final gst = _gstCtrl.text.trim();
      final pan = _panCtrl.text.trim();

      final payload = <String, dynamic>{
        'name': _nameCtrl.text.trim(),
        'email': email,
        'phone': phone,
        if (ownerName.isNotEmpty || _originalData.containsKey('owner_name'))
          'owner_name': ownerName,
        if (_originalData.containsKey('owner_email')) 'owner_email': email,
        if (_originalData.containsKey('owner_phone')) 'owner_phone': phone,
        'address': _buildAddressPayload(),
        if (prefix.isNotEmpty) 'patient_reg_prefix': prefix,
        if (lat.isNotEmpty) 'latitude': double.tryParse(lat) ?? lat,
        if (lng.isNotEmpty) 'longitude': double.tryParse(lng) ?? lng,
      };

      if (_taxWasMap || gst.isNotEmpty || pan.isNotEmpty) {
        final taxPayload = Map<String, dynamic>.from(_originalTaxMap);
        final gstKey =
            taxPayload.containsKey('gstin') && !taxPayload.containsKey('gst')
            ? 'gstin'
            : 'gst';
        final panKey =
            taxPayload.containsKey('pan_number') &&
                !taxPayload.containsKey('pan')
            ? 'pan_number'
            : 'pan';
        if (gst.isNotEmpty || taxPayload.containsKey(gstKey)) {
          taxPayload[gstKey] = gst;
        }
        if (pan.isNotEmpty || taxPayload.containsKey(panKey)) {
          taxPayload[panKey] = pan;
        }
        payload['tax_details'] = taxPayload;
        payload['taxIds'] = taxPayload;
      }

      final response = await _api.put(
        ApiEndpoints.updateBusinessProfile,
        data: payload,
      );
      final body = response.data;
      final ok =
          response.statusCode != null &&
          response.statusCode! < 300 &&
          !(body is Map && body['status'] == false);

      if (ok) {
        final refreshed = _extractBusinessMap(body);
        if (refreshed != null && refreshed.containsKey('name') && mounted) {
          setState(() => _applyProfileData(refreshed));
        } else if (mounted) {
          setState(() {});
        }
      }

      Get.snackbar(
        ok ? 'Saved' : 'Error',
        ok
            ? 'Business profile updated.'
            : ApiServices.extractErrorMessage(body),
        snackPosition: SnackPosition.BOTTOM,
      );
    } catch (e) {
      Get.snackbar(
        'Error',
        'Failed to save profile: $e',
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final pureDark =
        (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    final headerColor = pureDark
        ? AppTheme.pureDarkSurfaceColor
        : scheme.surface;
    final cardColor = pureDark
        ? AppTheme.pureDarkContainerHigh
        : scheme.surface;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      drawer: RoleBasedDrawer.forScreen(context),
      appBar: AppBar(
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: AppLogoDrawerButton.auto(context),
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        backgroundColor: headerColor,
        foregroundColor: scheme.onSurface,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Business Profile',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              'Clinic Identity, Address & Tax IDs',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
                fontSize: 11,
              ),
            ),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(
            height: 1,
            thickness: 0.8,
            color: borderColor.withValues(alpha: 0.65),
          ),
        ),
        // Preserved Refresh action for reuse (with HapticUtils & theme_aware_app_bar imports):
        // actions: [
        //   AppBarActionButton(
        //     tooltip: 'Refresh',
        //     icon: Icons.refresh_rounded,
        //     onPressed: () {
        //       if (_isLoading) return;
        //       HapticUtils.light();
        //       _loadProfile();
        //     },
        //   ),
        //   const SizedBox(width: 12),
        // ],
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: scheme.primary))
          : _loadError != null && _originalData.isEmpty
          ? _buildErrorState()
          : RefreshIndicator(
              color: scheme.primary,
              onRefresh: _loadProfile,
              child: Form(
                key: _formKey,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                  children: [
                    if (_loadError != null) ...[
                      _buildInlineErrorBanner(),
                      const SizedBox(height: 16),
                    ],
                    _buildHeroCard(),
                    const SizedBox(height: 16),
                    _buildSectionCard(
                      cardColor: cardColor,
                      borderColor: borderColor,
                      isDark: isDark,
                      accent: scheme.primary,
                      icon: Icons.business_rounded,
                      title: 'Business & Contact Details',
                      subtitle:
                          'Primary clinic identity and owner contact info',
                      children: [
                        _buildField(
                          controller: _nameCtrl,
                          label: 'Business / Clinic Name *',
                          icon: Icons.storefront_rounded,
                          isDark: isDark,
                          pureDark: pureDark,
                          onChanged: (_) => setState(() {}),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Business name is required'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        _buildField(
                          controller: _ownerNameCtrl,
                          label: 'Owner / Primary Contact Name',
                          icon: Icons.person_outline_rounded,
                          isDark: isDark,
                          pureDark: pureDark,
                          onChanged: (_) => setState(() {}),
                        ),
                        const SizedBox(height: 12),
                        _buildField(
                          controller: _emailCtrl,
                          label: 'Contact Email',
                          icon: Icons.email_outlined,
                          keyboardType: TextInputType.emailAddress,
                          isDark: isDark,
                          pureDark: pureDark,
                          validator: (v) {
                            final text = (v ?? '').trim();
                            if (text.isEmpty) return null;
                            if (!GetUtils.isEmail(text)) {
                              return 'Enter a valid email address';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: _buildField(
                                controller: _phoneCtrl,
                                label: 'Phone Number',
                                icon: Icons.phone_outlined,
                                keyboardType: TextInputType.phone,
                                isDark: isDark,
                                pureDark: pureDark,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              flex: 2,
                              child: _buildField(
                                controller: _prefixCtrl,
                                label: 'Patient Prefix',
                                icon: Icons.badge_outlined,
                                isDark: isDark,
                                pureDark: pureDark,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _buildSectionCard(
                      cardColor: cardColor,
                      borderColor: borderColor,
                      isDark: isDark,
                      accent: AppTheme.tealAccent,
                      icon: Icons.location_on_outlined,
                      title: 'Address & Coordinates',
                      subtitle: 'Structured clinic address and map coordinates',
                      children: [
                        if (_formattedAddressPreview.isNotEmpty) ...[
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppTheme.tealAccent.withValues(
                                alpha: isDark ? 0.14 : 0.08,
                              ),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: AppTheme.tealAccent.withValues(
                                  alpha: 0.25,
                                ),
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(
                                  Icons.place_rounded,
                                  size: 18,
                                  color: AppTheme.tealAccent,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _formattedAddressPreview,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      height: 1.4,
                                      color: scheme.onSurface,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                        _buildField(
                          controller: _streetCtrl,
                          label: 'Street / Building Address',
                          icon: Icons.home_work_outlined,
                          maxLines: 2,
                          isDark: isDark,
                          pureDark: pureDark,
                          onChanged: (_) => setState(() {}),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _buildField(
                                controller: _cityCtrl,
                                label: 'City',
                                icon: Icons.location_city_rounded,
                                isDark: isDark,
                                pureDark: pureDark,
                                onChanged: (_) => setState(() {}),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _buildField(
                                controller: _stateCtrl,
                                label: 'State',
                                icon: Icons.map_outlined,
                                isDark: isDark,
                                pureDark: pureDark,
                                onChanged: (_) => setState(() {}),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _buildField(
                                controller: _postalCtrl,
                                label: 'Postal / PIN Code',
                                icon: Icons.markunread_mailbox_outlined,
                                isDark: isDark,
                                pureDark: pureDark,
                                onChanged: (_) => setState(() {}),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _buildField(
                                controller: _countryCtrl,
                                label: 'Country',
                                icon: Icons.public_rounded,
                                isDark: isDark,
                                pureDark: pureDark,
                                onChanged: (_) => setState(() {}),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _buildField(
                                controller: _latCtrl,
                                label: 'Latitude',
                                icon: Icons.my_location_rounded,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                      signed: true,
                                    ),
                                isDark: isDark,
                                pureDark: pureDark,
                                validator: (v) {
                                  final text = (v ?? '').trim();
                                  if (text.isEmpty) return null;
                                  final parsed = double.tryParse(text);
                                  if (parsed == null ||
                                      parsed < -90 ||
                                      parsed > 90) {
                                    return 'Invalid latitude';
                                  }
                                  return null;
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _buildField(
                                controller: _lngCtrl,
                                label: 'Longitude',
                                icon: Icons.explore_outlined,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                      signed: true,
                                    ),
                                isDark: isDark,
                                pureDark: pureDark,
                                validator: (v) {
                                  final text = (v ?? '').trim();
                                  if (text.isEmpty) return null;
                                  final parsed = double.tryParse(text);
                                  if (parsed == null ||
                                      parsed < -180 ||
                                      parsed > 180) {
                                    return 'Invalid longitude';
                                  }
                                  return null;
                                },
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _buildSectionCard(
                      cardColor: cardColor,
                      borderColor: borderColor,
                      isDark: isDark,
                      accent: AppTheme.tertiaryColor,
                      icon: Icons.receipt_long_outlined,
                      title: 'Tax & Registration',
                      subtitle: 'Billing tax IDs and compliance metadata',
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: _buildField(
                                controller: _gstCtrl,
                                label: 'GST / Tax ID',
                                icon: Icons.confirmation_number_outlined,
                                isDark: isDark,
                                pureDark: pureDark,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _buildField(
                                controller: _panCtrl,
                                label: 'PAN / Reg. No.',
                                icon: Icons.assignment_ind_outlined,
                                isDark: isDark,
                                pureDark: pureDark,
                              ),
                            ),
                          ],
                        ),
                        if (_extraTaxEntries.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: pureDark
                                  ? AppTheme.pureDarkBackgroundColor
                                  : scheme.surfaceContainerHighest.withValues(
                                      alpha: isDark ? 0.45 : 0.4,
                                    ),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              children: _extraTaxEntries
                                  .map(
                                    (entry) => Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 4,
                                      ),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            _formatLabel(entry.key),
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                                  color:
                                                      scheme.onSurfaceVariant,
                                                ),
                                          ),
                                          const SizedBox(width: 12),
                                          Flexible(
                                            child: Text(
                                              entry.value.toString(),
                                              textAlign: TextAlign.end,
                                              style: theme.textTheme.bodySmall
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 22),
                    SizedBox(
                      height: 50,
                      child: FilledButton.icon(
                        onPressed: _saving ? null : _saveProfile,
                        style: FilledButton.styleFrom(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: _saving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.save_rounded),
                        label: Text(
                          _saving ? 'Saving...' : 'Save Business Profile',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  List<MapEntry<String, dynamic>> get _extraTaxEntries {
    const knownKeys = {
      'gst',
      'gstin',
      'gst_number',
      'tax_id',
      'pan',
      'pan_number',
      'registration_number',
    };
    return _originalTaxMap.entries
        .where(
          (e) =>
              !knownKeys.contains(e.key) &&
              e.value != null &&
              e.value.toString().trim().isNotEmpty,
        )
        .toList();
  }

  Widget _buildHeroCard() {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final displayName = _nameCtrl.text.trim().isEmpty
        ? 'Business Profile'
        : _nameCtrl.text.trim();
    final typeLabel = _businessType.isEmpty
        ? 'Dental Practice'
        : _formatLabel(_businessType);
    final statusLabel = _status.isEmpty ? 'Active' : _formatLabel(_status);
    final isActive = statusLabel.toLowerCase() == 'active';
    final formattedCreated = _formatDate(_createdAt);

    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: isDark
                ? const [
                    Color(0xFF0A1D45),
                    Color(0xFF145BD9),
                    Color(0xFF0284C7),
                  ]
                : const [
                    Color(0xFF0F2D6B),
                    Color(0xFF145BD9),
                    Color(0xFF0EA5E9),
                  ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: isDark
              ? null
              : [
                  BoxShadow(
                    color: scheme.primary.withValues(alpha: 0.22),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
        ),
        child: Stack(
          children: [
            Positioned(
              right: -28,
              top: -32,
              child: IgnorePointer(
                child: Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.08),
                  ),
                ),
              ),
            ),
            Positioned(
              left: -24,
              bottom: -36,
              child: IgnorePointer(
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.05),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          typeLabel.toUpperCase(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color:
                              (isActive
                                      ? AppTheme.successColor
                                      : AppTheme.warningColor)
                                  .withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          statusLabel.toUpperCase(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    displayName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                    ),
                  ),
                  if (_slug.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      '@$_slug',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.8),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (_ownerNameCtrl.text.trim().isNotEmpty)
                        _buildHeroChip(
                          Icons.person_outline_rounded,
                          _ownerNameCtrl.text.trim(),
                        ),
                      if (_branchCount > 0)
                        _buildHeroChip(
                          Icons.local_hospital_outlined,
                          '$_branchCount ${_branchCount == 1 ? 'Branch' : 'Branches'}',
                        ),
                      if (_subscriptionPlan.isNotEmpty)
                        _buildHeroChip(
                          Icons.workspace_premium_outlined,
                          _subscriptionStatus.isNotEmpty
                              ? '$_subscriptionPlan (${_formatLabel(_subscriptionStatus)})'
                              : _subscriptionPlan,
                        ),
                      if (formattedCreated.isNotEmpty)
                        _buildHeroChip(
                          Icons.calendar_today_outlined,
                          'Since $formattedCreated',
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeroChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.white),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionCard({
    required Color cardColor,
    required Color borderColor,
    required bool isDark,
    required Color accent,
    required IconData icon,
    required String title,
    required String subtitle,
    required List<Widget> children,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: isDark ? 0.18 : 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: accent.withValues(alpha: 0.25)),
                ),
                child: Icon(
                  icon,
                  color: isDark
                      ? Color.lerp(accent, Colors.white, 0.25)
                      : accent,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(
            height: 1,
            thickness: 0.7,
            color: borderColor.withValues(alpha: 0.55),
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }

  Widget _buildField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    required bool isDark,
    required bool pureDark,
    int maxLines = 1,
    TextInputType? keyboardType,
    ValueChanged<String>? onChanged,
    String? Function(String?)? validator,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final fillColor = pureDark
        ? AppTheme.pureDarkBackgroundColor
        : (isDark
              ? scheme.surfaceContainerHighest.withValues(alpha: 0.45)
              : AppTheme.lightThemeBackgroundColor.withValues(alpha: 0.6));
    final fieldBorderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;

    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: keyboardType,
      onChanged: onChanged,
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        isDense: true,
        prefixIcon: Icon(icon, size: 19, color: scheme.onSurfaceVariant),
        filled: true,
        fillColor: fillColor,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: BorderSide(color: fieldBorderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: BorderSide(color: fieldBorderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: BorderSide(color: scheme.primary, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 13,
        ),
      ),
    );
  }

  Widget _buildInlineErrorBanner() {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.error.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline_rounded, color: scheme.error),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _loadError ?? '',
              style: theme.textTheme.bodySmall?.copyWith(color: scheme.error),
            ),
          ),
          TextButton(onPressed: _loadProfile, child: const Text('Retry')),
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: scheme.error.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.error_outline_rounded,
                size: 40,
                color: scheme.error,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Unable to load business profile',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _loadError ?? '',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _loadProfile,
              style: FilledButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try Again'),
            ),
          ],
        ),
      ),
    );
  }
}
