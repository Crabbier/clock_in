import 'package:flutter/material.dart';

import '../../data/admin_api.dart';
import '../../data/developer_api.dart';
import '../admin/admin_screen.dart';
import '../../l10n/language_picker.dart';
import '../../l10n/ui_text.dart';
import '../../theme/app_palette.dart';
import '../../widgets/app_logo.dart';
import '../../widgets/app_navigation_rail.dart';

class DeveloperScreen extends StatefulWidget {
  const DeveloperScreen({
    required this.api,
    required this.locale,
    required this.onLocaleChanged,
    super.key,
  });

  final DeveloperApi api;
  final Locale locale;
  final ValueChanged<Locale> onLocaleChanged;

  @override
  State<DeveloperScreen> createState() => _DeveloperScreenState();
}

class _DeveloperScreenState extends State<DeveloperScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  List<Map<String, dynamic>> _organizations = [];
  List<Map<String, dynamic>> _plans = [];
  Map<String, dynamic>? _user;
  bool _isBusy = false;
  bool _isLoading = false;
  String? _error;
  int _selectedPage = 0;

  String _t(String value) => translateUiText(value, widget.locale);

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (_isBusy) return;
    setState(() {
      _isBusy = true;
      _error = null;
    });
    try {
      await widget.api.signIn(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );
      final user = await widget.api.currentUser();
      if (!mounted) return;
      setState(() {
        _user = user;
        _passwordController.clear();
      });
      await _refresh();
    } on DeveloperApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _refresh() async {
    if (_user == null) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        widget.api.organizations(),
        widget.api.plans(),
      ]);
      if (!mounted) return;
      setState(() {
        _organizations = results[0];
        _plans = results[1];
      });
    } on DeveloperApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _signOut() async {
    try {
      await widget.api.signOut();
    } on DeveloperApiException catch (error) {
      _showMessage(error.message);
    }
    if (!mounted) return;
    setState(() {
      _user = null;
      _organizations = [];
      _plans = [];
      _selectedPage = 0;
    });
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _createOrganization() async {
    if (_plans.isEmpty) {
      _showMessage(_t('Create a plan before onboarding a customer.'));
      return;
    }
    final request = await showDialog<_OrganizationDraft>(
      context: context,
      builder: (context) =>
          _OrganizationDialog(plans: _plans, locale: widget.locale),
    );
    if (request == null) return;
    setState(() => _isBusy = true);
    try {
      final result = await widget.api.createOrganization(
        name: request.name,
        slug: request.slug,
        ownerEmail: request.ownerEmail,
        planId: request.planId,
        status: request.status,
        nextPaymentDueUtc: request.nextPaymentDueUtc,
      );
      await _refresh();
      final sent = result['invitation_email_sent'] == true;
      _showMessage(
        sent
            ? _t('Organization created and Owner invitation email sent.')
            : _t(
                'Organization created, but the hosting mail service did not accept the invitation. Use Resend invitation to try again.',
              ),
      );
    } on DeveloperApiException catch (error) {
      _showMessage(error.message);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _editSubscription(Map<String, dynamic> organization) async {
    final current = organization['subscription'] is Map
        ? Map<String, dynamic>.from(organization['subscription'] as Map)
        : <String, dynamic>{};
    final draft = await showDialog<_SubscriptionDraft>(
      context: context,
      builder: (context) => _SubscriptionDialog(
        plans: _plans,
        subscription: current,
        locale: widget.locale,
      ),
    );
    if (draft == null) return;
    setState(() => _isBusy = true);
    try {
      await widget.api.updateSubscription(
        organization['id'] as int,
        planId: draft.planId,
        status: draft.status,
        endsAtUtc: draft.endsAtUtc,
        nextPaymentDueUtc: draft.nextPaymentDueUtc,
        lastPaidAtUtc: draft.lastPaidAtUtc,
      );
      await _refresh();
      _showMessage(_t('Subscription updated.'));
    } on DeveloperApiException catch (error) {
      _showMessage(error.message);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _resendInvitation(Map<String, dynamic> organization) async {
    setState(() => _isBusy = true);
    try {
      final sent = await widget.api.resendOwnerInvitation(
        organization['id'] as int,
      );
      _showMessage(
        sent
            ? _t('Owner invitation email sent.')
            : _t('The hosting mail service did not accept the invitation.'),
      );
    } on DeveloperApiException catch (error) {
      _showMessage(error.message);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _editPlan({Map<String, dynamic>? plan}) async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => _PlanDialog(plan: plan, locale: widget.locale),
    );
    if (result == null) return;
    setState(() => _isBusy = true);
    try {
      if (plan == null) {
        await widget.api.createPlan(result);
      } else {
        await widget.api.updatePlan(plan['id'] as int, result);
      }
      await _refresh();
      _showMessage(plan == null ? _t('Plan created') : _t('Plan updated'));
    } on DeveloperApiException catch (error) {
      _showMessage(error.message);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_user == null) return _buildSignIn();
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 900;
        return Scaffold(
          appBar: AppBar(
            toolbarHeight: 68,
            titleSpacing: wide ? 24 : 16,
            title: wide
                ? Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _t('Developer console'),
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: AppPalette.text,
                        ),
                      ),
                      Text(
                        _user?['email'] as String? ?? '',
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(color: AppPalette.textMuted),
                      ),
                    ],
                  )
                : const AppLogo(variant: AppLogoVariant.markNavy, height: 34),
            actions: [
              if (wide)
                LanguagePicker(
                  compact: true,
                  locale: widget.locale,
                  onChanged: widget.onLocaleChanged,
                ),
              if (wide)
                IconButton(
                  tooltip: _t('Refresh'),
                  onPressed: _isBusy || _isLoading ? null : _refresh,
                  icon: const Icon(Icons.refresh),
                ),
              if (wide)
                TextButton.icon(
                  onPressed: _isBusy ? null : _signOut,
                  icon: const Icon(Icons.logout),
                  label: Text(_t('Sign out')),
                )
              else
                PopupMenuButton<String>(
                  tooltip: _t('More options'),
                  onSelected: (value) {
                    switch (value) {
                      case 'refresh':
                        if (!_isBusy && !_isLoading) _refresh();
                        break;
                      case 'signout':
                        if (!_isBusy) _signOut();
                        break;
                      default:
                        widget.onLocaleChanged(Locale(value));
                        break;
                    }
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem(value: 'en', child: Text('English')),
                    const PopupMenuItem(value: 'fr', child: Text('Français')),
                    const PopupMenuItem(value: 'es', child: Text('Español')),
                    PopupMenuItem(value: 'refresh', child: Text(_t('Refresh'))),
                    PopupMenuItem(
                      value: 'signout',
                      child: Text(_t('Sign out')),
                    ),
                  ],
                ),
              const SizedBox(width: 8),
            ],
          ),
          body: Row(
            children: [
              if (wide)
                AppNavigationRail(
                  extended: constraints.maxWidth >= 1100,
                  selectedIndex: _selectedPage,
                  onDestinationSelected: (index) =>
                      setState(() => _selectedPage = index),
                  destinations: [
                    AppNavigationItem(
                      icon: Icons.business_outlined,
                      selectedIcon: Icons.business,
                      label: Text(_t('Customers')),
                    ),
                    AppNavigationItem(
                      icon: Icons.sell_outlined,
                      selectedIcon: Icons.sell,
                      label: Text(_t('Plans')),
                    ),
                  ],
                ),
              Expanded(
                child: _selectedPage == 0
                    ? _buildOrganizations()
                    : _buildPlans(),
              ),
            ],
          ),
          bottomNavigationBar: wide
              ? null
              : AppBottomNavigationBar(
                  selectedIndex: _selectedPage,
                  onDestinationSelected: (index) =>
                      setState(() => _selectedPage = index),
                  destinations: [
                    AppNavigationItem(
                      icon: Icons.business_outlined,
                      selectedIcon: Icons.business,
                      label: Text(_t('Customers')),
                    ),
                    AppNavigationItem(
                      icon: Icons.sell_outlined,
                      selectedIcon: Icons.sell,
                      label: Text(_t('Plans')),
                    ),
                  ],
                ),
        );
      },
    );
  }

  Widget _buildSignIn() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 600;
        return Scaffold(
          appBar: AppBar(
            toolbarHeight: 68,
            titleSpacing: wide ? 24 : 16,
            title: wide
                ? Text(
                    _t('Developer console'),
                    style: Theme.of(
                      context,
                    ).textTheme.titleLarge?.copyWith(color: AppPalette.text),
                  )
                : const SizedBox.shrink(),
            actions: [
              if (wide)
                LanguagePicker(
                  compact: true,
                  locale: widget.locale,
                  onChanged: widget.onLocaleChanged,
                ),
              if (wide) const SizedBox(width: 8),
            ],
          ),
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: AutofillGroup(
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (!wide) ...[
                              Align(
                                alignment: Alignment.centerRight,
                                child: LanguagePicker(
                                  compact: true,
                                  locale: widget.locale,
                                  onChanged: widget.onLocaleChanged,
                                ),
                              ),
                              const SizedBox(height: 8),
                            ],
                            const Center(
                              child: AppLogo(
                                variant: AppLogoVariant.lockupNavy,
                                height: 72,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              _t('Internal access only'),
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _t(
                                'Sign in with a developer account. Customer accounts cannot access this console.',
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 24),
                            TextField(
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              autofillHints: const [AutofillHints.username],
                              decoration: InputDecoration(
                                labelText: _t('Email address'),
                                prefixIcon: const Icon(Icons.email_outlined),
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _passwordController,
                              obscureText: true,
                              autofillHints: const [AutofillHints.password],
                              onSubmitted: (_) => _signIn(),
                              decoration: InputDecoration(
                                labelText: _t('Password'),
                                prefixIcon: const Icon(Icons.lock_outline),
                              ),
                            ),
                            if (_error != null) ...[
                              const SizedBox(height: 12),
                              Text(
                                _error!,
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.error,
                                ),
                              ),
                            ],
                            const SizedBox(height: 20),
                            FilledButton.icon(
                              onPressed: _isBusy ? null : _signIn,
                              icon: _isBusy
                                  ? const SizedBox.square(
                                      dimension: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.login),
                              label: Text(_t('Sign in')),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildOrganizations() {
    final activeCount = _organizations
        .where(
          (organization) =>
              (organization['subscription'] as Map?)?['status'] == 'active',
        )
        .length;
    final dueCount = _organizations.where(_isDueSoon).length;
    return _pageContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _pageHeading(
            title: _t('Customers'),
            subtitle: _t(
              'Manage organizations, Owners, subscription plans, and manual billing dates.',
            ),
            action: FilledButton.icon(
              onPressed: _isBusy ? null : _createOrganization,
              icon: const Icon(Icons.add),
              label: Text(_t('Add organization')),
            ),
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _MetricCard(
                label: _t('Organizations'),
                value: '${_organizations.length}',
                icon: Icons.business,
              ),
              _MetricCard(
                label: _t('Active subscriptions'),
                value: '$activeCount',
                icon: Icons.check_circle_outline,
              ),
              _MetricCard(
                label: _t('Due in 30 days'),
                value: '$dueCount',
                icon: Icons.event,
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (_error != null) _ErrorBanner(message: _error!),
          if (_isLoading)
            const LinearProgressIndicator()
          else if (_organizations.isEmpty)
            _EmptyState(
              title: _t('No organizations yet'),
              message: _t('Add an organization to start onboarding customers.'),
              icon: Icons.business_outlined,
            )
          else
            Expanded(
              child: ListView.separated(
                itemCount: _organizations.length,
                separatorBuilder: (context, index) =>
                    const SizedBox(height: 12),
                itemBuilder: (context, index) =>
                    _organizationCard(_organizations[index]),
              ),
            ),
        ],
      ),
    );
  }

  bool _isDueSoon(Map<String, dynamic> organization) {
    final subscription = organization['subscription'];
    if (subscription is! Map ||
        subscription['next_payment_due_at_utc'] is! String) {
      return false;
    }
    final due = _parseDate(subscription['next_payment_due_at_utc']);
    if (due == null) return false;
    final now = DateTime.now();
    return !due.isBefore(DateTime(now.year, now.month, now.day)) &&
        due.isBefore(DateTime(now.year, now.month, now.day + 31));
  }

  Widget _organizationCard(Map<String, dynamic> organization) {
    final subscription = organization['subscription'] is Map
        ? Map<String, dynamic>.from(organization['subscription'] as Map)
        : <String, dynamic>{};
    final planId = subscription['plan_id'];
    final plan = _plans.cast<Map<String, dynamic>?>().firstWhere(
      (candidate) => candidate?['id'] == planId,
      orElse: () => null,
    );
    final status = subscription['status'] as String? ?? 'none';
    final locations = organization['active_locations'] ?? 0;
    final employees = organization['active_employees'] ?? 0;
    final ownerEmail = organization['owner_email'] as String? ?? '';
    final hasOwner = ownerEmail.isNotEmpty;
    final ownerActive =
        hasOwner &&
        (organization['owner_active'] == true ||
            organization['owner_active'] == 1);
    final due = _formatDate(subscription['next_payment_due_at_utc']);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              runSpacing: 8,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      organization['name'] as String? ?? _t('Organization'),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${organization['slug'] ?? ''} · ${_t('Owner')}: ${ownerEmail.isEmpty ? '—' : ownerEmail}',
                    ),
                    const SizedBox(height: 4),
                    Text(
                      !hasOwner
                          ? _t('No Owner account')
                          : ownerActive
                          ? _t('Owner account active')
                          : _t('Owner invitation pending'),
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                  ],
                ),
                _StatusChip(status: status, label: _statusLabel(status, _t)),
              ],
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 20,
              runSpacing: 8,
              children: [
                _InfoText(
                  label: _t('Plan'),
                  value: plan?['name'] as String? ?? _t('No active plan'),
                ),
                _InfoText(
                  label: _t('Locations'),
                  value: '$locations / ${_limit(plan?['max_locations'], _t)}',
                ),
                _InfoText(
                  label: _t('Active employees'),
                  value:
                      '$employees / ${_limit(plan?['max_active_employees'], _t)}',
                ),
                _InfoText(label: _t('Next payment due'), value: due),
              ],
            ),
            const Divider(height: 28),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: _isBusy
                      ? null
                      : () => _editSubscription(organization),
                  icon: const Icon(Icons.edit_calendar_outlined),
                  label: Text(_t('Manage subscription')),
                ),
                if (hasOwner && !ownerActive)
                  OutlinedButton.icon(
                    onPressed: _isBusy
                        ? null
                        : () => _resendInvitation(organization),
                    icon: const Icon(Icons.mark_email_unread_outlined),
                    label: Text(_t('Resend Owner invitation')),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlans() {
    return _pageContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _pageHeading(
            title: _t('Plans'),
            subtitle: _t(
              'Add plans, set usage limits, and choose included features.',
            ),
            action: FilledButton.icon(
              onPressed: _isBusy ? null : () => _editPlan(),
              icon: const Icon(Icons.add),
              label: Text(_t('Add plan')),
            ),
          ),
          const SizedBox(height: 20),
          if (_error != null) _ErrorBanner(message: _error!),
          if (_isLoading)
            const LinearProgressIndicator()
          else if (_plans.isEmpty)
            _EmptyState(
              title: _t('No plans yet'),
              message: _t('Create a plan before onboarding a customer.'),
              icon: Icons.sell_outlined,
            )
          else
            Expanded(
              child: ListView.separated(
                itemCount: _plans.length,
                separatorBuilder: (context, index) =>
                    const SizedBox(height: 12),
                itemBuilder: (context, index) => _planCard(_plans[index]),
              ),
            ),
        ],
      ),
    );
  }

  Widget _planCard(Map<String, dynamic> plan) {
    final active = plan['is_active'] == true || plan['is_active'] == 1;
    final price = plan['monthly_price_cents'] is num
        ? ((plan['monthly_price_cents'] as num) / 100).toStringAsFixed(2)
        : null;
    final currency = plan['currency_code'] as String? ?? 'CAD';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  child: Icon(active ? Icons.sell : Icons.sell_outlined),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        plan['name'] as String? ?? '',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      Text(plan['code'] as String? ?? ''),
                    ],
                  ),
                ),
                Chip(
                  label: Text(active ? _t('Active') : _t('Inactive')),
                  visualDensity: VisualDensity.compact,
                ),
                IconButton(
                  tooltip: _t('Edit plan'),
                  onPressed: _isBusy ? null : () => _editPlan(plan: plan),
                  icon: const Icon(Icons.edit_outlined),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 20,
              runSpacing: 8,
              children: [
                _InfoText(
                  label: _t('Locations'),
                  value: _limit(plan['max_locations'], _t),
                ),
                _InfoText(
                  label: _t('Active employees'),
                  value: _limit(plan['max_active_employees'], _t),
                ),
                _InfoText(
                  label: _t('Monthly price'),
                  value: price == null
                      ? _t('Price not set')
                      : '$currency $price / ${_t('month')}',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _pageContainer({required Widget child}) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: child,
        ),
      ),
    );
  }

  Widget _pageHeading({
    required String title,
    required String subtitle,
    required Widget action,
  }) {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      runSpacing: 12,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 4),
            Text(subtitle),
          ],
        ),
        action,
      ],
    );
  }

  String _limit(dynamic value, String Function(String) translate) {
    if (value == null) return translate('Unlimited');
    return value.toString();
  }

  String _formatDate(dynamic value) {
    if (value is! String || value.isEmpty) return _t('Not set');
    final date = DateTime.tryParse(value);
    if (date == null) return value;
    return '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }
}

