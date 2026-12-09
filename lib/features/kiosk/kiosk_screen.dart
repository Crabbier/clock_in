import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/attendance_api.dart';
import '../../location/device_location_service.dart';
import '../../location/kiosk_camera_service.dart';
import '../../l10n/language_picker.dart';
import '../../l10n/ui_text.dart';
import '../../theme/app_palette.dart';
import '../../widgets/app_logo.dart';

class KioskScreen extends StatefulWidget {
  const KioskScreen({
    required this.api,
    required this.locationService,
    required this.locale,
    required this.onLocaleChanged,
    this.cameraServiceFactory,
    super.key,
  });

  final AttendanceApi api;
  final DeviceLocationService locationService;
  final Locale locale;
  final ValueChanged<Locale> onLocaleChanged;
  final KioskCameraService Function()? cameraServiceFactory;

  @override
  State<KioskScreen> createState() => _KioskScreenState();
}

class _KioskScreenState extends State<KioskScreen> with WidgetsBindingObserver {
  static const _pinLength = 6;

  String _pin = '';
  String? _message;
  bool _isSuccess = false;
  bool _showClockInSuccess = false;
  bool _isSubmitting = false;
  bool _photoConsentVisible = false;
  KioskCameraService? _activeCamera;
  DateTime _now = DateTime.now();
  Timer? _clockTimer;
  Timer? _clockInFeedbackTimer;

