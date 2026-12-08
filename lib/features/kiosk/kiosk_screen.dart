import '../../l10n/ui_text.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/attendance_api.dart';
import '../../location/device_location_service.dart';
import '../../l10n/language_picker.dart';

class KioskScreen extends StatefulWidget {
  const KioskScreen({
    required this.api,
    required this.locationService,
    required this.locale,
    required this.onLocaleChanged,
    super.key,
  });

  final AttendanceApi api;
  final DeviceLocationService locationService;
  final Locale locale;
  final ValueChanged<Locale> onLocaleChanged;

  @override
  State<KioskScreen> createState() => _KioskScreenState();
}

class _KioskScreenState extends State<KioskScreen> {
  static const _pinLength = 6;

  String _pin = '';
  String? _message;
  bool _isSuccess = false;
  bool _isSubmitting = false;
  DateTime _now = DateTime.now();
  Timer? _clockTimer;

  bool get _canSubmit =>
      _pin.length == _pinLength &&
      !_isSubmitting &&
      widget.api.baseUrl.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    _clockTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) {
        setState(() => _now = DateTime.now());
      }
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    super.dispose();
  }

  void _appendDigit(String digit) {
    if (_isSubmitting || _pin.length == _pinLength) return;
    setState(() {
      _pin += digit;
      _message = null;
    });
  }

  void _deleteDigit() {
    if (_isSubmitting || _pin.isEmpty) return;
    setState(() {
      _pin = _pin.substring(0, _pin.length - 1);
      _message = null;
    });
  }

  Future<void> _submit() async {
    if (!_canSubmit) return;
    final pin = _pin;
    setState(() {
      _isSubmitting = true;
      _pin = '';
      _message = 'Checking your employee code…';
      _isSuccess = false;
    });

    try {
      final clockContext = await widget.api.clockContext(pin: pin);
      if (clockContext.locations.isEmpty) {
        throw const ClockApiException(
          'Your employee profile is not assigned to an active work location.',
        );
      }
      String action;
      switch (clockContext.shiftStatus) {
        case null:
          action = 'clock_in';
          break;
        case 'on_break':
          final endBreak = await _confirmEndBreak();
          if (endBreak != true) {
            if (mounted) setState(() => _message = 'Break action cancelled.');
            return;
          }
          action = 'break_end';
          break;
        case 'working':
          final selectedAction = await _selectAttendanceAction();
          if (selectedAction == null) {
            if (mounted) {
              setState(
                () => _message = 'Choose an attendance action to continue.',
              );
            }
            return;
          }
          action = selectedAction;
          break;
        default:
          throw const ClockApiException(
            'The server returned an invalid attendance status.',
          );
      }

      if (action == 'break_start' || action == 'break_end') {
        if (mounted) setState(() => _message = 'Recording your attendance…');
        final result = await widget.api.clock(pin: pin, action: action);
        if (!mounted) return;
        _showClockResult(result);
        return;
      }

      bool? breaksComplete;
      if (action == 'clock_out') {
        breaksComplete = await _confirmBreakTracking();
        if (breaksComplete == null) {
          if (mounted) {
            setState(() => _message = 'Clock-out cancelled.');
          }
          return;
        }
      }

      final everyLocationRequiresVerification = clockContext.locations.every(
        (location) => location.locationVerificationRequired,
      );
      ClockResult result;
      if (everyLocationRequiresVerification) {
        if (mounted) setState(() => _message = 'Checking your location…');
        final deviceLocation = await widget.locationService.currentLocation();
        if (!mounted) return;
        setState(() => _message = 'Recording your attendance…');
        result = await widget.api.clock(
          pin: pin,
          action: action,
          breaksComplete: breaksComplete,
          location: deviceLocation,
        );
      } else {
        ClockLocationOption? openShiftLocation;
        for (final location in clockContext.locations) {
          if (location.id == clockContext.openShiftLocationId) {
            openShiftLocation = location;
            break;
          }
        }
        final location =
            openShiftLocation ??
            (clockContext.locations.length == 1
                ? clockContext.locations.single
                : await _selectClockLocation(clockContext.locations));
        if (location == null) {
          if (mounted) {
            setState(() => _message = 'Choose a work location to continue.');
          }
          return;
        }
        DeviceLocation? deviceLocation;
        if (location.locationVerificationRequired) {
          if (mounted) setState(() => _message = 'Checking your location…');
          deviceLocation = await widget.locationService.currentLocation();
        }
        if (!mounted) return;
        setState(() => _message = 'Recording your attendance…');
        result = await widget.api.clock(
          pin: pin,
          action: action,
          breaksComplete: breaksComplete,
          location: deviceLocation,
          locationId: location.id,
        );
      }
      if (!mounted) return;
      _showClockResult(result);
    } on LocationException catch (error) {
      if (mounted) {
        setState(() {
          _isSuccess = false;
          _message = error.message;
        });
      }
    } on ClockApiException catch (error) {
      if (mounted) {
        setState(() {
          _isSuccess = false;
          _message = error.message;
        });
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _showClockResult(ClockResult result) {
    final messageKey = switch (result.action) {
      'clocked_in' => 'Clock-in recorded',
      'clocked_out' => 'Clock-out recorded',
      'break_started' => 'Break started',
      'break_ended' => 'Break ended',
      _ => 'Attendance recorded',
    };
    final locale = Localizations.localeOf(context);
    final message = translateUiText(messageKey, locale);
    final employeeAndLocation = switch (locale.languageCode) {
      'es' =>
        'para ${result.employeeName}'
            '${result.locationName == null ? '' : ' en ${result.locationName}'}',
      'fr' =>
        'pour ${result.employeeName}'
            '${result.locationName == null ? '' : ' à ${result.locationName}'}',
      _ =>
        'for ${result.employeeName}'
            '${result.locationName == null ? '' : ' at ${result.locationName}'}',
    };
    setState(() {
      _isSuccess = true;
      _message = '$message $employeeAndLocation.';
    });
  }

  Future<String?> _selectAttendanceAction() {
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          translateUiText(
            'What would you like to do?',
            Localizations.localeOf(context),
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.pause_circle_outline),
              title: Text(
                translateUiText('Start break', Localizations.localeOf(context)),
              ),
              onTap: () => Navigator.pop(context, 'break_start'),
            ),
            ListTile(
              leading: const Icon(Icons.logout),
              title: Text(
                translateUiText('Clock out', Localizations.localeOf(context)),
              ),
              onTap: () => Navigator.pop(context, 'clock_out'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              translateUiText('Cancel', Localizations.localeOf(context)),
            ),
          ),
        ],
      ),
    );
  }

  Future<bool?> _confirmBreakTracking() {
    final locale = Localizations.localeOf(context);
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(translateUiText('Confirm your break record', locale)),
        content: Text(
          translateUiText(
            'Did you record all breaks taken during this shift?',
            locale,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(translateUiText('Cancel', locale)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(translateUiText('Needs manager review', locale)),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(translateUiText('All breaks recorded', locale)),
          ),
        ],
      ),
    );
  }

  Future<bool?> _confirmEndBreak() {
    final locale = Localizations.localeOf(context);
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(translateUiText('Break in progress', locale)),
        content: Text(translateUiText('End this break now?', locale)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(translateUiText('Keep break open', locale)),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(translateUiText('End break', locale)),
          ),
        ],
      ),
    );
  }

  Future<ClockLocationOption?> _selectClockLocation(
    List<ClockLocationOption> locations,
  ) {
    return showDialog<ClockLocationOption>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          translateUiText(
            'Choose a work location',
            Localizations.localeOf(context),
          ),
        ),
        content: SizedBox(
          width: 360,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final location in locations)
                ListTile(
                  leading: const Icon(Icons.storefront_outlined),
                  title: Text(location.name),
                  subtitle: Text(
                    translateUiText(
                      location.locationVerificationRequired
                          ? 'GPS validation required'
                          : 'GPS validation not required',
                      Localizations.localeOf(context),
                    ),
                  ),
                  onTap: () => Navigator.pop(context, location),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              translateUiText('Cancel', Localizations.localeOf(context)),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final apiNotConfigured = widget.api.baseUrl.trim().isEmpty;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 760;
                  final content = wide
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(child: _buildWelcomePanel()),
                            const SizedBox(width: 20),
                            Expanded(
                              child: _buildKeypadPanel(apiNotConfigured),
                            ),
                          ],
                        )
                      : Column(
                          children: [
                            _buildCompactHeader(),
                            const SizedBox(height: 16),
                            Expanded(
                              child: _buildKeypadPanel(apiNotConfigured),
                            ),
                          ],
                        );
                  return content;
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWelcomePanel() {
    final dateText = MaterialLocalizations.of(context).formatFullDate(_now);
    return Container(
      padding: const EdgeInsets.all(36),
      decoration: BoxDecoration(
        color: const Color(0xFF123B34),
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const _Brand(),
              const Spacer(),
              LanguagePicker(
                locale: widget.locale,
                onChanged: widget.onLocaleChanged,
                compact: true,
              ),
            ],
          ),
          const Spacer(),
          const Icon(
            Icons.waving_hand_rounded,
            color: Color(0xFFB7E2D3),
            size: 36,
          ),
          const SizedBox(height: 18),
          LocalizedText(
            'Welcome to work.',
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          LocalizedText(
            'Enter your 6-digit employee code to clock in or out.',
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: const Color(0xFFD4E5DF),
              height: 1.5,
            ),
          ),
          const Spacer(),
          LocalizedText(
            MaterialLocalizations.of(context).formatTimeOfDay(
              TimeOfDay.fromDateTime(_now),
              alwaysUse24HourFormat: true,
            ),
            style: Theme.of(context).textTheme.displayMedium?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w600,
              fontFeatures: const [],
            ),
          ),
          const SizedBox(height: 4),
          LocalizedText(
            dateText,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: const Color(0xFFD4E5DF)),
          ),
        ],
      ),
    );
  }

  Widget _buildCompactHeader() {
    return Row(
      children: [
        const _Brand(compact: true),
        const Spacer(),
        LanguagePicker(
          locale: widget.locale,
          onChanged: widget.onLocaleChanged,
          compact: true,
        ),
        const SizedBox(width: 8),
        LocalizedText(
          MaterialLocalizations.of(context).formatTimeOfDay(
            TimeOfDay.fromDateTime(_now),
            alwaysUse24HourFormat: true,
          ),
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            color: const Color(0xFF123B34),
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _buildKeypadPanel(bool apiNotConfigured) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: const Color(0xFFE5ECE8)),
      ),
      child: Column(
        children: [
          if (apiNotConfigured) ...[
            const _ConfigurationNotice(),
            const SizedBox(height: 14),
          ],
          LocalizedText(
            'Employee code',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: const Color(0xFF193A33),
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          LocalizedText(
            'Your code stays private on this screen.',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: const Color(0xFF697B74)),
          ),
          const SizedBox(height: 18),
          _PinDisplay(pin: _pin, length: _pinLength),
          const SizedBox(height: 12),
          if (_message != null)
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              constraints: const BoxConstraints(minHeight: 40),
              alignment: Alignment.center,
              child: LocalizedText(
                _message!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _isSuccess
                      ? const Color(0xFF176B58)
                      : const Color(0xFF9A4D12),
                  fontWeight: FontWeight.w600,
                ),
              ),
            )
          else
            const SizedBox(height: 40),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 300),
                child: _buildNumberPad(),
              ),
            ),
          ),
          SizedBox(
            width: double.infinity,
            height: 56,
            child: FilledButton.icon(
              onPressed: _canSubmit ? _submit : null,
              icon: _isSubmitting
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check_circle_outline),
              label: LocalizedText(_isSubmitting ? 'Please wait' : 'Confirm'),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF176B58),
                foregroundColor: Colors.white,
                disabledBackgroundColor: const Color(0xFFE5ECE8),
                disabledForegroundColor: const Color(0xFF8A9892),
                textStyle: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNumberPad() {
    final keys = <Widget>[
      for (var digit = 1; digit <= 9; digit++)
        _NumberKey(
          label: '$digit',
          onPressed: () => _appendDigit('$digit'),
          enabled: !_isSubmitting && _pin.length < _pinLength,
        ),
      const SizedBox.shrink(),
      _NumberKey(
        label: '0',
        onPressed: () => _appendDigit('0'),
        enabled: !_isSubmitting && _pin.length < _pinLength,
      ),
      _NumberKey(
        icon: Icons.backspace_outlined,
        onPressed: _deleteDigit,
        enabled: !_isSubmitting && _pin.isNotEmpty,
      ),
    ];

    return GridView.count(
      crossAxisCount: 3,
      mainAxisSpacing: 8,
      crossAxisSpacing: 12,
      childAspectRatio: 1.5,
      physics: const NeverScrollableScrollPhysics(),
      children: keys,
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand({this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final color = compact ? const Color(0xFF123B34) : Colors.white;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: compact ? 38 : 44,
          height: compact ? 38 : 44,
          decoration: BoxDecoration(
            color: const Color(0xFFB7E2D3),
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(Icons.schedule_rounded, color: Color(0xFF123B34)),
        ),
        const SizedBox(width: 12),
        LocalizedText(
          'PUNCH',
          style: TextStyle(
            color: color,
            fontSize: compact ? 17 : 19,
            fontWeight: FontWeight.w800,
            letterSpacing: 2,
          ),
        ),
      ],
    );
  }
}