class _OrganizationDraft {
  const _OrganizationDraft({
    required this.name,
    required this.slug,
    required this.ownerEmail,
    required this.planId,
    required this.status,
    this.nextPaymentDueUtc,
  });

  final String name;
  final String slug;
  final String ownerEmail;
  final int planId;
  final String status;
  final String? nextPaymentDueUtc;
}

class _SubscriptionDraft {
  const _SubscriptionDraft({
    required this.planId,
    required this.status,
    this.endsAtUtc,
    this.nextPaymentDueUtc,
    this.lastPaidAtUtc,
  });

  final int planId;
  final String status;
  final String? endsAtUtc;
  final String? nextPaymentDueUtc;
  final String? lastPaidAtUtc;
}

class _OrganizationDialog extends StatefulWidget {
  const _OrganizationDialog({required this.plans, required this.locale});

  final List<Map<String, dynamic>> plans;
  final Locale locale;

  @override
  State<_OrganizationDialog> createState() => _OrganizationDialogState();
}

class _OrganizationDialogState extends State<_OrganizationDialog> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _slug = TextEditingController();
  final _email = TextEditingController();
  int? _planId;
  String _status = 'trialing';
  DateTime? _dueDate;
  bool _slugEdited = false;

  String _t(String value) => translateUiText(value, widget.locale);

  @override
  void dispose() {
    _name.dispose();
    _slug.dispose();
    _email.dispose();
    super.dispose();
  }

  void _syncSlug(String name) {
    if (_slugEdited) return;
    final value = name
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    _slug.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
  }

  Future<void> _selectDueDate() async {
    final now = DateTime.now();
    final value = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 10),
    );
    if (value != null) setState(() => _dueDate = value);
  }

  @override
  Widget build(BuildContext context) {
    final activePlans = widget.plans
        .where((plan) => plan['is_active'] == true || plan['is_active'] == 1)
        .toList();
    final defaultPlanId = activePlans.isEmpty
        ? null
        : (activePlans.first['id'] as int);
    final planId = _planId ?? defaultPlanId;
    return AlertDialog(
      title: Text(_t('Add organization')),
      content: SizedBox(
        width: 520,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _name,
                  decoration: InputDecoration(
                    labelText: _t('Organization name'),
                  ),
                  onChanged: _syncSlug,
                  validator: (value) => value == null || value.trim().isEmpty
                      ? _t('Enter an organization name.')
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _slug,
                  decoration: InputDecoration(labelText: _t('URL slug')),
                  onChanged: (_) => _slugEdited = true,
                  validator: (value) {
                    if (value == null ||
                        !RegExp(
                          r'^[a-z0-9](?:[a-z0-9-]{0,98}[a-z0-9])?$',
                        ).hasMatch(value)) {
                      return _t(
                        'Use lowercase letters, numbers, and internal hyphens.',
                      );
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(
                    labelText: _t('Owner email'),
                    helperText: _t(
                      'The Owner will receive a one-time invitation link.',
                    ),
                  ),
                  validator: (value) {
                    final email = value?.trim() ?? '';
                    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)
                        ? null
                        : _t('Enter a valid email address.');
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: planId,
                  decoration: InputDecoration(labelText: _t('Plan')),
                  items: activePlans
                      .map(
                        (plan) => DropdownMenuItem<int>(
                          value: plan['id'] as int,
                          child: Text(plan['name'] as String),
                        ),
                      )
                      .toList(),
                  onChanged: (value) => setState(() => _planId = value),
                  validator: (value) =>
                      value == null ? _t('Choose a plan.') : null,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _status,
                  decoration: InputDecoration(
                    labelText: _t('Subscription status'),
                  ),
                  items: const ['trialing', 'active', 'past_due', 'canceled']
                      .map(
                        (status) => DropdownMenuItem(
                          value: status,
                          child: Text(_statusLabel(status, _t)),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _status = value);
                    }
                  },
                ),
                const SizedBox(height: 12),
                _DateButton(
                  label: _t('Next payment due'),
                  value: _dueDate,
                  onPressed: _selectDueDate,
                  onClear: () => setState(() => _dueDate = null),
                  locale: widget.locale,
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(_t('Cancel')),
        ),
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.pop(
              context,
              _OrganizationDraft(
                name: _name.text.trim(),
                slug: _slug.text.trim(),
                ownerEmail: _email.text.trim(),
                planId: planId!,
                status: _status,
                nextPaymentDueUtc: _dateUtc(_dueDate),
              ),
            );
          },
          child: Text(_t('Create and invite Owner')),
        ),
      ],
    );
  }
}