  bool get _canSubmit =>
      _pin.length == _pinLength &&
      !_isSubmitting &&
      widget.api.baseUrl.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _clockTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) {
        setState(() => _now = DateTime.now());
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clockTimer?.cancel();
    _clockInFeedbackTimer?.cancel();
    final activeCamera = _activeCamera;
    if (activeCamera != null) unawaited(activeCamera.dispose());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed || _activeCamera == null) return;
    final camera = _activeCamera;
    setState(() {
      _activeCamera = null;
      _message =
          'Clock-in cancelled because the kiosk left the screen. No shift was started.';
    });
    if (_photoConsentVisible) {
      unawaited(
        Navigator.of(
          context,
          rootNavigator: true,
        ).maybePop(false).then<void>((_) {}),
      );
    }
    if (camera != null) unawaited(camera.dispose());
  }

  void _appendDigit(String digit) {
    if (_isSubmitting || _pin.length == _pinLength) return;
    _clockInFeedbackTimer?.cancel();
    setState(() {
      _pin += digit;
      _message = null;
      _isSuccess = false;
      _showClockInSuccess = false;
    });
  }

  void _deleteDigit() {
    if (_isSubmitting || _pin.isEmpty) return;
    _clockInFeedbackTimer?.cancel();
    setState(() {
      _pin = _pin.substring(0, _pin.length - 1);
      _message = null;
      _isSuccess = false;
      _showClockInSuccess = false;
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
      final photoPolicyVaries =
          action == 'clock_in' &&
          clockContext.locations
                  .map((location) => location.clockInPhotoRequired)
                  .toSet()
                  .length >
              1;
      ClockResult result;
      if (everyLocationRequiresVerification && !photoPolicyVaries) {
        final photoRequired =
            action == 'clock_in' &&
            clockContext.locations.first.clockInPhotoRequired;
        final photoBytes = photoRequired ? await _captureClockInPhoto() : null;
        if (photoRequired && photoBytes == null) return;
        if (mounted) setState(() => _message = 'Checking your location…');
        final deviceLocation = await widget.locationService.currentLocation();
        if (!mounted) return;
        setState(() => _message = 'Recording your attendance…');
        result = await widget.api.clock(
          pin: pin,
          action: action,
          breaksComplete: breaksComplete,
          location: deviceLocation,
          photoBytes: photoBytes,
          photoConsent: photoBytes != null,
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
        final photoRequired =
            action == 'clock_in' && location.clockInPhotoRequired;
        final photoBytes = photoRequired ? await _captureClockInPhoto() : null;
        if (photoRequired && photoBytes == null) return;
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
          photoBytes: photoBytes,
          photoConsent: photoBytes != null,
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
    if (result.action == 'clocked_in') {
      _clockInFeedbackTimer?.cancel();
      final message = translateUiText('Clock-in recorded for', widget.locale);
      setState(() {
        _isSuccess = true;
        _showClockInSuccess = true;
        _message = '$message ${result.employeeName}';
      });
      _clockInFeedbackTimer = Timer(const Duration(milliseconds: 2600), () {
        if (!mounted) return;
        setState(() {
          _isSuccess = false;
          _showClockInSuccess = false;
          _message = null;
        });
      });
      return;
    }

    final messageKey = switch (result.action) {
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

  Future<Uint8List?> _captureClockInPhoto() async {
    final camera =
        widget.cameraServiceFactory?.call() ?? DeviceKioskCameraService();
    Uint8List? photoBytes;
    String? failureMessage;
    var cancelled = false;
    if (mounted) {
      setState(() => _message = 'Starting the camera…');
    }

    try {
      await camera.initialize();
      if (!mounted) return null;
      setState(() {
        _activeCamera = camera;
        _message = null;
      });

      _photoConsentVisible = true;
      final accepted = await _confirmClockInPhoto();
      _photoConsentVisible = false;
      if (accepted != true) {
        cancelled = true;
      } else {
        if (mounted) {
          setState(() => _message = 'Taking your clock-in photo…');
        }
        photoBytes = await camera.captureJpeg();
        if (photoBytes.isEmpty) {
          photoBytes = null;
          failureMessage =
              'The camera returned an empty photo. No shift was started.';
        }
      }
    } on CameraException catch (error) {
      failureMessage = error.code.contains('Denied')
          ? 'Camera permission is required for clock-in. No shift was started.'
          : 'The camera could not be opened. No shift was started.';
    } on PlatformException {
      failureMessage = 'The camera could not be opened. No shift was started.';
    } on StateError catch (error) {
      failureMessage = error.message.toString();
    } finally {
      try {
        await camera.dispose();
      } on CameraException {
        failureMessage =
            'The camera could not be closed safely. No shift was started.';
        photoBytes = null;
      } on PlatformException {
        failureMessage =
            'The camera could not be closed safely. No shift was started.';
        photoBytes = null;
      }
      if (mounted) {
        setState(() {
          _activeCamera = null;
          _message =
              failureMessage ??
              (cancelled
                  ? 'Clock-in cancelled. No photo was saved and no shift was started.'
                  : null);
          _isSuccess = false;
        });
      }
    }
    return failureMessage == null ? photoBytes : null;
  }

  Future<bool?> _confirmClockInPhoto() {
    final locale = Localizations.localeOf(context);
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Text(translateUiText('Clock-in photo required', locale)),
        content: Text(
          translateUiText(
            'The live camera preview is not saved. If you accept, one photo will be attached to this shift, kept for 30 days, and visible to organization administrators and assigned location managers. No audio is recorded.',
            locale,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(translateUiText('Cancel clock-in', locale)),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(translateUiText('Accept and take photo', locale)),
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoCameraPreview({required double height}) {
    final camera = _activeCamera;
    if (camera == null) return const SizedBox.shrink();
    return SizedBox(
      width: double.infinity,
      height: height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          fit: StackFit.expand,
          children: [
            camera.buildPreview(),
            Align(
              alignment: Alignment.bottomLeft,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                color: AppPalette.navy.withValues(alpha: 0.82),
                child: const LocalizedText(
                  'Live camera preview · no photo saved yet',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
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
                            if (_activeCamera != null) ...[
                              _buildPhotoCameraPreview(height: 180),
                              const SizedBox(height: 12),
                            ],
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
        color: AppPalette.navy,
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
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 320),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.92, end: 1).animate(animation),
                child: child,
              ),
            ),
            child: _activeCamera != null
                ? _buildPhotoCameraPreview(height: 340)
                : _showClockInSuccess
                ? _buildClockInSuccessMark()
                : _buildWelcomeInstructions(),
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
            ).textTheme.bodyMedium?.copyWith(color: AppPalette.onNavyMuted),
          ),
        ],
      ),
    );
  }

  Widget _buildWelcomeInstructions() {
    return Column(
      key: const ValueKey<String>('kiosk-welcome'),
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.waving_hand_rounded, color: AppPalette.teal, size: 36),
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
            color: AppPalette.onNavyMuted,
            height: 1.5,
          ),
        ),
      ],
    );
  }

  Widget _buildClockInSuccessMark() {
    return TweenAnimationBuilder<double>(
      key: const ValueKey<String>('clock-in-success'),
      tween: Tween(begin: 0.65, end: 1),
      duration: const Duration(milliseconds: 480),
      curve: Curves.elasticOut,
      builder: (context, scale, child) =>
          Transform.scale(scale: scale, child: child),
      child: Container(
        width: 96,
        height: 96,
        decoration: const BoxDecoration(
          color: AppPalette.teal,
          shape: BoxShape.circle,
        ),
        child: const Icon(
          Icons.check_rounded,
          color: AppPalette.tealInk,
          size: 58,
        ),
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
            color: AppPalette.navy,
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
        border: Border.all(color: AppPalette.border),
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
              color: AppPalette.text,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          LocalizedText(
            'Your code stays private on this screen.',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: AppPalette.textMuted),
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
                  color: _isSuccess ? AppPalette.tealDeep : AppPalette.warning,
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
                backgroundColor: AppPalette.tealDeep,
                foregroundColor: Colors.white,
                disabledBackgroundColor: AppPalette.border,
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
    return AppLogo(
      variant: compact ? AppLogoVariant.markNavy : AppLogoVariant.lockupWhite,
      height: compact ? 40 : 46,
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
                  ? AppPalette.tealDeep
                  : AppPalette.border,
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
      color: AppPalette.canvas,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: enabled ? onPressed : null,
        borderRadius: BorderRadius.circular(14),
        child: Center(
          child: icon != null
              ? Icon(
                  icon,
                  color: enabled
                      ? AppPalette.tealDeep
                      : const Color(0xFFA8B5AF),
                  size: 23,
                )
              : LocalizedText(
                  label!,
                  style: TextStyle(
                    color: enabled ? AppPalette.text : const Color(0xFFA8B5AF),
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
        style: TextStyle(color: AppPalette.warning, fontSize: 12),
      ),
    );
  }
}
