import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/errors.dart';
import '../../core/net_settings.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../src/rust/api/app.dart' as rapi;
import '../../src/rust/api/models.dart';
import '../../webview/web_auth.dart';
import '../../widgets/common.dart';
import '../../widgets/me_style.dart';

class NetworkSettingsPage extends StatefulWidget {
  const NetworkSettingsPage({super.key});

  @override
  State<NetworkSettingsPage> createState() => _NetworkSettingsPageState();
}

class _NetworkSettingsPageState extends State<NetworkSettingsPage> {
  late NetSettings _s = rapi.netSettings();
  late final _mirror = TextEditingController(text: _s.customMirror);
  late final _hosts = TextEditingController(text: _s.customHosts);
  late final _dohUrl = TextEditingController(text: _s.dohCustomUrl);
  late final _dohBoot = TextEditingController(text: _s.dohBootstrapIps);
  late final _proxyHost = TextEditingController(text: _s.proxyHost);
  late final _proxyPort = TextEditingController(text: _s.proxyPort == 0 ? '' : '${_s.proxyPort}');
  IdentityInfo? _identity;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _loadIdentity();
  }

  @override
  void dispose() {
    for (final c in [_mirror, _hosts, _dohUrl, _dohBoot, _proxyHost, _proxyPort]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadIdentity() async {
    final i = await rapi.identityInfo();
    if (mounted) setState(() => _identity = i);
  }

  void _update(NetSettings s) => setState(() {
        _s = s;
        _dirty = true;
      });

  Future<void> _save() async {
    final l = AppLocalizations.of(context);
    try {
      if (_hosts.text.trim().isNotEmpty) await rapi.validateIps(raw: _hosts.text);
      if (_dohBoot.text.trim().isNotEmpty) await rapi.validateIps(raw: _dohBoot.text);
      final s = _s.copyWith(
        customMirror: _mirror.text.trim(),
        customHosts: _hosts.text.trim(),
        dohCustomUrl: _dohUrl.text.trim(),
        dohBootstrapIps: _dohBoot.text.trim(),
        proxyHost: _proxyHost.text.trim(),
        proxyPort: int.tryParse(_proxyPort.text.trim()) ?? 0,
      );
      await rapi.setNetSettings(s: s);
      setState(() {
        _s = s;
        _dirty = false;
      });
      await _loadIdentity();
      if (mounted) toast(context, l.saved);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _diagnose() async {
    final host = Uri.parse(rapi.baseUrl()).host;
    try {
      final ips = await rapi.dnsLookup(host: host);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(host),
          content: SelectableText(ips.isEmpty ? '-' : ips.join('\n')),
          actions: [TextButton(onPressed: () => Navigator.pop(c), child: Text(AppLocalizations.of(context).ok))],
        ),
      );
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _manualImport() async {
    final l = AppLocalizations.of(context);
    final cf = TextEditingController();
    final ua = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l.manualCfImport),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l.manualCfImportHint, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 8),
            TextField(controller: cf, decoration: const InputDecoration(labelText: 'cf_clearance')),
            TextField(controller: ua, maxLines: 3, decoration: const InputDecoration(labelText: 'User-Agent')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.cancel)),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(l.ok)),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await rapi.cfManualImport(cfClearance: cf.text, userAgent: ua.text);
      await _loadIdentity();
      if (mounted) toast(context, l.saved);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  String _proxyName(AppLocalizations l, String mode) => switch (mode) {
        'none' => l.proxyNone,
        'http' => 'HTTP',
        'socks5' => 'SOCKS5',
        _ => l.proxySystem,
      };

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final accent = Theme.of(context).colorScheme.primary;
    final id = _identity;
    final currentHost = Uri.tryParse(_s.domain)?.host ?? '';
    final dohPreset = dohPresets.contains(_s.dohPreset) ? _s.dohPreset : 'alidns';
    final proxyMode = proxyModes.contains(_s.proxyMode) ? _s.proxyMode : 'system';
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await confirm(context, l.discardChanges)) {
          setState(() => _dirty = false);
          if (context.mounted) Navigator.pop(context);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(l.networkSettings),
          actions: [
            TextButton(onPressed: _dirty ? _save : null, child: Text(l.save)),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            MeGroupLabel(l.domain),
            MeCardGroup(
              children: [
                for (final h in hanimeHosts)
                  MeRow(
                    icon: Icons.public,
                    color: accent,
                    label: h,
                    chevron: false,
                    trailing: h == currentHost ? Icon(Icons.check, size: 18, color: accent) : null,
                    onTap: () => _update(_s.copyWith(domain: 'https://$h/')),
                  ),
                MeSwitchRow(
                  icon: Icons.link,
                  color: accent,
                  label: l.customMirror,
                  value: _s.useCustomMirror,
                  onChanged: (v) => _update(_s.copyWith(useCustomMirror: v)),
                ),
                if (_s.useCustomMirror)
                  MeField(
                    controller: _mirror,
                    label: l.customMirror,
                    hint: 'https://example.com/',
                    onChanged: (_) => setState(() => _dirty = true),
                  ),
              ],
            ),
            MeGroupLabel(l.dns),
            MeCardGroup(
              children: [
                MeSwitchRow(
                  icon: Icons.dns_outlined,
                  color: accent,
                  label: l.builtInHosts,
                  subtitle: l.builtInHostsHint,
                  value: _s.useBuiltInHosts,
                  onChanged: (v) => _update(_s.copyWith(useBuiltInHosts: v)),
                ),
                if (_s.useBuiltInHosts)
                  MeField(
                    controller: _hosts,
                    label: l.customIps,
                    hint: '104.21.x.x, 172.67.x.x',
                    maxLines: 2,
                    onChanged: (_) => setState(() => _dirty = true),
                  ),
                MeSwitchRow(
                  icon: Icons.https_outlined,
                  color: accent,
                  label: 'DNS over HTTPS',
                  value: _s.useDoh,
                  onChanged: (v) => _update(_s.copyWith(useDoh: v)),
                ),
                if (_s.useDoh) ...[
                  MeRow(
                    icon: Icons.cloud_outlined,
                    color: accent,
                    label: l.dohServer,
                    value: dohPreset,
                    onTap: () async {
                      final v = await showMeChoiceSheet<String>(
                        context,
                        title: l.dohServer,
                        items: [for (final p in dohPresets) (p, p)],
                        selected: dohPreset,
                      );
                      if (v != null) _update(_s.copyWith(dohPreset: v));
                    },
                  ),
                  if (_s.dohPreset == 'custom') ...[
                    MeField(
                      controller: _dohUrl,
                      label: 'DoH URL',
                      hint: 'https://dns.example/dns-query',
                      onChanged: (_) => setState(() => _dirty = true),
                    ),
                    MeField(
                      controller: _dohBoot,
                      label: l.bootstrapIps,
                      hint: '1.1.1.1, 8.8.8.8',
                      onChanged: (_) => setState(() => _dirty = true),
                    ),
                  ],
                  MeRow(
                    icon: Icons.timer_outlined,
                    color: accent,
                    label: l.timeout,
                    value: '${_s.dohTimeoutSecs.clamp(2, 15)}s',
                    onTap: () async {
                      final v = await showMeChoiceSheet<int>(
                        context,
                        title: l.timeout,
                        items: [for (final t in [2, 3, 5, 8, 10, 15]) (t, '${t}s')],
                        selected: _s.dohTimeoutSecs.clamp(2, 15),
                      );
                      if (v != null) _update(_s.copyWith(dohTimeoutSecs: v));
                    },
                  ),
                ],
                MeRow(
                  icon: Icons.travel_explore,
                  color: accent,
                  label: l.dnsDiagnose,
                  onTap: _diagnose,
                ),
              ],
            ),
            MeGroupLabel(l.proxy),
            MeCardGroup(
              children: [
                MeRow(
                  icon: Icons.vpn_lock_outlined,
                  color: accent,
                  label: l.proxyMode,
                  value: _proxyName(l, proxyMode),
                  onTap: () async {
                    final v = await showMeChoiceSheet<String>(
                      context,
                      title: l.proxyMode,
                      items: [
                        ('system', l.proxySystem),
                        ('none', l.proxyNone),
                        ('http', 'HTTP'),
                        ('socks5', 'SOCKS5'),
                      ],
                      selected: proxyMode,
                    );
                    if (v != null) _update(_s.copyWith(proxyMode: v));
                  },
                ),
                if (_s.proxyMode == 'http' || _s.proxyMode == 'socks5') ...[
                  MeField(
                    controller: _proxyHost,
                    label: l.proxyHost,
                    hint: '127.0.0.1',
                    onChanged: (_) => setState(() => _dirty = true),
                  ),
                  MeField(
                    controller: _proxyPort,
                    label: l.proxyPort,
                    hint: '7890',
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setState(() => _dirty = true),
                  ),
                ],
              ],
            ),
            MeGroupLabel(l.identity),
            MeCardGroup(
              children: [
                if (id != null) ...[
                  MeRow(
                    icon: Icons.smartphone_outlined,
                    color: accent,
                    label: l.deviceProfile,
                    subtitle: '${id.profile.model} · Android ${id.profile.androidVersion} · Chrome ${id.profile.chromeMajor}',
                    chevron: false,
                  ),
                  MeRow(
                    icon: Icons.badge_outlined,
                    color: accent,
                    label: l.currentUserAgent,
                    subtitle: id.effectiveUserAgent,
                    chevron: false,
                    trailing: Chip(
                      visualDensity: VisualDensity.compact,
                      label: Text(id.followingWebview ? l.followingWebview : l.androidDisguise),
                    ),
                    onTap: () => Clipboard.setData(ClipboardData(text: id.effectiveUserAgent)),
                  ),
                  MeRow(
                    icon: Icons.cookie_outlined,
                    color: accent,
                    label: 'cf_clearance',
                    chevron: false,
                    trailing: Icon(
                      id.hasCfClearance ? Icons.check_circle : Icons.remove_circle_outline,
                      color: id.hasCfClearance ? Colors.green : null,
                    ),
                  ),
                ],
                MeRow(
                  icon: Icons.shield_outlined,
                  color: accent,
                  label: l.verifyNow,
                  subtitle: l.verifyNowHint,
                  onTap: WebAuth.available
                      ? () async {
                          final ok = await WebAuth.verifyManually(context);
                          await _loadIdentity();
                          if (context.mounted) toast(context, ok ? l.verifySuccess : l.verifyCancelled);
                        }
                      : null,
                ),
                MeRow(
                  icon: Icons.input,
                  color: accent,
                  label: l.manualCfImport,
                  onTap: _manualImport,
                ),
                MeRow(
                  icon: Icons.cleaning_services_outlined,
                  color: accent,
                  label: l.clearCf,
                  onTap: () async {
                    await rapi.cfClear();
                    await _loadIdentity();
                  },
                ),
                MeRow(
                  icon: Icons.casino_outlined,
                  color: accent,
                  label: l.regenerateIdentity,
                  subtitle: l.regenerateIdentityHint,
                  onTap: () async {
                    if (!await confirm(context, l.regenerateIdentity, content: l.regenerateIdentityHint)) return;
                    final i = await rapi.identityRegenerate();
                    if (mounted) setState(() => _identity = i);
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