class _SubscriptionDialog extends StatefulWidget {
  const _SubscriptionDialog({
    required this.plans,
    required this.subscription,
    required this.locale,
  });

  final List<Map<String, dynamic>> plans;
  final Map<String, dynamic> subscription;
  final Locale locale;

  @override
  State<_SubscriptionDialog> createState() => _SubscriptionDialogState();
}

class _SubscriptionDialogState extends State<_SubscriptionDialog> {
  int? _planId;
  String? _status;
  DateTime? _endsAt;
  DateTime? _nextDue;
  DateTime? _lastPaid;

  String _t(String value) => translateUiText(value, widget.locale);

  @override
  void initState() {
    super.initState();
    _planId = (widget.subscription['plan_id'] as num?)?.toInt();
    _status = widget.subscription['status'] as String? ?? 'active';
    _endsAt = _parseDate(widget.subscription['ends_at_utc']);
    _nextDue = _parseDate(widget.subscription['next_payment_due_at_utc']);
    _lastPaid = _parseDate(widget.subscription['last_paid_at_utc']);
  }

  Future<void> _pick(DateTime? current, ValueChanged<DateTime?> change) async {
    final now = DateTime.now();
    final value = await showDatePicker(
      context: context,
      initialDate: current ?? now,
      firstDate: DateTime(now.year - 10),
      lastDate: DateTime(now.year + 10),
    );
    if (value != null) change(value);
  }

