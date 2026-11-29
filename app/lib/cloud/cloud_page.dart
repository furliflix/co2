import 'package:co2/ui_kit.dart';
import 'package:co2/i18n/i18n.dart';

import '../design/co2_colors.dart';
import '../design/co2_metrics.dart';
import '../design/co2_type.dart';
import '../paint/ui/press_scale.dart';
import '../paint/ui/pill_switch.dart';
import 'cloud_backup.dart';
import 'cloud_prefs.dart';
import 'cloud_provider.dart';

class CloudPage extends StatefulWidget {
  const CloudPage({super.key});

  @override
  State<CloudPage> createState() => _CloudPageState();
}

class _CloudPageState extends State<CloudPage> {
  late final TextEditingController _server;
  late final TextEditingController _username;
  late final TextEditingController _password;
  late final TextEditingController _folder;
  late CloudConfig _config;
  bool _selfSigned = false;
  bool _busy = false;
  String _status = '';

  @override
  void initState() {
    super.initState();
    _config = CloudPrefs.config.value;
    _server = TextEditingController(text: _config.serverUrl);
    _username = TextEditingController(text: _config.username);
    _password = TextEditingController(text: CloudSession.password);
    _folder = TextEditingController(text: _config.folder);
    _selfSigned = _config.allowSelfSigned;
  }

  @override
  void dispose() {
    _server.dispose();
    _username.dispose();
    _password.dispose();
    _folder.dispose();
    super.dispose();
  }

  CloudConfig _commit() {
    final next = _config.copyWith(
      serverUrl: _server.text.trim(),
      username: _username.text.trim(),
      folder: _folder.text.trim().isEmpty ? 'co2' : _folder.text.trim(),
      allowSelfSigned: _selfSigned,
    );
    _config = next;
    CloudSession.password = _password.text;
    CloudPrefs.save(next);
    return next;
  }