class _PinDisplay extends StatelessWidget {
  const _PinDisplay({required this.pin, required this.length});

  final String pin;
  final int length;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var index = 0; index < length; index++) ...[
          if (index > 0) const SizedBox(width: 12),
          AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: 16,
            height: 16,
            decoration: BoxDecoration(
              color: index < pin.length
                  ? const Color(0xFF176B58)
                  : const Color(0xFFE2E9E5),
              shape: BoxShape.circle,
            ),
          ),
        ],
      ],
    );
  }
}

class _NumberKey extends StatelessWidget {
  const _NumberKey({
    this.label,
    this.icon,
    required this.onPressed,
    required this.enabled,
  });

  final String? label;
  final IconData? icon;
  final VoidCallback onPressed;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFF3F7F5),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: enabled ? onPressed : null,
        borderRadius: BorderRadius.circular(14),
        child: Center(
          child: icon != null
              ? Icon(
                  icon,
                  color: enabled
                      ? const Color(0xFF365B50)
                      : const Color(0xFFA8B5AF),
                  size: 23,
                )
              : LocalizedText(
                  label!,
                  style: TextStyle(
                    color: enabled
                        ? const Color(0xFF1E3831)
                        : const Color(0xFFA8B5AF),
                    fontSize: 24,
                    fontWeight: FontWeight.w600,
                  ),
                ),
        ),
      ),
    );
  }
}

class _ConfigurationNotice extends StatelessWidget {
  const _ConfigurationNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4E5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const LocalizedText(
        'API address not configured. See the setup guide before recording shifts.',
        textAlign: TextAlign.center,
        style: TextStyle(color: Color(0xFF794313), fontSize: 12),
      ),
    );
  }
}