  @override
  Widget build(BuildContext context) {
    final activePlans = widget.plans
        .where((plan) => plan['is_active'] == true || plan['is_active'] == 1)
        .toList();
    return AlertDialog(
      title: Text(_t('Manage subscription')),
      content: SizedBox(
        width: 500,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                initialValue: activePlans.any((plan) => plan['id'] == _planId)
                    ? _planId
                    : null,
                decoration: InputDecoration(labelText: _t('Plan')),
                items: activePlans
                    .map(
                      (plan) => DropdownMenuItem<int>(
                        value: (plan['id'] as num).toInt(),
                        child: Text(plan['name'] as String),
                      ),
                    )
                    .toList(),
                onChanged: (value) => setState(() => _planId = value),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _status,
                decoration: InputDecoration(
                  labelText: _t('Subscription status'),
                ),
                items: const ['trialing', 'active', 'past_due', 'canceled']
                    .map(
                      (status) => DropdownMenuItem(
                        value: status,
                        child: Text(_statusLabel(status, _t)),
                      ),
                    )
                    .toList(),
                onChanged: (value) => setState(() => _status = value),
              ),
              const SizedBox(height: 12),
              _dateField('Subscription ends', _endsAt, (value) {
                setState(() => _endsAt = value);
              }),
              _dateField('Next payment due', _nextDue, (value) {
                setState(() => _nextDue = value);
              }),
              _dateField('Last payment received', _lastPaid, (value) {
                setState(() => _lastPaid = value);
              }),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(_t('Cancel')),
        ),
        FilledButton(
          onPressed: _planId == null || _status == null
              ? null
              : () => Navigator.pop(
                  context,
                  _SubscriptionDraft(
                    planId: _planId!,
                    status: _status!,
                    endsAtUtc: _dateUtc(_endsAt),
                    nextPaymentDueUtc: _dateUtc(_nextDue),
                    lastPaidAtUtc: _dateUtc(_lastPaid),
                  ),
                ),
          child: Text(_t('Save subscription')),
        ),
      ],
    );
  }

  Widget _dateField(
    String label,
    DateTime? value,
    ValueChanged<DateTime?> change,
  ) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: _DateButton(
        label: _t(label),
        value: value,
        onPressed: () => _pick(value, change),
        onClear: () => change(null),
        locale: widget.locale,
      ),
    );
  }
}

