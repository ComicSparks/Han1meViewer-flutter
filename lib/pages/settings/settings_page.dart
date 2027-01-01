import 'package:flutter/material.dart';
import 'package:signals_flutter/signals_flutter.dart';
import '../../core/errors.dart';
import '../../core/native.dart';
import '../../core/nav.dart';
import '../../core/net_settings.dart';
import '../../core/prefs.dart';
import '../../core/pro.dart';
import '../../core/sub_updates.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../src/rust/api/app.dart' as rapi;
import '../../src/rust/api/models.dart';
import '../../webview/web_auth.dart';
import '../../widgets/common.dart';
import '../../widgets/me_style.dart';
import '../lock/lock_screen.dart';
import '../mine/keyframes_page.dart';
import '../pro/pro_page.dart';
import 'network_settings_page.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  CacheStats? _cache;
  late NetSettings _net = rapi.netSettings();

  @override
  void initState() {
    super.initState();
    _loadCache();
  }

  Future<void> _loadCache() async {
    final c = await rapi.cacheStats();
    if (mounted) setState(() => _cache = c);
  }

  Future<void> _saveNet(NetSettings s) async {
    try {
      await rapi.setNetSettings(s: s);
      setState(() => _net = s);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<T?> _choose<T>(String title, List<(T, String)> options, T current) =>
      showMeChoiceSheet<T>(context, title: title, items: options, selected: current);

  Future<void> _toggleLock(bool v) async {
    if (v) {
      final hash = await push<String>(context, const PinSetupPage());
      if (hash == null) return;
      Prefs.pinHash.value = hash;
      Prefs.lockEnabled.value = true;
    } else {
      final l = AppLocalizations.of(context);
      final ok = await authenticateBiometric(l.unlockReason) || await _verifyPin();
      if (!ok) return;
      Prefs.lockEnabled.value = false;
      Prefs.pinHash.value = '';
    }
  }

  Future<bool> _verifyPin() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => Dialog(
        child: SizedBox(
          width: 360,
          height: 520,
          child: LockScreen(onUnlocked: () => Navigator.pop(c, true)),
        ),
      ),
    );
    return ok == true;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final accent = Theme.of(context).colorScheme.primary;
    final c = _cache;
    return Scaffold(
      appBar: AppBar(title: Text(l.settings)),
      body: SignalBuilder(
        builder: (context) => ListView(
          padding: EdgeInsets.only(bottom: 32 + MediaQuery.paddingOf(context).bottom),
          children: [
            MeGroupLabel(l.theme),
            MeSegmented<String>(
              value: Prefs.theme.signal.value,
              onChanged: (v) => Prefs.theme.value = v,
              items: [
                ('system', l.followSystem, Icons.phone_iphone),
                ('light', l.themeLight, Icons.light_mode_outlined),
                ('dark', l.themeDark, Icons.dark_mode_outlined),
              ],
            ),
            MeGroupLabel(l.general),
            MeCardGroup(
              children: [
                MeRow(
                  icon: Icons.language,
                  color: accent,
                  label: l.language,
                  value: _langName(l, Prefs.locale.signal.value),
                  onTap: () async {
                    final v = await _choose(
                      l.language,
                      [for (final k in ['system', 'zh', 'zh_TW', 'en', 'ja']) (k, _langName(l, k))],
                      Prefs.locale.value,
                    );
                    if (v != null) Prefs.locale.value = v;
                  },
                ),
                MeRow(
                  icon: Icons.home_outlined,
                  color: accent,
                  label: l.homeContent,
                  value: _homeContentName(l, Prefs.homeContent.signal.value),
                  onTap: () async {
                    final current = Prefs.homeContent.value;
                    final v = await _choose(l.homeContent, [
                      ('home', l.homeContentHome),
                      ('watching', l.homeContentWatching),
                      ('latest', l.homeContentLatest),
                      ('banner_watching', l.homeContentBannerWatching),
                      ('banner_latest', l.homeContentBannerLatest),
                    ], current);
                    if (v == null || v == current || !context.mounted) return;
                    Prefs.homeContent.value = v;
                    toast(context, l.homeContentNextLaunch);
                  },
                ),
                MeRow(
                  icon: Icons.subtitles_outlined,
                  color: accent,
                  label: l.videoLanguage,
                  value: _net.videoLanguage == 'zht' ? l.traditionalChinese : l.simplifiedChinese,
                  onTap: () async {
                    final v = await _choose(
                      l.videoLanguage,
                      [('zhs', l.simplifiedChinese), ('zht', l.traditionalChinese)],
                      _net.videoLanguage,
                    );
                    if (v != null) _saveNet(_net.copyWith(videoLanguage: v));
                  },
                ),
                MeSwitchRow(
                  icon: Icons.comments_disabled_outlined,
                  color: accent,
                  label: l.hideComments,
                  value: Prefs.hideComments.signal.value,
                  onChanged: (v) => Prefs.hideComments.value = v,
                ),
                MeSwitchRow(
                  icon: Icons.alt_route,
                  color: accent,
                  label: l.hideMeHubNav,
                  value: Prefs.hideMeHubNav.signal.value,
                  onChanged: (v) => Prefs.hideMeHubNav.value = v,
                ),
                MeSwitchRow(
                  icon: Icons.content_paste_search,
                  color: accent,
                  label: l.clipboardDetect,
                  subtitle: l.clipboardDetectHint,
                  value: Prefs.clipboardDetect.signal.value,
                  onChanged: (v) => Prefs.clipboardDetect.value = v,
                ),
                MeRow(
                  icon: Icons.public,
                  color: accent,
                  label: l.networkSettings,
                  value: Uri.tryParse(rapi.baseUrl())?.host ?? rapi.baseUrl(),
                  onTap: () async {
                    await push(context, const NetworkSettingsPage());
                    setState(() => _net = rapi.netSettings());
                  },
                ),
              ],
            ),
            MeGroupLabel(l.player),
            MeCardGroup(
              children: [
                MeRow(
                  icon: Icons.high_quality_outlined,
                  color: accent,
                  label: l.defaultQuality,
                  value: Prefs.defaultQuality.signal.value,
                  onTap: () async {
                    final v = await _choose(
                      l.defaultQuality,
                      [for (final q in ['1080P', '720P', '480P', '360P']) (q, q)],
                      Prefs.defaultQuality.value,
                    );
                    if (v != null) Prefs.defaultQuality.value = v;
                  },
                ),
                MeSwitchRow(
                  icon: Icons.download_for_offline_outlined,
                  color: accent,
                  label: l.preferLocalVideo,
                  subtitle: l.preferLocalVideoHint,
                  value: Prefs.preferLocalVideo.signal.value,
                  onChanged: (v) => Prefs.preferLocalVideo.value = v,
                ),
                MeRow(
                  icon: Icons.memory_outlined,
                  color: accent,
                  label: l.playbackBuffer,
                  subtitle: l.playbackBufferHint,
                  value: '${Prefs.bufferMb.signal.value} MB',
                  onTap: () async {
                    final v = await _choose(
                      l.playbackBuffer,
                      [for (final n in Prefs.bufferChoices) (n, '$n MB')],
                      Prefs.bufferChoices.contains(Prefs.bufferMb.value) ? Prefs.bufferMb.value : 128,
                    );
                    if (v != null) Prefs.bufferMb.value = v;
                  },
                ),
                MeRow(
                  icon: Icons.fast_forward_outlined,
                  color: accent,
                  label: l.longPressSpeed,
                  value: '${Prefs.longPressSpeed.signal.value}x',
                  onTap: () async {
                    final v = await _choose(
                      l.longPressSpeed,
                      [for (final s in [1.5, 2.0, 2.5, 3.0]) (s, '${s}x')],
                      Prefs.longPressSpeed.value,
                    );
                    if (v != null) Prefs.longPressSpeed.value = v;
                  },
                ),
                MeSwitchRow(
                  icon: Icons.swipe_outlined,
                  color: accent,
                  label: l.gestures,
                  subtitle: l.gesturesHint,
                  value: Prefs.gestures.signal.value,
                  onChanged: (v) => Prefs.gestures.value = v,
                ),
                MeSwitchRow(
                  icon: Icons.history_toggle_off,
                  color: accent,
                  label: l.resumePlayback,
                  value: Prefs.resumePlayback.signal.value,
                  onChanged: (v) => Prefs.resumePlayback.value = v,
                ),
                MeSwitchRow(
                  icon: Icons.screen_rotation_outlined,
                  color: accent,
                  label: l.fullscreenLandscape,
                  value: Prefs.autoFullscreenLandscape.signal.value,
                  onChanged: (v) => Prefs.autoFullscreenLandscape.value = v,
                ),
                MeRow(
                  icon: Icons.bookmarks_outlined,
                  color: accent,
                  label: l.hKeyframes,
                  onTap: () => push(context, const KeyframesPage()),
                ),
              ],
            ),
            MeGroupLabel(l.downloads),
            MeCardGroup(
              children: [
                MeRow(
                  icon: Icons.call_split,
                  color: accent,
                  label: l.downloadConcurrency,
                  value: '${_net.downloadConcurrency}',
                  onTap: () async {
                    final v = await _choose(
                      l.downloadConcurrency,
                      [for (final n in [1, 2, 3, 4, 5]) (n, '$n')],
                      _net.downloadConcurrency,
                    );
                    if (v == null) return;
                    if (v > 1 && !Pro.isPro) {
                      if (!context.mounted) return;
                      toast(context, l.needPro);
                      push(context, const ProPage());
                      return;
                    }
                    _saveNet(_net.copyWith(downloadConcurrency: v));
                  },
                ),
                MeSwitchRow(
                  icon: Icons.fiber_new_outlined,
                  color: accent,
                  label: l.subscriptionUpdates,
                  subtitle: l.subscriptionUpdatesHint,
                  value: Prefs.subUpdates.signal.value,
                  onChanged: (v) {
                    Prefs.subUpdates.value = v;
                    if (!v) subscriptionNewCount.value = 0;
                  },
                ),
                MeRow(
                  icon: Icons.speed,
                  color: accent,
                  label: l.speedLimit,
                  value: _net.downloadSpeedLimitKb == 0
                      ? l.unlimited
                      : '${formatBytes(_net.downloadSpeedLimitKb * 1024)}/s',
                  onTap: () async {
                    final v = await _choose(
                      l.speedLimit,
                      [for (final k in [0, 512, 1024, 2048, 5120, 10240]) (k, k == 0 ? l.unlimited : '${formatBytes(k * 1024)}/s')],
                      _net.downloadSpeedLimitKb,
                    );
                    if (v != null) _saveNet(_net.copyWith(downloadSpeedLimitKb: v));
                  },
                ),
              ],
            ),
            MeGroupLabel(l.privacy),
            MeCardGroup(
              children: [
                MeSwitchRow(
                  icon: Icons.lock_outline,
                  color: accent,
                  label: l.appLock,
                  subtitle: l.appLockHint,
                  value: Prefs.lockEnabled.signal.value && Prefs.pinHash.signal.value.isNotEmpty,
                  onChanged: _toggleLock,
                ),
                if (Prefs.lockEnabled.signal.value) ...[
                  MeRow(
                    icon: Icons.pin_outlined,
                    color: accent,
                    label: l.changePin,
                    onTap: () async {
                      if (!await _verifyPin()) return;
                      if (!context.mounted) return;
                      final hash = await push<String>(context, const PinSetupPage());
                      if (hash != null) Prefs.pinHash.value = hash;
                    },
                  ),
                  if (biometricPlatform)
                    MeSwitchRow(
                      icon: Icons.fingerprint,
                      color: accent,
                      label: l.biometric,
                      value: Prefs.biometric.signal.value,
                      onChanged: (v) => Prefs.biometric.value = v,
                    ),
                  MeRow(
                    icon: Icons.timer_outlined,
                    color: accent,
                    label: l.lockDelay,
                    value: _delayName(l, Prefs.lockDelaySec.signal.value),
                    onTap: () async {
                      final v = await _choose(
                        l.lockDelay,
                        [for (final d in [0, 60, 300]) (d, _delayName(l, d))],
                        Prefs.lockDelaySec.value,
                      );
                      if (v != null) Prefs.lockDelaySec.value = v;
                    },
                  ),
                ],
                MeSwitchRow(
                  icon: Icons.blur_on,
                  color: accent,
                  label: l.blurInBackground,
                  subtitle: l.blurInBackgroundHint,
                  value: Prefs.blurInBackground.signal.value,
                  onChanged: (v) => Prefs.blurInBackground.value = v,
                ),
                if (Native.supportsIconSwitch)
                  MeRow(
                    icon: Icons.app_shortcut_outlined,
                    color: accent,
                    label: l.disguiseIcon,
                    value: _iconName(l, Prefs.disguiseIcon.signal.value),
                    onTap: () async {
                      final v = await _choose(
                        l.disguiseIcon,
                        [for (final k in ['default', 'calc', 'cornhub', 'xxt']) (k, _iconName(l, k))],
                        Prefs.disguiseIcon.value,
                      );
                      if (v == null || v == Prefs.disguiseIcon.value) return;
                      if (await Native.setLauncherIcon(v)) {
                        Prefs.disguiseIcon.value = v;
                        if (context.mounted) toast(context, l.disguiseIconHint);
                      }
                    },
                  ),
              ],
            ),
            MeGroupLabel(l.storage),
            MeCardGroup(
              children: [
                MeRow(
                  icon: Icons.image_outlined,
                  color: accent,
                  label: l.imageCache,
                  value: c == null ? '…' : '${formatBytes(c.imageBytes)} / ${_net.imageCacheLimitMb} MB',
                  onTap: () async {
                    final v = await _choose(
                      l.imageCacheLimit,
                      [for (final m in [128, 256, 512, 1024, 2048]) (m, '$m MB')],
                      _net.imageCacheLimitMb,
                    );
                    if (v != null) await _saveNet(_net.copyWith(imageCacheLimitMb: v));
                  },
                ),
                MeRow(
                  icon: Icons.description_outlined,
                  color: accent,
                  label: l.pageCache,
                  value: c == null ? '…' : formatBytes(c.pageBytes),
                  chevron: false,
                ),
                MeRow(
                  icon: Icons.web_outlined,
                  color: accent,
                  label: l.webviewData,
                  value: c == null ? '…' : formatBytes(c.webviewBytes),
                  chevron: false,
                ),
                MeRow(
                  icon: Icons.public_off_outlined,
                  color: accent,
                  label: l.clearBrowser,
                  subtitle: l.clearBrowserHint,
                  onTap: () async {
                    if (!await confirm(context, l.clearBrowser, content: l.clearBrowserHint)) return;
                    await WebAuth.clearData();
                    await _loadCache();
                    if (context.mounted) toast(context, l.cleared);
                  },
                ),
                MeRow(
                  icon: Icons.cleaning_services_outlined,
                  color: accent,
                  label: l.clearCache,
                  subtitle: l.clearCacheHint,
                  onTap: () async {
                    if (!await confirm(context, l.clearCache, content: l.clearCacheHint)) return;
                    await rapi.cacheClear();
                    await WebAuth.clearData();
                    PaintingBinding.instance.imageCache.clear();
                    await _loadCache();
                    if (context.mounted) toast(context, l.cleared);
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _langName(AppLocalizations l, String k) => switch (k) {
        'zh' => '简体中文',
        'zh_TW' => '繁體中文',
        'en' => 'English',
        'ja' => '日本語',
        _ => l.followSystem,
      };

  String _homeContentName(AppLocalizations l, String k) => switch (k) {
        'watching' => l.homeContentWatching,
        'latest' => l.homeContentLatest,
        'banner_watching' => l.homeContentBannerWatching,
        'banner_latest' => l.homeContentBannerLatest,
        _ => l.homeContentHome,
      };

  String _delayName(AppLocalizations l, int s) => switch (s) {
        0 => l.lockImmediately,
        60 => l.lockAfter1Min,
        _ => l.lockAfter5Min,
      };

  String _iconName(AppLocalizations l, String k) => switch (k) {
        'calc' => l.iconCalc,
        'cornhub' => 'Cornhub',
        'xxt' => l.iconXxt,
        _ => l.iconDefault,
      };
}