  Future<void> _test() async {
    final config = _commit();
    if (!_validate(config)) return;
    setState(() {
      _busy = true;
      _status = t('正在连接…');
    });
    try {
      await CloudBackup.test(config, CloudSession.password);
      if (!mounted) return;
      setState(() => _status = t('连接成功'));
    } catch (error) {
      if (!mounted) return;
      setState(() => _status = t('连接失败：{error}', {'error': '$error'}));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _backup() async {
    final config = _commit();
    if (!_validate(config)) return;
    setState(() {
      _busy = true;
      _status = t('准备备份…');
    });
    try {
      final count = await CloudBackup.backup(
        config,
        CloudSession.password,
        onProgress: (done, total, message) {
          if (!mounted) return;
          setState(() => _status = '$message  $done/$total');
        },
      );
      if (!mounted) return;
      setState(() => _status = t('已备份 {n} 个作品', {'n': '$count'}));
    } catch (error) {
      if (!mounted) return;
      setState(() => _status = t('备份失败：{error}', {'error': '$error'}));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore() async {
    final config = _commit();
    if (!_validate(config)) return;
    setState(() {
      _busy = true;
      _status = t('正在读取云端目录…');
    });
    try {
      final files = await CloudBackup.remoteFiles(
        config,
        CloudSession.password,
      );
      if (!mounted) return;
      setState(() {
        _busy = false;
        _status = t('云端有 {n} 个作品', {'n': '${files.length}'});
      });
      if (files.isEmpty) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(t('从云端恢复？'), style: T.title),
          content: Text(
            t('会下载 {n} 个作品到本地，不会覆盖已有文件。', {
              'n': '${files.length}',
            }),
            style: T.body,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(t('取消'), style: T.label),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(t('恢复'), style: T.label.copyWith(color: C.accent)),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
      setState(() {
        _busy = true;
        _status = t('准备恢复…');
      });
      final count = await CloudBackup.restoreAll(
        config,
        CloudSession.password,
        onProgress: (done, total, message) {
          if (!mounted) return;
          setState(() => _status = '$message  $done/$total');
        },
      );
      if (!mounted) return;
      setState(() => _status = t('已恢复 {n} 个作品', {'n': '$count'}));
    } catch (error) {
      if (!mounted) return;
      setState(() => _status = t('恢复失败：{error}', {'error': '$error'}));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  bool _validate(CloudConfig config) {
    if (config.serverUrl.isEmpty) {
      setState(() => _status = t('请先填写服务器地址'));
      return false;
    }
    if (config.username.isEmpty) {
      setState(() => _status = t('请填写用户名'));
      return false;
    }
    if (CloudSession.password.isEmpty) {
      setState(() => _status = t('请填写密码或应用密码'));
      return false;
    }
    if (!CloudBackup.supported) {
      setState(() => _status = t('网页端暂不支持直接连接 WebDAV'));
      return false;
    }
    return true;
  }

  Future<void> _openGuide() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const CloudGuidePage(),
      ),
    );
  }

  Future<void> _openTutorial(CloudProvider provider) async {
    final chosen = await Navigator.of(context).push<CloudProvider>(
      MaterialPageRoute<CloudProvider>(
        builder: (_) => ProviderGuidePage(provider: provider),
      ),
    );
    if (chosen == null || !mounted) return;
    setState(() {
      _config = _config.copyWith(
        providerId: chosen.id,
        serverUrl: chosen.presetUrl.isNotEmpty
            ? chosen.presetUrl
            : _config.serverUrl,
      );
      if (chosen.presetUrl.isNotEmpty) _server.text = chosen.presetUrl;
    });
    _commit();
  }

  @override
  Widget build(BuildContext context) {
    final provider = cloudProviderById(_config.providerId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: C.chrome,
              border: Border.all(color: C.chromeHairline, width: 1),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        t('云备份'),
                        style: T.title.copyWith(color: C.onChrome),
                      ),
                    ),
                    PressScale(
                      onTap: _openGuide,
                      child: Text(
                        t('使用引导'),
                        style: T.button.copyWith(color: C.accent),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: M.sm),
                Text(
                  t('把作品备份到坚果云、NAS 或经 WebDAV 网关接入的网盘。'),
                  style: T.body.copyWith(color: C.chromeMuted),
                ),
                const SizedBox(height: M.md),
                Row(
                  children: [
                    Icon(Icons.lock_outline, size: 16, color: C.accent),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        t('密码只保存在本次运行内存里，不写入本地文件。'),
                        style: T.caption.copyWith(color: C.chromeMuted),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: M.lg),
          Text(t('支持的网盘'), style: T.micro.copyWith(color: C.disabled)),
          const SizedBox(height: M.xs),
          Container(
            decoration: BoxDecoration(
              color: C.raised,
              border: Border.all(color: C.hairline, width: 1),
            ),
            child: Column(
              children: [
                for (var i = 0; i < cloudProviders.length; i++) ...[
                  if (i > 0) Divider(color: C.hairline, height: 1),
                  _ProviderRow(
                    provider: cloudProviders[i],
                    selected: provider?.id == cloudProviders[i].id,
                    onTap: () => _openTutorial(cloudProviders[i]),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: M.lg),
          Text(t('连接设置'), style: T.micro.copyWith(color: C.disabled)),
          const SizedBox(height: M.xs),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: C.raised,
              border: Border.all(color: C.hairline, width: 1),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _field(
                  label: t('服务器地址'),
                  controller: _server,
                  hint: 'https://dav.jianguoyun.com/dav/',
                  keyboard: TextInputType.url,
                ),
                const SizedBox(height: M.sm),
                _field(
                  label: t('用户名'),
                  controller: _username,
                ),
                const SizedBox(height: M.sm),
                _field(
                  label: t('密码 / 应用密码'),
                  controller: _password,
                  obscure: true,
                ),
                const SizedBox(height: M.sm),
                _field(
                  label: t('远端目录'),
                  controller: _folder,
                  hint: 'co2',
                ),
                const SizedBox(height: M.sm),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        t('允许自签名证书（仅限可信 NAS）'),
                        style: T.caption,
                      ),
                    ),
                    PillSwitch(
                      value: _selfSigned,
                      onChanged: (v) => setState(() => _selfSigned = v),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (!CloudBackup.supported) ...[
            const SizedBox(height: M.sm),
            Text(
              t('网页端受 CORS 限制，直接在 Android 应用里使用云备份。'),
              style: T.caption.copyWith(color: C.danger),
            ),
          ],
          const SizedBox(height: M.lg),
          PressScale(
            onTap: _busy ? null : _backup,
            child: Container(
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: _busy ? C.disabled : C.accent,
                borderRadius: BorderRadius.circular(M.rSm),
              ),
              child: Text(
                _busy ? t('处理中…') : t('立即备份'),
                style: T.button.copyWith(color: C.onAccent),
              ),
            ),
          ),
          const SizedBox(height: M.sm),
          Row(
            children: [
              Expanded(
                child: _secondaryButton(t('测试连接'), _busy ? null : _test),
              ),
              const SizedBox(width: M.sm),
              Expanded(
                child: _secondaryButton(t('从云端恢复'), _busy ? null : _restore),
              ),
            ],
          ),
          if (_status.isNotEmpty) ...[
            const SizedBox(height: M.md),
            Text(
              _status,
              style: T.caption.copyWith(
                color: _status.contains('失败') || _status.contains('请')
                    ? C.danger
                    : C.body,
              ),
            ),
          ],
      ],
    );
  }

  Widget _secondaryButton(String label, VoidCallback? onTap) {
    return PressScale(
      onTap: onTap,
      child: Container(
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          border: Border.all(color: C.hairline, width: 1),
          borderRadius: BorderRadius.circular(M.rSm),
        ),
        child: Text(label, style: T.button.copyWith(color: C.ink)),
      ),
    );
  }

  Widget _field({
    required String label,
    required TextEditingController controller,
    String? hint,
    bool obscure = false,
    TextInputType? keyboard,
  }) {
    return TextField(
      controller: controller,
      obscureText: obscure,
      keyboardType: keyboard,
      style: T.body,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        labelStyle: T.caption,
        hintStyle: T.caption,
        isDense: true,
        filled: true,
        fillColor: C.field,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(M.rSm),
          borderSide: const BorderSide(width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(M.rSm),
          borderSide: BorderSide(color: C.accent, width: 2),
        ),
      ),
    );
  }
}

class _ProviderRow extends StatelessWidget {
  const _ProviderRow({
    required this.provider,
    required this.selected,
    required this.onTap,
  });

  final CloudProvider provider;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: onTap,
      child: Container(
        height: 60,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        color: selected ? C.field : Colors.transparent,
        child: Row(
          children: [
            Container(
              width: 3,
              height: 28,
              color: selected ? C.accent : Colors.transparent,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(provider.name, style: T.label),
                  Text(
                    provider.access == CloudAccess.direct
                        ? t('直连 WebDAV')
                        : t('经 WebDAV 网关'),
                    style: T.micro,
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, size: 18, color: C.muted),
          ],
        ),
      ),
    );
  }
}

class CloudGuidePage extends StatelessWidget {
  const CloudGuidePage({super.key});

  @override
  Widget build(BuildContext context) {
    return _GuideScaffold(
      title: t('云备份引导'),
      provider: null,
      body: [
        t('云备份会把 .co2 作品传到你的 WebDAV 目录，换设备或手机损坏时可以拉回来。'),
        t('1. 选择一个网盘。坚果云和 NAS 可以直接填 WebDAV；其它网盘先用 AList 等工具挂载，再暴露 WebDAV。'),
        t('2. 填写服务器、用户名、密码和应用密码。坚果云必须用应用密码。'),
        t('3. 点「测试连接」通过后，再点「立即备份」。恢复时只会新增文件，不会覆盖本地作品。'),
      ],
      note: t('密码只保存在本次运行内存里；换设备后要重新填写。'),
      actionLabel: t('选择网盘'),
      onAction: (context) => Navigator.pop(context),
    );
  }
}

class ProviderGuidePage extends StatelessWidget {
  const ProviderGuidePage({super.key, required this.provider});

  final CloudProvider provider;

  @override
  Widget build(BuildContext context) {
    return _GuideScaffold(
      title: provider.name,
      provider: provider,
      body: [provider.summary, ...provider.steps],
      note: provider.note,
      actionLabel: t('使用这个方案'),
      onAction: (context) => Navigator.pop(context, provider),
    );
  }
}

class _GuideScaffold extends StatelessWidget {
  const _GuideScaffold({
    required this.title,
    required this.provider,
    required this.body,
    required this.note,
    required this.actionLabel,
    required this.onAction,
  });

  final String title;
  final CloudProvider? provider;
  final List<String> body;
  final String note;
  final String actionLabel;
  final ValueChanged<BuildContext> onAction;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.ground,
      body: SafeArea(
        child: Column(
          children: [
            Container(
              height: M.topBar,
              padding: const EdgeInsets.only(right: 6),
              decoration: BoxDecoration(
                color: C.chrome,
                border: Border(
                  bottom: BorderSide(color: C.chromeHairline, width: 1),
                ),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: M.minTouch,
                    height: M.minTouch,
                    child: PressScale(
                      onTap: () => Navigator.maybePop(context),
                      child: Center(
                        child: Icon(
                          Icons.arrow_back,
                          size: 22,
                          color: C.onChrome,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      title,
                      style: T.label.copyWith(color: C.onChrome),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: C.chrome,
                      border: Border.all(color: C.chromeHairline, width: 1),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (provider != null)
                          Text(
                            provider!.access == CloudAccess.direct
                                ? t('直连 WebDAV')
                                : t('经 WebDAV 网关'),
                            style: T.micro.copyWith(color: C.accent),
                          ),
                        Text(
                          title,
                          style: T.title.copyWith(color: C.onChrome),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: M.lg),
                  for (var i = 0; i < body.length; i++) ...[
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: C.raised,
                        border: Border.all(color: C.hairline, width: 1),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${i + 1}',
                            style: T.label.copyWith(color: C.accent),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(body[i], style: T.body),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: M.xs),
                  ],
                  if (note.isNotEmpty) ...[
                    const SizedBox(height: M.sm),
                    Text(
                      note,
                      style: T.caption.copyWith(color: C.danger),
                    ),
                  ],
                  const SizedBox(height: M.lg),
                  PressScale(
                    onTap: () => onAction(context),
                    child: Container(
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: C.accent,
                        borderRadius: BorderRadius.circular(M.rSm),
                      ),
                      child: Text(
                        actionLabel,
                        style: T.button.copyWith(color: C.onAccent),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