class _PlanDialog extends StatefulWidget {
  const _PlanDialog({required this.locale, this.plan});

  final Locale locale;
  final Map<String, dynamic>? plan;

  @override
  State<_PlanDialog> createState() => _PlanDialogState();
}

class _PlanDialogState extends State<_PlanDialog> {
  static const _availableFeatures = <String, String>{
    'location_verification': 'GPS location verification',
    'schedule_calendar': 'Admin schedule calendar',
    'daily_gross_estimates': 'Daily gross estimates',
    'payroll_export': 'Payroll period approval and export',
    'clock_in_photos': 'Clock-in photo verification',
  };

  final _formKey = GlobalKey<FormState>();
  late final _code = TextEditingController(
    text: widget.plan?['code'] as String? ?? '',
  );
  late final _name = TextEditingController(
    text: widget.plan?['name'] as String? ?? '',
  );
  late final _locations = TextEditingController(
    text: widget.plan?['max_locations']?.toString() ?? '',
  );
  late final _employees = TextEditingController(
    text: widget.plan?['max_active_employees']?.toString() ?? '',
  );
  late final _price = TextEditingController(
    text: widget.plan?['monthly_price_cents'] is num
        ? ((widget.plan!['monthly_price_cents'] as num) / 100).toStringAsFixed(
            2,
          )
        : '',
  );
  late final _currency = TextEditingController(
    text: widget.plan?['currency_code'] as String? ?? 'CAD',
  );
  late bool _isActive =
      widget.plan == null ||
      widget.plan?['is_active'] == true ||
      widget.plan?['is_active'] == 1;
  late final Set<String> _featureCodes =
      (widget.plan?['feature_codes'] as List? ?? const [])
          .whereType<String>()
          .toSet();
  String? _localError;

  String _t(String value) => translateUiText(value, widget.locale);

  @override
  void dispose() {
    _code.dispose();
    _name.dispose();
    _locations.dispose();
    _employees.dispose();
    _price.dispose();
    _currency.dispose();
    super.dispose();
  }

  int? _limitValue(String value) {
    if (value.trim().isEmpty) return null;
    final parsed = int.tryParse(value.trim());
    if (parsed == null || parsed < 1) throw const FormatException();
    return parsed;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.plan == null ? _t('Add plan') : _t('Edit plan')),
      content: SizedBox(
        width: 500,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _code,
                  readOnly: widget.plan != null,
                  decoration: InputDecoration(
                    labelText: _t('Plan code'),
                    helperText: _t(
                      'Lowercase identifier; cannot be changed later.',
                    ),
                  ),
                  validator: (value) =>
                      value == null ||
                          !RegExp(
                            r'^[a-z0-9][a-z0-9-]{0,62}[a-z0-9]$',
                          ).hasMatch(value)
                      ? _t('Use 2-64 lowercase letters, numbers, or hyphens.')
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _name,
                  decoration: InputDecoration(labelText: _t('Plan name')),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? _t('Enter a plan name.')
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _locations,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: _t('Maximum locations'),
                    helperText: _t('Leave empty for unlimited.'),
                  ),
                  validator: _validateLimit,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _employees,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: _t('Maximum active employees'),
                    helperText: _t('Leave empty for unlimited.'),
                  ),
                  validator: _validateLimit,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _price,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: _t('Monthly price'),
                          prefixText: '\$ ',
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return null;
                          }
                          final price = double.tryParse(value);
                          return price == null || price < 0
                              ? _t('Enter a valid non-negative price.')
                              : null;
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    SizedBox(
                      width: 100,
                      child: TextFormField(
                        controller: _currency,
                        textCapitalization: TextCapitalization.characters,
                        maxLength: 3,
                        decoration: InputDecoration(
                          labelText: _t('Currency'),
                          counterText: '',
                        ),
                        validator: (value) =>
                            value == null ||
                                !RegExp(r'^[A-Za-z]{3}$').hasMatch(value)
                            ? _t('Use a 3-letter currency code.')
                            : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _t('Plan features'),
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                for (final feature in _availableFeatures.entries)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(_t(feature.value)),
                    value: _featureCodes.contains(feature.key),
                    onChanged: (enabled) {
                      setState(() {
                        if (enabled) {
                          _featureCodes.add(feature.key);
                        } else {
                          _featureCodes.remove(feature.key);
                        }
                      });
                    },
                  ),
                if (widget.plan != null)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(_t('Plan active')),
                    value: _isActive,
                    onChanged: (value) => setState(() => _isActive = value),
                  ),
                if (_localError != null)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      _localError!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(_t('Cancel')),
        ),
        FilledButton(onPressed: _save, child: Text(_t('Save plan'))),
      ],
    );
  }

  String? _validateLimit(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final parsed = int.tryParse(value.trim());
    return parsed == null || parsed < 1
        ? _t('Enter a positive whole number or leave empty.')
        : null;
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    try {
      final price = _price.text.trim().isEmpty
          ? null
          : (double.parse(_price.text.trim()) * 100).round();
      final result = <String, dynamic>{
        'code': _code.text.trim(),
        'name': _name.text.trim(),
        'max_locations': _limitValue(_locations.text),
        'max_active_employees': _limitValue(_employees.text),
        'monthly_price_cents': price,
        'currency_code': _currency.text.trim().toUpperCase(),
        'is_active': _isActive,
        'feature_codes': _featureCodes.toList()..sort(),
      };
      Navigator.pop(context, result);
    } on FormatException {
      setState(() => _localError = _t('Enter valid limits and price.'));
    }
  }
}

class OwnerInvitationScreen extends StatefulWidget {
  const OwnerInvitationScreen({
    required this.api,
    required this.token,
    required this.locale,
    required this.onLocaleChanged,
    super.key,
  });

  final DeveloperApi api;
  final String token;
  final Locale locale;
  final ValueChanged<Locale> onLocaleChanged;

  @override
  State<OwnerInvitationScreen> createState() => _OwnerInvitationScreenState();
}

class _OwnerInvitationScreenState extends State<OwnerInvitationScreen> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  bool _accepted = false;
  String? _error;

  String _t(String value) => translateUiText(value, widget.locale);

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _accept() async {
    if (_busy) return;
    if (_password.text.length < 12) {
      setState(() => _error = _t('Use at least 12 characters.'));
      return;
    }
    if (_password.text != _confirm.text) {
      setState(() => _error = _t('Passwords do not match.'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.api.acceptInvitation(
        token: widget.token,
        password: _password.text,
      );
      if (mounted) setState(() => _accepted = true);
    } on DeveloperApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const SizedBox.shrink()),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: _accepted ? _acceptedContent() : _acceptForm(),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _acceptedContent() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: LanguagePicker(
            compact: true,
            locale: widget.locale,
            onChanged: widget.onLocaleChanged,
          ),
        ),
        const SizedBox(height: 8),
        const Icon(Icons.verified_outlined, size: 52),
        const SizedBox(height: 16),
        Text(
          _t('Invitation accepted'),
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        Text(
          _t(
            'Your Owner account is ready. You can now sign in to the admin portal.',
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: () {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute<void>(
                builder: (context) => AdminScreen(
                  api: AdminApi(baseUrl: widget.api.baseUrl),
                  locale: widget.locale,
                  onLocaleChanged: widget.onLocaleChanged,
                ),
              ),
            );
          },
          child: Text(_t('Continue to sign in')),
        ),
      ],
    );
  }

  Widget _acceptForm() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: LanguagePicker(
            compact: true,
            locale: widget.locale,
            onChanged: widget.onLocaleChanged,
          ),
        ),
        const SizedBox(height: 8),
        const Icon(Icons.mail_lock_outlined, size: 48),
        const SizedBox(height: 16),
        Text(
          _t('Set up your Owner account'),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        Text(
          _t('Create a password with at least 12 characters.'),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 20),
        TextField(
          controller: _password,
          obscureText: true,
          decoration: InputDecoration(labelText: _t('New password')),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _confirm,
          obscureText: true,
          onSubmitted: (_) => _accept(),
          decoration: InputDecoration(labelText: _t('Confirm password')),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
        const SizedBox(height: 20),
        FilledButton(
          onPressed: _busy ? null : _accept,
          child: _busy
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(_t('Accept invitation')),
        ),
      ],
    );
  }
}

class _DateButton extends StatelessWidget {
  const _DateButton({
    required this.label,
    required this.value,
    required this.onPressed,
    required this.onClear,
    required this.locale,
  });

  final String label;
  final DateTime? value;
  final VoidCallback onPressed;
  final VoidCallback onClear;
  final Locale locale;

  @override
  Widget build(BuildContext context) {
    final text = value == null
        ? translateUiText('Not set', locale)
        : _dateUtc(value)!.substring(0, 10);
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: onPressed,
            icon: const Icon(Icons.calendar_today_outlined),
            label: Text('$label: $text'),
          ),
        ),
        if (value != null)
          IconButton(
            tooltip: translateUiText('Clear date', locale),
            onPressed: onClear,
            icon: const Icon(Icons.close),
          ),
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 220,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              CircleAvatar(child: Icon(icon)),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(value, style: Theme.of(context).textTheme.headlineSmall),
                  Text(label),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoText extends StatelessWidget {
  const _InfoText({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 190,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelMedium),
          const SizedBox(height: 4),
          Text(value, style: Theme.of(context).textTheme.titleMedium),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status, required this.label});

  final String status;
  final String label;

  @override
  Widget build(BuildContext context) {
    final (backgroundColor, foregroundColor) = switch (status) {
      'active' => (AppPalette.successSoft, AppPalette.success),
      'trialing' => (AppPalette.infoSoft, AppPalette.info),
      'past_due' => (AppPalette.warningSoft, AppPalette.warning),
      'canceled' => (AppPalette.errorSoft, AppPalette.error),
      _ => (AppPalette.canvas, AppPalette.textMuted),
    };
    return Chip(
      label: Text(label, style: TextStyle(color: foregroundColor)),
      backgroundColor: backgroundColor,
      visualDensity: VisualDensity.compact,
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.title,
    required this.message,
    required this.icon,
  });

  final String title;
  final String message;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48),
            const SizedBox(height: 12),
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 6),
            Text(message, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        message,
        style: TextStyle(color: Theme.of(context).colorScheme.onErrorContainer),
      ),
    );
  }
}

DateTime? _parseDate(dynamic value) {
  if (value is! String || value.isEmpty) return null;
  final datePart = value.length >= 10 ? value.substring(0, 10) : value;
  final date = DateTime.tryParse(datePart);
  if (date == null) return null;
  return DateTime(date.year, date.month, date.day);
}

String? _dateUtc(DateTime? value) {
  if (value == null) return null;
  final date = DateTime.utc(value.year, value.month, value.day);
  return '${date.toIso8601String().substring(0, 10)}T00:00:00Z';
}

String _statusLabel(String status, String Function(String) translate) {
  return switch (status) {
    'trialing' => translate('Trial'),
    'active' => translate('Active'),
    'past_due' => translate('Past due'),
    'canceled' => translate('Canceled'),
    _ => translate('No subscription'),
  };
}
